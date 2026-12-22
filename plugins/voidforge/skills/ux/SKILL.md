---
name: ux
description: UX review grounded in real screenshots of the running app at mobile, tablet and desktop widths, including forced API errors and signed-in/signed-out states. Use for UI changes before shipping.
disable-model-invocation: true
context: fork
argument-hint: "<base-url> [path …] [--fail-api]"
---

*Galadriel runs the UX pass. She sees what is there, not what the code intends.*

This is visual verification. Reading component code is not a substitute.

1. **Get the app running.** Use the URL in `$ARGUMENTS` if one is given. Otherwise start the dev server in the background and wait for it to answer.
2. **Pick the pages.** Use the paths in `$ARGUMENTS` if given. Otherwise take the routes touched by the diff (`git diff --name-only` against the default branch), plus `/`. Add the sign-in page and one authenticated page if auth exists.
3. **Shoot.**

   ```bash
   node "${CLAUDE_SKILL_DIR}/shoot.mjs" <base-url> <path …> [--fail-api] [--storage auth.json]
   ```

   It writes PNGs at 375, 768 and 1440 px wide to `.voidforge/ux/<timestamp>/`, and prints their paths together with the console errors and failed requests. `--fail-api` re-shoots each page with every `/api/` request forced to 500, which exposes the error states. `--storage` reuses a Playwright storage-state file for the signed-in run. The script needs `playwright` installed in the project (`npm i -D playwright && npx playwright install chromium`); if that is not acceptable, use a browser MCP to take the same shots.
4. **Read every screenshot** with the Read tool. For each page and width, note what a user would actually experience:
   - broken or overflowing layout;
   - unreadable contrast;
   - missing loading, empty and error states (from the `--fail-api` run);
   - a generic error where a specific one belongs;
   - panels missing in one auth state (VF-45);
   - console errors;
   - touch targets under 44 px;
   - focus not visible.
5. **Compare** against one or two named, current reference products in the same category, by specific mechanic, not adjectives.
6. **Return** a findings table: page, width, severity, what's wrong, the screenshot path as evidence, and the fix. Then list what looked right. Do not edit code in this pass.
