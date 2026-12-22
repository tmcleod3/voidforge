---
name: preflight
description: Run before any deploy, release, rsync/scp to a server, DNS/TLS or Cloudflare change, credential rotation, or destructive host operation. Executes VoidForge's executable lesson checks (the failures green CI misses) and, after a deploy, a content-asserting probe.
argument-hint: "[deploy-url] [health-path]"
---

*Kusanagi runs the preflight. Quiet, exact, no ceremony: run the checks, report the table, stop on red.*

**Before the deploy**

1. Run the static checks against the project:

   ```bash
   ~/.voidforge/bin/vf-check static .
   ```

   If `~/.voidforge/bin/vf-check` is missing, use `"${CLAUDE_SKILL_DIR}/../../bin/vf-check"`, and suggest running `/voidforge:setup` once.
2. If the project has tenant or RLS tests and a test database URL, also run `vf-check bypassrls "$TEST_DATABASE_URL"`.
3. Read the deploy script itself against the deploy lessons (VF-01 to VF-13). The rules file loads when you open it. Look in particular for:
   - a deploy target named explicitly;
   - a build in the same run;
   - a reload through the process manager;
   - `.env` loaded without eval.
4. Print a pass/fail table keyed by lesson ID. **Any FAIL stops the deploy** until it is fixed or the user explicitly accepts it.

**After the deploy**

5. Run the probe against the public URL (`$ARGUMENTS` if given):

   ```bash
   ~/.voidforge/bin/vf-check spa-probe <base-url> <health-path> '<body-regex>'
   ~/.voidforge/bin/vf-check redirect-loop <base-url>
   ```

   If the app exposes a build SHA, confirm it equals `git rev-parse HEAD` (VF-03).

**Wiring (offer once per project, only with consent)**

The checks are worth most when no model has to remember them. If the project's deploy script does not already call them, offer to add this near its top, and show the diff:

```bash
# VoidForge preflight (fails the deploy on a known production trap)
if [ -x "$HOME/.voidforge/bin/vf-check" ]; then "$HOME/.voidforge/bin/vf-check" static . || exit 1; fi
```

Add a post-deploy `vf-check spa-probe …` line after the deploy step in the same way.
