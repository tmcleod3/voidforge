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
  - "**/crontab*"
  - "**/cron.d/**"
  - "**/*.cron"
  - "**/*watchdog*"
  - "**/*sentinel*"
  - "**/*healthcheck*"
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

### VF-22 · `pkill` can kill its own shell, or apps whose command lines share an option
- **Trigger:** `pkill` or `pgrep` in a script or one-liner, especially with `-f`.
- **Symptom:** with `-f`, the pattern can match the script's own command line, and the script dies mid-operation (in one report, halfway through a daemon flip). Separately, on macOS (BSD `pkill`), option parsing stops at the first pattern and every later word, option or not, becomes one more pattern. With `-f` they match full command lines: `pkill -f '[n]ext-server' -n` killed unrelated apps whose command lines contained `-n`, including Docker Desktop. Option parsing differs between implementations; Linux procps accepts options after the pattern, where `-n` means "newest".
- **Fix:** best, stop only the process you started, by PID: `cmd & P=$!; …; kill "$P"`, or a pidfile with `pkill -F`. If you must match by name, always put every option before the pattern, use the bracket trick (`pkill -f '[s]tart-worker.mjs'`) so the shell doesn't match itself, and list first with the same arguments (`pgrep -lf …`).
- **Source:** FR #394; field report, December 2026.

### VF-23 · Persistent agent jobs need OS schedulers
- **Trigger:** scheduling a recurring local job for Claude or a daemon.
- **Symptom:** a session cron looks created but does not survive the session. Cloud triggers have no local filesystem.
- **Fix:** use launchd (macOS) or systemd timers (Linux) that call the `claude` CLI or the script directly.
- **Source:** LESSONS "CronCreate and RemoteTrigger limitations".

### VF-54 · A cron line that logs to a folder its user can't write never runs the job
- **Trigger:** a crontab line for a normal user that ends in `>> /var/log/<name>.log 2>&1`, or any redirect into a place that user can't write.
- **Symptom:** the job (a nightly backup, for example) leaves no output, no log file and no error. The shell opens the redirect before it runs the command; when that fails, the command never starts, and the error goes only to cron's mail, which most servers don't deliver. The crontab looks right in every review.
- **Fix:** log to a folder the cron user can write, created by the installer. After installing, run the command part of the line (without the five schedule fields), with its redirects, as the cron user, the way cron would: its shell (`/bin/sh` unless `SHELL` is set), its minimal environment, the user's home folder as working directory, and `%` turned into a newline unless escaped. Then confirm the log file was written and check for the finished artifact. Alert on the age of the last success, from outside the job.
- **Source:** field report, December 2026.

### VF-55 · `grep -q` at the end of a pipefail pipeline can fail at random
- **Trigger:** a shell check under `set -o pipefail` that pipes output into `grep -q` (a log sentinel such as `tail -n 120 log | sed … | grep -qxF OK`).
- **Symptom:** the check can fail intermittently, more often when the CPU is busy. `grep -q` exits at the first match; if the upstream command still writes after that, it dies on the closed pipe and pipefail reports the pipeline as failed. Alerts fire for a sentinel that is present.
- **Fix:** let grep read to the end: `grep -xF -- "$want" >/dev/null` instead of `grep -q`. Before acting on a "sentinel missing" alert, read the log itself.
- **Source:** field report, December 2026.
