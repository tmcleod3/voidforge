# Lens: runtime and operations

Review deploy scripts, units, proxy config, CI and env handling as code that runs against production.

- **Deploy script.** rsync excludes (VF-01). Builds in the same run (VF-04). Explicit target (VF-11). Reloads through the process manager (VF-05). No eval of `.env` (VF-07). No credentials in remotes (VF-06).
- **Probes prove content.** A health check asserts the Content-Type and a body field, not status (VF-02). The SHA is fetched through the public URL (VF-03). If the service needs a database, some health check opens a fresh connection and runs a query with a time limit; an address that never asks stays 200 through an outage, and an open port proves nothing behind a container proxy.
- **Restart survival.** What breaks on the *next* restart rather than now? Pinned files in `ReadWritePaths=` (VF-14). MDWE on JIT runtimes (VF-15). In-memory state lost on restart, with no recovery path in the UI.
- **Alarms outlive the fault.** For each failure, does the warning still arrive? It must not need the database, queue or channel that failed. A fallback for an outage does not call the normal path, whose client may retry without end. An incident that joined an open alert cannot pause or close it when it clears.
- **The way back.** If the undo is "old code, new database": has the old version's own test suite run on the new schema? Can the old code read every stored text, template or setting the release rewrites (a new placeholder would show raw)? Backfilled rows are undone before the code goes back.
- **Env and config.** Empty-string vars (VF-08). Compose merge semantics (VF-09). Dev hostnames left in healthchecks. A boot that "succeeds" with zero loaded config.
- **Edge and proxy.** Flexible TLS plus an origin redirect (VF-16). Stripped security headers (VF-18). Real-IP config (VF-17).
- **Privilege paths.** The production user can reach every file and runtime it needs (VF-21). Root-owned bind mounts (VF-20).
- Run the static checks: `~/.voidforge/bin/vf-check static .`. Any FAIL is a finding with the check output as evidence.
