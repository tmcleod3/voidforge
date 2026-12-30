---
name: campaign
description: Sisko's campaign loop. Plans missions from the PRD with executable done_when checks, then builds them one mission per commit until vf-mission prints PASS for each. A Stop hook enforces it.
disable-model-invocation: true
argument-hint: "[plan | status | M<n>]"
---

*Sisko runs the campaign. One mission, one commit, and done means the script says PASS.*

Use `VM="${CLAUDE_SKILL_DIR}/../../bin/vf-mission"`; run it as `bash "$VM" …`. The user runs the same script by its absolute path in their own terminal, so print that path whenever you ask them to run it.

## Plan (no `.voidforge/campaign/missions.md` yet, or `plan`)

1. Make sure git ignores these files in `.voidforge/campaign/`: `ledger.jsonl`, `active`, `stop-blocks` and `last-run-*.log`, because they change with every run and committing them would make each result old at once, and `approved`, because a `git revert` could bring back an older, weaker approval unseen. Ignore `.voidforge/ux/` and `.voidforge/review/` too. If one is tracked already, `git rm --cached` it. So results and approvals belong to this working copy: a fresh clone is approved and run again. Read `.voidforge/campaign/PRD.md`. If it is missing, stop and suggest `/voidforge-campaign:prd`. Read the repo's current state.
2. Write `.voidforge/campaign/missions.md`, with one section per mission:

   ````
   ## M1 · <title>
   covers: R1, R2
   scope: <what changes, which files or areas, what is explicitly not in this mission>

   ```done_when
   npm test -- auth
   curl -sf localhost:3000/api/health | jq -e '.ok == true'
   test -f .voidforge/ux/login-desktop.png
   ```
   ````

   Rules for planning:
   - Each `done_when` line is a shell command that exits 0 only when the thing really works, and is runnable from the repo root without a human. Prefer tests and requests over `grep`, and never write a check that cannot fail (VF-38). A check must not change tracked files, nor depend on files that another mission's check leaves behind.
   - Split clusters at plan time: anything spanning 4+ components or migration steps becomes M3a, M3b and so on.
   - Order missions by dependency, with the critical path first.
   - Every `[R<n>]` appears in some mission's `covers:` line. Run `bash "$VM" claims` and confirm there is no `UNMAPPED`.
3. Show the missions to the user and ask them to approve the exam **in their own terminal**: `bash <absolute path to vf-mission> approve`. You cannot approve it yourself, and you must not edit `.voidforge/campaign/approved`.

## Run (default, or `M<n>`)

Loop until `bash "$VM" next` prints `ALL-DONE`. If it prints `VERIFY`, no mission is open, but some passed at an earlier commit. Start what their checks need (a server, a database), then run `bash "$VM" verify`: it runs those checks again on the current commit and reopens what no longer holds.
- Only something missing on this machine: put it right and run `verify` again.
- Undone by a later commit: repair it as in steps 1 to 3.
- Reopened a second time because of another mission's work: the two exams contradict each other. Stop and ask the user which one should change.

1. `bash "$VM" start <M>`. From now on the Stop hook re-runs the checks whenever you try to stop.
2. Build the mission within its `scope:`. Follow the lessons that load as you touch files. No stubs: if something can't be finished, it is not in the commit.
3. Commit the mission as one commit, then run `bash "$VM" run <M>`. Only a printed `<M> PASS n/n @ <sha>` counts. On FAIL, read `.voidforge/campaign/last-run-<M>.log`, fix, commit, and run again.
4. If a mission is truly impossible here, run `bash "$VM" block <M> "<why>"` and tell the user to run `ack` in their terminal. First try the obvious path: if credentials exist, call the API. "Needs dashboard access" is not a blocker when an API exists.
5. After every 4 passed missions, and before the last one, run `/voidforge:review` on the work since the previous checkpoint.

Keep going between missions. Post one-line status updates ("M3 PASS @ abc123; starting M4"), and don't stop to ask whether to continue. Stop only for things only the user can provide: secrets, accounts, payment, or an `ack`.

## Finish

Run `bash "$VM" claims` and show the table. The campaign is complete only when every requirement is `PASS`, or `BLOCKED` with the user's acknowledgement, and no line below the table says that a mission passed only at an earlier commit. Prose does not count. List the BLOCKED requirements plainly as not built.

## Status (`status`)

Run `bash "$VM" list` and `bash "$VM" claims` and show both.
