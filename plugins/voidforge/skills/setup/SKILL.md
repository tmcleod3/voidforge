---
name: setup
description: One-time VoidForge setup. Links the lesson corpus into ~/.claude/rules so lessons load by file path in every project, and installs vf-check at ~/.voidforge/bin.
disable-model-invocation: true
argument-hint: "[--repo <voidforge-checkout>] | --uninstall | stats"
---

If `$ARGUMENTS` is `stats`, run `bash "${CLAUDE_SKILL_DIR}/../debrief/debrief.sh" stats`, show the fired counts and the saves counts, and stop. Those numbers are the 30-day gate: VoidForge earns its keep at **5 or more real saves**.

Otherwise, run:

```bash
bash "${CLAUDE_SKILL_DIR}/../../bin/vf-install" $ARGUMENTS
```

Show its output. Then explain three things in three lines:
- Lessons now load automatically when Claude reads or edits a matching file (deploy scripts, systemd units, migrations, auth code, CI, prompts).
- The guard hook asks before a known data-loss command runs.
- To make the checks independent of any model, add `"$HOME/.voidforge/bin/vf-check" static . || exit 1` near the top of each deploy script. `/voidforge:preflight` offers to do this.

If the user maintains the VoidForge repo, suggest `--repo <path>` so that `/voidforge:debrief` writes new lessons straight into the corpus.
