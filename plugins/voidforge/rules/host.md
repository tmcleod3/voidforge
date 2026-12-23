---
paths:
  - "**/*.service"
  - "**/*.timer"
  - "**/*.socket"
  - "**/systemd/**"
  - "**/nginx/**"
  - "**/*nginx*.conf"
  - "**/sites-available/**"
  - "**/Caddyfile*"
  - "**/provision*"
  - "**/*cloudflare*"
  - "**/wrangler.toml"
  - "**/_headers"
  - "**/_redirects"
---

# VoidForge field lessons: hosts, systemd, reverse proxies, Cloudflare

Run the named check when one exists: `~/.voidforge/bin/vf-check <name>`.

### VF-14 · Deleting a file a systemd unit pins breaks the next restart
- **Trigger:** `rm` or cleanup of files on a host that runs services. Also writing a `ReadWritePaths=` line that names individual files.
- **Symptom:** nothing happens at deletion time. On the next restart the unit fails with `status=226/NAMESPACE` and crash-loops.
- **Fix:** before deleting, run `grep -rl '<path>' /etc/systemd/system/ /etc/nginx/ /etc/supervisor/`. In units, bind the parent *directory* in `ReadWritePaths=`, never single files.
- **Verify:** `systemctl restart <unit> && systemctl is-active <unit>` after the cleanup, not just before it.
- **Source:** FR #396.

### VF-15 · `MemoryDenyWriteExecute=true` kills Node, JVM and other JIT runtimes
- **Trigger:** hardening a systemd unit for a Node.js (V8), JVM, PyPy or .NET service.
- **Symptom:** SIGTRAP or a crash at boot right after "hardening".
- **Fix:** keep the other sandboxing directives and omit MDWE for JIT runtimes. Go, Rust and C binaries can keep it.
- **Source:** FR #344.

### VF-16 · Cloudflare Flexible TLS plus an origin HTTPS redirect is an infinite loop
- **Trigger:** "force HTTPS" in nginx or Caddy, or an origin cert setup, behind a proxied Cloudflare zone.
- **Symptom:** `ERR_TOO_MANY_REDIRECTS` for every visitor. A valid cert on a sibling host proves nothing about this zone's mode.
- **Fix:** choose one. Either set the zone to Full (strict) and keep the origin redirect, or keep Flexible and remove the origin's HTTP→HTTPS 301. Check the mode via the API (token scope Zone:SSL Read) before you write the redirect.
- **Verify:** count the hops, don't read config: `curl -sIL --max-redirs 10 http://host/ | grep -ci '^location:'` must be 2 or fewer (http→https→www is normal); a loop runs into the cap of 10.
- **Check:** `vf-check redirect-loop <url>`
- **Source:** FR #344.

### VF-17 · Behind Cloudflare, `X-Forwarded-For` is attacker-controlled
- **Trigger:** client-IP logic for rate limiting, audit logs or allowlists behind a proxy.
- **Symptom:** a rotated, spoofed `X-Forwarded-For` header gets a fresh rate-limit bucket on every request, so the login limiter does nothing.
- **Fix:** have nginx trust Cloudflare ranges with `real_ip_header CF-Connecting-IP`, and make the app read `X-Real-IP` with the socket peer as fallback. Never take the first XFF hop.
- **Verify:** a test sends a spoofed XFF and asserts the limiter still trips after N attempts.
- **Source:** FR #403.

### VF-18 · Cloudflare may strip origin security headers
- **Trigger:** setting CSP, HSTS or COOP in nginx for a proxied zone.
- **Symptom:** the origin config looks right, but the headers are absent in the browser.
- **Fix:** set them at Cloudflare (Transform Rules / managed headers), then verify against the public URL: `curl -sI https://host/ | grep -i content-security`.
- **Not this:** DNS-only (grey-cloud) records.
- **Source:** FR #403.

### VF-19 · A password gate kills link previews unless three things line up
- **Trigger:** gating a site and wanting shareable links (iMessage, Slack, WhatsApp unfurls).
- **Symptom:** no preview card.
- **Fix:** do all three together. Serve the OG image and favicon from public routes. Return 200, not 401, on the gate page with the OG meta tags. Allow the unfurler bots in robots.txt while keeping `noindex`.
- **Source:** FR #403.

### VF-20 · Root-owned bind-mount files make unprivileged cleanup fail halfway
- **Trigger:** `rm -rf` on a Docker bind-mount path from a deploy or teardown script.
- **Symptom:** permission denied mid-teardown, leaving a half-removed tree.
- **Fix:** run `stat -c %U <path>` at plan time. If root owns it and the script doesn't run as root, emit an explicit `sudo rm -rf <path>` runbook step instead of failing later.
- **Source:** FR #353.

### VF-21 · An isolated service user cannot traverse your home directory
- **Trigger:** running a sandboxed or privilege-dropped process (systemd `User=`, `DynamicUser=`, `sudo -u`). Also locking down a shared parent directory.
- **Symptom:** the dev path (running as you) works. The production path fails because the venv, node or binary lives under `~`, or because a `chmod` on a parent locks out another service account.
- **Fix:** install runtimes outside `$HOME` (`/opt/<app>`). Before tightening a parent dir, list every service account that traverses it. Exercise the *real* production launch path once before arming anything autonomous.
- **Source:** FR #372, #382.

### VF-22 · `pkill -f <pattern>` can kill its own shell
- **Trigger:** `pkill -f` in a script or one-liner whose own command line contains the pattern.
- **Symptom:** the script dies mid-operation (exit 144) halfway through a daemon flip.
- **Fix:** use a pidfile (`pkill -F`) or the bracket trick `pkill -f '[s]tart-worker.mjs'`.
- **Source:** FR #394.

### VF-23 · Persistent agent jobs need OS schedulers
- **Trigger:** scheduling a recurring local job for Claude or a daemon.
- **Symptom:** a session cron looks created but does not survive the session. Cloud triggers have no local filesystem.
- **Fix:** use launchd (macOS) or systemd timers (Linux) that call the `claude` CLI or the script directly.
- **Source:** LESSONS "CronCreate and RemoteTrigger limitations".
