---
paths:
  - ".github/workflows/**"
  - "**/*.test.*"
  - "**/*.spec.*"
  - "**/test_*.py"
  - "**/tests/**"
  - "**/__tests__/**"
  - "**/e2e/**"
  - "**/playwright.config.*"
  - "**/vitest.config.*"
  - "**/jest.config.*"
---

# VoidForge field lessons: tests, gates and CI

### VF-38 · A gate you haven't seen fail is not a gate
- **Trigger:** adding a test, assertion, CI gate, probe or monitor that is meant to catch a class of failure.
- **Symptom:** a vacuous check: `expect(x).toBe(x)`, an unreachable `else`, a guard the test never exercises. It reads as covered and protects nothing. In one session this recurred four times. Three look-alikes: the "fails without the fix" run never started (a typo, or an unquoted `$VAR` that zsh does not split); a stub never produces the field that reaches the bug; in `[ -n "$(find … 2>/dev/null)" ] && refuse` the scan fails, prints nothing and reads as "nothing found".
- **Fix:** plant the failure. Invert the condition, revert the guarded code, or remove the policy. Watch the gate go red, then restore. Count a red run only if its output shows that the intended test or probe failed, and for the planted reason. If the fix covers several places, break them one at a time: a single test that plants the fault everywhere can stay green when half the fix is gone. In a safety scan, capture first and test second: `out="$(find "$dir" …)" || exit 1`, then look at `$out`. `find` also exits non-zero when it cannot read one subfolder; for a guard that is a reason to stop, not to pass.
- **Verify:** write down the planted change and the red output in the commit or PR.
- **Source:** FR #352; Batman "planted-bug check"; field reports, December 2026.

### VF-39 · Test the real producer, not a hand-built copy of its output
- **Trigger:** a new error kind, event, flag or marker with a consumer that reacts to it.
- **Symptom:** the consumer is wired and its test is green, but nothing in production ever emits the signal. The function that should have emitted it has zero callers.
- **Fix:** grep for the production call site that emits it, and drive the test through the real intake path.
- **Source:** FR #395.

### VF-40 · Follow the data to its consumer
- **Trigger:** code that produces a URL, storage key, error shape or field another module reads.
- **Symptom:** each file looks right alone. An upload uses the `avatars/` prefix while the proxy allows only `uploads/`, and the UI shows a generic error instead of the server's message.
- **Fix:** read the consumer in the same change. Then exercise the path once against the running server: upload, then fetch; submit an invalid value and read the message shown.
- **Source:** LESSONS (Kongo Sprint 4).

### VF-41 · Workspace-scoped CI skips root pretest hooks
- **Trigger:** `npm run test -w <pkg>` or `pnpm --filter` in CI for a monorepo with a root `pretest`.
- **Symptom:** the root validators never run in CI, which hides platform bugs until release.
- **Fix:** run `npm test` at the repo root in CI.
- **Source:** FR #308.

### VF-42 · A lockfile from another OS skips native optional deps
- **Trigger:** `npm ci` on Linux CI with a lockfile generated on macOS (rollup, esbuild, sharp, swc).
- **Symptom:** `Cannot find module @rollup/rollup-linux-x64-gnu`.
- **Fix:** regenerate on the CI OS, add the platform packages as optional deps, or `rm package-lock.json && npm install` in that job (npm bug #4828).
- **Source:** v23.9.2 publish failure.

### VF-43 · A server action that "hangs" may have returned an error
- **Trigger:** a Playwright or e2e wait on navigation after a form submit (Next.js server actions).
- **Symptom:** a 90-second timeout that looks like a server hang.
- **Fix:** check the action POST status. 303 means it redirected; 200 means it *returned*, usually an error state. Seed test accounts as unmetered, or quota exhaustion looks exactly like this.
- **Source:** FR #374.

### VF-44 · Generated-image routes crash silently; probe them
- **Trigger:** `opengraph-image.*` or `twitter-image.*` routes, or any generated media route.
- **Symptom:** the meta tag exists, but the route 500s in prod (satori cannot decode WebP or AVIF and throws on relative paths). Screenshot passes never visit it.
- **Fix:** `curl -sI` each route and require 200 plus `Content-Type: image/*`.
- **Source:** FR #404.

### VF-45 · A green build doesn't catch render-gate regressions
- **Trigger:** removing or renaming a prop or context value that a component's render condition reads.
- **Symptom:** a panel becomes invisible to every signed-in user while tsc, the unit suite and an e2e of a *different* page stay green.
- **Fix:** screenshot each changed component signed in and signed out, and re-read any `if (!x) return null` that keys off the changed prop.
- **Source:** FR #375.

### VF-46 · Mocks of methods that don't exist on the real class
- **Trigger:** hand-written mocks of an SDK or client.
- **Symptom:** tests pass and production throws `x is not a function`. This shipped three times.
- **Fix:** type the mock against the real class (`vi.mocked`, `jest.Mocked<T>`, `create_autospec`), or run one contract test against the real SDK.
- **Source:** LESSONS "Mock tests hide interface mismatches".
