---
name: review
description: Adversarial review for changes green CI can't vouch for — auth, payments, tenancy, migrations, infra, pre-launch. Runs native /code-review first, then lesson-seeded lenses, a refute pass on every Critical/High, and (with "verify") re-checks each fix against its repro.
disable-model-invocation: true
argument-hint: "[base-ref] [--full] [--budget N] | verify"
---

*Thanos runs the review. Inevitable, not theatrical: every finding carries proof, or it dies in the refute pass.*

Arguments: `$ARGUMENTS`. The default budget is **8 sub-agents in total**; `--budget N` overrides it. `--full` reviews the whole repository instead of the diff (pre-launch).

If the first argument is `verify`, skip to **Verify the fix** below.

## 1. Scope

Run `bash "${CLAUDE_SKILL_DIR}/scope.sh" <base-ref if given>`. It prints the changed files and line count, the matched lesson rules files, the risk flag and the suggested lenses.

- If there are under 150 changed lines **and** `risk_paths: no` (and no `--full`), say "small, low-risk diff: native review is enough", run step 2, and stop.

## 2. Native pass

Run the native review on the same diff: invoke `/code-review` (at `high`) and, when `risk_paths: yes`, `/security-review`. Keep their findings. VoidForge's job is the residue they miss, not a second copy.

## 3. Plan, then launch

Print one line before launching anything: `Lenses: <list> · agents: <lenses + expected refuters> / budget <N>`. If the plan exceeds the budget, drop lenses from the end of the list (`contracts` is always kept). Then launch one `vf-lens` sub-agent per lens **in parallel**. Name each one in its description by lens (see the `cast` skill), for example Kenobi · authz, Spock · tenancy, Kusanagi · runtime, Riker · contracts, Galadriel · ui-states or Troi · claims. Give each one:

- the lens file path (from scope output);
- the matched rules files (the lesson checklist; they read the relevant lessons);
- the base ref and the file list;
- the native findings in one line each, so it doesn't repeat them;
- the scope rule: a finding must be in the diff **or on a traced data path from it** (the consumer of a key, URL, field or signal the diff produces). Anything else goes in a `pre_existing` list, capped at five and never fixed in this pass. `--full` lifts the scope.

## 4. Refute

Send every Critical/High finding (from lenses **and** native) to its own `vf-refuter` sub-agent, in parallel. Name the refuters after adversaries in order: Deathstroke, Feyd-Rautha, Loki, Maul, Red Hood. Give each only the finding and its evidence, not the finder's reasoning. Keep the survivors. Report how many were killed.

## 5. Report

Write all findings to `.voidforge/review/findings.json`, an array of objects with the fields `id, severity, lens, file, line, claim, evidence, repro, status`. Status is `open`, or `killed` for refuted findings. Then show the user a table: severity, file:line, claim, repro, source (native or lens). Below it, list the pre-existing items and print `killed by refuter: n`.

Do not fix anything in the review turn unless the user asks. When they do, fix in small commits and then run **verify**.

## Verify the fix

For each `open` finding in `.voidforge/review/findings.json` that has been addressed, launch a `vf-lens` agent with the same lens. Give it the finding, its repro, and the fix diff (`git diff <commit-before-fix>`). The finding closes (`status: fixed`) only if the agent shows the repro now passes, or the failing test now goes green, **and** the fix introduces no new finding in the same lens. A fix closes on evidence, not because the fixer says so. Update the file, then report: fixed, still open, new.

Field basis: the adversarial pass caught a Sign-in-with-Apple account takeover under 429 green tests (#388). Verify-the-fix and scope rules came from fix-induced regressions and the 60-findings-on-a-33-line-diff report (#343). The printed budget came from a review overspend (#382).
