---
name: debrief
description: Post-session field report. Finds what went wrong, the root cause, and whether it is a reusable lesson, then writes the lesson locally where it will load next session. Also records lessons that saved you this session.
disable-model-invocation: true
argument-hint: "[--project] [notes]"
---

*Bashir runs the debrief. Clinical and brief: diagnose, record, discharge.*

One pass, in this session. Use no sub-agents, file no GitHub issues, and post nothing anywhere.

1. **What fired.** Run `bash "${CLAUDE_SKILL_DIR}/debrief.sh" fired`. For each entry, decide with the user whether it changed an outcome (a trap avoided, a deploy stopped, a fix found faster). Record each real save:
   `bash "${CLAUDE_SKILL_DIR}/debrief.sh" save VF-01 "stopped rsync --delete over uploads/ on <project>"`.
   Saves are the measure of whether VoidForge is worth keeping, so record only real ones.
2. **What went wrong.** From the conversation and `git log` for this session, list each failure or near-miss in one line. Give the root cause, not the symptom. Include the user's notes: $ARGUMENTS
3. **Classify each one.** A **lesson** is a production or tooling trap that would bite again in another project or session. A **project fact** is true only here. Model behaviour ("it claimed done without testing") is neither, so say it in the summary and stop there. Most sessions produce zero or one lesson. Zero is fine.
4. **Check for duplicates.** Run `bash "${CLAUDE_SKILL_DIR}/../lessons/find.sh" <terms>`. If an existing lesson covers it, append the new evidence to its **Source** line rather than writing a new one. If it says **NOT SEARCHED**, say which folders before you call a lesson new.
5. **Write each new lesson** in exactly this format: a heading line `### <ID> · <title>` followed by the fields Trigger, Symptom, Fix, Verify, Not this, Check, Source (drop Verify, Not this and Check if unknown; never guess):

   ```
   ### NEW · <title: the trap, in a few words>
   - **Trigger:** <the command, file or code shape that precedes the failure — narrow and greppable>
   - **Symptom:** <what you observe>
   - **Fix:** <what to do instead>
   - **Verify:** <how to prove the fix took, where it failed>
   - **Not this:** <nearby cases it does not apply to>
   - **Check:** <vf-check name, if one exists>
   - **Source:** <project, date, one-line context>
   ```

   Save it to a file, then add it:
   - Reusable lesson: `bash "${CLAUDE_SKILL_DIR}/debrief.sh" add <area> <file>`. Use `--project` in `$ARGUMENTS` for a project fact. Areas: `deploy host data auth tests-ci ai general`. The script assigns the ID. It writes to your personal tier (`~/.claude/rules/voidforge-personal-<area>.md`), or straight into the VoidForge repo corpus if `~/.voidforge/config` names one. It loads automatically in every project from the next session.
   - Project fact: `bash "${CLAUDE_SKILL_DIR}/debrief.sh" add --project <area> <file>`, which writes to `.claude/rules/voidforge-lessons.md`.
6. **Suggest a check when it's cheap.** If the trap can be detected by a short shell command, say so in the summary as a candidate `vf-check`. Do not write the check now.
7. **Summarise in five lines or fewer:** saves recorded, lessons added (IDs and paths), model-behaviour notes, check candidates.
