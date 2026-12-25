---
paths:
  - "**/deploy*"
  - "**/*deploy*.sh"
  - "**/release*.sh"
  - "**/rollback*"
  - "**/Makefile"
  - "**/ecosystem.config.*"
  - "**/Dockerfile*"
  - "**/docker-compose*.y*ml"
  - "**/compose*.y*ml"
  - "**/.env*"
  - "**/*.env"
  - ".github/workflows/*deploy*"
  - ".github/workflows/*release*"
  - "**/next.config.*"
  - "**/vite.config.*"
  - "**/*prune*"
---

# VoidForge field lessons: deploy scripts and release config

These come from real production failures. Apply the fix when the trigger matches. Run the named check when one exists: `~/.voidforge/bin/vf-check <name>`.

### VF-01 · rsync --delete destroys files that only exist on the server
- **Trigger:** `rsync … --delete` in a deploy script or command.
- **Symptom:** uploads, avatars, generated media or `data/` vanish after a deploy. Tests and CI were green.
- **Fix:** exclude every directory that receives runtime content: `--exclude .env --exclude .git --exclude node_modules --exclude public/uploads --exclude public/avatars --exclude data/` plus any project-specific ones. Better: deploy into a fresh release directory and switch a symlink, so `--delete` never touches shared state.
- **Verify:** run the deploy with `--dry-run --itemize-changes` and confirm no `*deleting` line names a runtime directory.
- **Not this:** static sites whose whole tree is build output; `--delete` is correct there.
- **Check:** `vf-check rsync-excludes <script>`
- **Source:** FR #103 (250 avatar files destroyed; the recovery attempt then cleared 251 DB fields).

### VF-02 · An SPA catch-all makes status-only health probes pass on a broken deploy
- **Trigger:** writing a post-deploy probe, health check or smoke test for an app served behind an SPA fallback.
- **Symptom:** `curl -f https://host/api/health` returns 200 while the API is down, because the catch-all serves `index.html`. The rollback never fires.
- **Fix:** assert the Content-Type (`application/json`) and a body field (`jq -e .ok`), never the status alone.
- **Verify:** point the probe at a path that does not exist. It must fail.
- **Not this:** servers with no catch-all route.
- **Check:** `vf-check spa-probe <base-url> <path> [body-regex]`
- **Source:** FR #371; pattern `post-deploy-probe.sh`.

### VF-03 · The served artifact is not the built artifact
- **Trigger:** "deploy succeeded" based on build output or the platform's success message.
- **Symptom:** the old bundle keeps serving (CDN cache, wrong root, the process manager restarted the old build).
- **Fix:** embed a build fingerprint (git SHA or hash) and fetch it through the public URL after deploy. For static hosts, check the Content-Type and length of the files that *changed* in this deploy. `text/html` on a `.js` path means the file is missing.
- **Verify:** the fingerprint at the public URL equals `git rev-parse HEAD`.
- **Not this:** local dev servers.
- **Source:** DEVOPS "served artifact" and "post-push fingerprint" sections; FR #123.

### VF-04 · Stale build output deploys old code past green tests
- **Trigger:** deploy scripts that ship `dist/`, `build/` or `.next/` without building in the same run.
- **Symptom:** tests pass on source while production runs last week's code.
- **Fix:** build inside the deploy script. Or refuse if `new="$(find src -newer dist/<entry>)"` fails or `$new` is not empty (piping into `head` would hide a failed `find`). Run the tests and `tsc --noEmit` before the build, not just the build.
- **Verify:** touch a source file and confirm the script rebuilds or refuses.
- **Source:** DEVOPS "Build artifact freshness"; FR #298, #299.

### VF-05 · Never kill the port a process manager owns
- **Trigger:** `fuser -k`, `kill $(lsof -t -i:PORT)` or `pkill node` on a host where PM2, systemd or Docker supervises the app.
- **Symptom:** the manager restarts the *old* build, which races the new one. Stale code served for 30+ minutes.
- **Fix:** `pm2 reload <app>`, `systemctl restart <unit>` or `docker compose up -d`. Always go through the manager.
- **Source:** FR #123.

### VF-06 · Credentials in git remote URLs leak on every `git remote -v`
- **Trigger:** setting up a deploy remote or clone with a token available (`https://user:TOKEN@github.com/...`).
- **Symptom:** the token appears in CI logs, deploy output and screen shares.
- **Fix:** use SSH remotes, or a credential helper, or `GIT_ASKPASS`. Never put a token inline.
- **Check:** `vf-check remote-creds [repo-dir]`
- **Source:** DEVOPS "VCS config is a secret surface"; FR #394.

### VF-07 · eval-export of a .env file mangles secrets that contain `$`
- **Trigger:** `export $(cat .env | xargs)`, `eval "export $line"`, or `set -a; . .env` in a script.
- **Symptom:** bcrypt hashes (`$2b$12$…`), JWT keys and some base64 values silently change. Logins fail only in production.
- **Fix:** let the runtime read the file (`node --env-file`, systemd `EnvironmentFile=`, Compose `env_file:`), or parse it literally with `while IFS='=' read -r k v; do export "$k=$v"; done`.
- **Check:** `vf-check env-eval [files…]`
- **Source:** DEVOPS "Env-File Loading Safety".

### VF-08 · An empty-string env var is not "unset"
- **Trigger:** `${VAR:-}` in a compose file or shell, `VAR=` in an env file, or a new optional config value.
- **Symptom:** (a) `process.env.X ?? default` keeps `""` and the default never applies. (b) `z.string().url().optional()` rejects `""` and the service crash-loops at boot.
- **Fix:** omit the variable entirely, or normalise `"" → undefined` before validating (`z.preprocess(v => v === "" ? undefined : v, …)`).
- **Verify:** boot with `VAR=` set to empty. The service must start with the default.
- **Source:** FR #352.

### VF-09 · `docker compose config` passing does not mean the stack deploys
- **Trigger:** validating a compose stack or adding an override file.
- **Symptom:** a missing service, network or volume only surfaces at `up`. Overlay files *merge* `depends_on`, `environment` and ports instead of replacing them, so a value you meant to drop survives.
- **Fix:** validate with `docker compose up --dry-run`. Use `!override` or `!reset` in overlays to replace or clear an inherited key.
- **Source:** FR #352.

### VF-10 · Reading `.git/refs/heads/*` breaks after `git gc`
- **Trigger:** code that exposes the git SHA (`/healthz`, build info) by reading ref files.
- **Symptom:** after gc packs the refs, the endpoint shows the raw `ref: refs/heads/main` string instead of a SHA.
- **Fix:** `git rev-parse HEAD` at build time, baked into the artifact. Or resolve in order: loose ref, then `packed-refs`, then error.
- **Verify:** `git gc` in a copy of the deploy tree, then hit the endpoint.
- **Check:** `vf-check git-sha [repo-dir]`
- **Source:** FR #397; pattern `git-sha-resolve.sh`.

### VF-11 · Name the deploy target explicitly
- **Trigger:** `vercel`, `wrangler pages deploy`, `netlify deploy` or a platform CLI without an explicit environment.
- **Symptom:** a preview deploy you believed was production, or a production deploy from the wrong branch.
- **Fix:** always pass `--prod` / `--branch=main` / `--env production`, and read the deploy list afterwards to confirm which environment changed.
- **Source:** DEVOPS "Deploy target verification".

### VF-12 · A vendor PUT that returns 200 may have ignored your fields
- **Trigger:** DNS, CDN or SaaS settings changed through an API whose response does not echo the object.
- **Symptom:** the script reports success, but the setting never changed. The cause is a plan-gated or unsupported field.
- **Fix:** follow every such write with a GET, and assert the fields you set.
- **Source:** FR #353.

### VF-13 · The first deploy of a project fails differently
- **Trigger:** the first production deploy of a new project.
- **Symptom:** missing runtime deps, wrong env var names, missing directories, process manager not installed, sending domain not verified (the email API returns 403).
- **Fix:** after the first deploy, check the process manager status and the env vars the app actually loaded. Send one real email, and complete one real sign-in. Fire every external credential once against the provider's live API. Env-var-set is not done.
- **Source:** FR #147, #360.

### VF-51 · `docker image prune -a` deletes your rollback images
- **Trigger:** `docker image prune -a` or `docker system prune -a` in a cron job or deploy script on a host that keeps earlier images as rollback tags.
- **Symptom:** image prune with `-a` removes every image no container (running or stopped) references, including tagged rollback images. System prune also removes stopped containers first, so even their images go. Rollback targets vanish silently after the filter age. In the other direction, rollback tags that are never trimmed fill the disk after a few deploys of a large image.
- **Fix:** replace blanket prunes with a step that keeps the N newest rollback tags per repository and untags the rest, reporting (never forcing) any tag docker refuses to drop. Then prune only dangling layers and build cache. Run it at the end of every successful deploy, and print free space.
- **Verify:** after the step runs, `docker images` still lists the N newest rollback tags.
- **Source:** field report, December 2026.

### VF-52 · Next.js serves `/_next/image` even when nothing uses it
- **Trigger:** deploying, reviewing or inheriting a self-hosted Next.js site.
- **Symptom:** the image optimizer is on by default, so a site that never uses `next/image` still exposes an image decoder to the internet. Two critical GitHub advisories (remote code execution) cover it, as of December 2026:
  - GHSA-2xp9-vwfh-vxw4 (AVIF, via libheif): next 10.0.0 to before 15.5.24, and 16.0.0 to before 16.3.3.
  - GHSA-2464-fhr4-w9xw (SVG, on glibc Linux): next 10.0.0 to 15.5.27, and 16.0.0 to 16.4.0. Its workaround is `sharp` 0.35.5 or later.
  - No 14.x release is patched for either.
- **Fix:** upgrade to 15.5.28 or later on 15.x, or 16.4.1 or later on 16.x, which covers both. Where your version supports `images: { unoptimized: true }` and the app never uses `next/image`, turn the optimizer off, then check the deployed endpoint. Otherwise, or until the deploy, block the path at the proxy or CDN. Re-check the advisories for newer ranges.
- **Verify:** request `https://<host>/_next/image` with no parameters, on the deployed site. A 400 usually means the optimizer is live and a 404 that it is off, but proxies and routing can produce either; a 200 may be a single-page app's catch-all. Treat the status as a hint and confirm with the running version and config.
- **Not this:** static exports, and platforms that run their own image service.
- **Source:** field report, December 2026; GitHub advisories checked December 2026.

### VF-53 · A frontend deploy breaks open tabs' lazy chunks
- **Trigger:** a Vite-built SPA with hashed, lazily loaded route chunks.
- **Symptom:** after each deploy, a tab opened before it navigates to a route it hasn't loaded yet and fails with `Failed to fetch dynamically imported module`. The old chunk names now return 404.
- **Fix:** listen for Vite's `vite:preloadError` event and call `event.preventDefault()` when you handle it; have the error boundary also recognise the browsers' chunk-load messages. Reload the page, at most once per 30 seconds per tab (keep the time in sessionStorage), so a chunk that is truly broken can't cause a reload loop, and say the app was updated. Serve `index.html` and the SPA entry routes with `Cache-Control: no-cache`, and hashed assets as immutable. Other bundlers need their own chunk-error hook.
- **Verify:** open a route, deploy a new build, then navigate to an unvisited route in the same tab. It reloads once and works.
- **Source:** field report, December 2026.
