---
name: lessons
description: Field-verified production failure modes (VoidForge corpus). Use when debugging a production symptom — redirect loop, crash loop after deploy or restart, files missing after deploy, health check green but site broken, stale code serving, RLS/tenant tests that never fail, webhook granting the wrong user — or before writing deploy, systemd, proxy, migration or auth code in a new file.
---

Search the lesson corpus for the symptom or the thing being written, then apply what matches.

1. Run the finder with 1–4 short terms taken from the symptom or the file being written:

   ```bash
   bash "${CLAUDE_SKILL_DIR}/find.sh" "redirect" "cloudflare"
   ```

   It searches the shipped corpus, your personal lessons (`~/.claude/rules/voidforge-personal-*.md`) and this project's `.claude/rules/`, and prints whole matching lessons, nearest tier first.
2. For each lesson whose **Trigger** really matches the situation (read its **Not this** line), apply the **Fix** and then do the **Verify** step. If it names a **Check**, run it: `~/.voidforge/bin/vf-check <name> …`.
3. Say which lesson IDs you applied, in one line, so the session record shows it.
4. If it says **NOT SEARCHED**, name those folders to the user: a missing match proves nothing then.
5. If nothing matches and the failure turns out to be new and reusable, suggest `/voidforge:debrief` at the end of the session. Do not invent a lesson mid-task.
