# VoidForge

**The field manual for shipping agent-built software.** VoidForge puts every production failure it has seen in front of the agent just before it is about to repeat one.

v24 is a rebuild. v23 was a methodology framework: 264 agents, 33 commands, and a 20k-token CLAUDE.md. Native Claude Code now does most of that: sub-agents, workflows, `/code-review`, `/security-review`, plan mode, memory and `/goal`. What native doesn't have is VoidForge's corpus of real production traps from about 400 field reports, plus a review layer that refuses to call code done on green CI alone. That is what v24 keeps, at under 1k tokens per session.

## What's in it

| Piece | What it does | Reliability |
|---|---|---|
| **Checks** (`vf-check`) | Shell checks for known traps, run from your deploy scripts, CI or preflight. No model judgment involved. | Deterministic |
| **Guard hook** | Asks you before a known data-loss command runs: `rsync --delete` with no excludes, `rm -rf` on data paths, destructive SQL, `git push --force`, `pkill -f` or an option after the pkill pattern, volume prunes, `docker image prune -a`, killing a supervised port. | Deterministic, before execution |
| **Lessons as rules** | 60 lessons linked as `~/.claude/rules/voidforge-<area>.md`, path-scoped. They load when Claude reads or edits a deploy script, systemd unit, migration, auth code, CI config or prompt. | Deterministic on file touch |
| **`lessons` skill** | Symptom search ("redirect loop", "crash loop after restart") across corpus, personal and project lessons. | Model-chosen |
| **`/voidforge:debrief`** | One-pass post-mortem. It writes new lessons where they load next session and records real saves. | — |
| **`/voidforge:review`** | Runs native review first, then lesson-seeded lenses, a refuter on every Critical/High, and verify-the-fix. Prints the agent budget up front. | — |
| **`/voidforge:ux`** | Screenshots at 375, 768 and 1440 px, including forced API 500s, and reads every one. | — |
| **`/voidforge:cast`** | The personality layer: names every sub-agent after a character from nine universes (Kenobi, Galadriel, Spock, Kusanagi…). Costs about 120 tokens. | — |
| **voidforge-campaign** (optional) | PRD → missions with `done_when` shell checks. A Stop hook holds the session until `vf-mission` prints `M3 PASS 5/5 @ sha`. Approving the checks, accepting a block and pausing are yours: a hook asks you before the agent runs them, and approval reads from your terminal. That is a permission prompt, not cryptography; in bypass-permissions mode it is only as strong as the agent's instructions. | Deterministic |

## Install

Requires `jq` (the hooks do nothing without it; `/voidforge:setup` warns if it is missing).

```bash
claude plugin marketplace add tmcleod3/voidforge      # or a local checkout path
claude plugin install voidforge@voidforge
claude plugin install voidforge-campaign@voidforge    # optional
```

Then, once, inside Claude Code: `/voidforge:setup` (maintainers: `/voidforge:setup --repo <path to your clone>`). This links the rules into `~/.claude/rules/` and puts `vf-check` at `~/.voidforge/bin/`. Nothing is written into your projects.

**Wire the checks into each deploy script.** This is the step that makes them independent of any model:

```bash
VF="$HOME/.voidforge/bin/vf-check"   # absent in CI or on a machine without the plugin: the guard skips
if [ -x "$VF" ]; then "$VF" static . || exit 1; fi                        # before deploy
if [ -x "$VF" ]; then "$VF" spa-probe "$URL" /api/health '"ok":true' || exit 1; fi  # after deploy
```

For CI, pin a clone of this repo and call `plugins/voidforge/bin/vf-check` from it.

## Checks

```
vf-check list
  bypassrls        VF-24  test DB role cannot bypass RLS (SUPERUSER / BYPASSRLS / unforced owner)
  env-eval         VF-07  no eval/xargs .env loading that mangles '$' in secrets
  git-sha          VF-10  code reading .git/refs handles packed-refs
  redirect-loop    VF-16  URL resolves in ≤2 hops (Cloudflare Flexible loops)
  remote-creds     VF-06  no credentials in git remote URLs
  rsync-excludes   VF-01  every rsync --delete carries excludes
  spa-probe        VF-02  health path is non-HTML and matches a body regex
vf-check static [dir]  runs the repo-local ones
```

Exit codes: 0 pass, 1 fail, 2 skipped. Every failure is appended to `~/.voidforge/fired.log`.

## Lessons

One lesson is one block of eight fields: title, Trigger, Symptom, Fix, Verify, Not this, Check and Source. Only Trigger, Symptom, Fix and Source are required. A lesson is worth having only if its trigger is narrow enough to fire at the right moment, and it is worth several times more if it has a check. The corpus is capped at 60. When a model starts handling a trap unprompted, retire the lesson.

There are three tiers, nearest first:
- the project: `.claude/rules/voidforge-lessons.md`;
- personal: `~/.claude/rules/voidforge-personal-<area>.md`;
- the corpus: `plugins/voidforge/rules/`.

## Is it working?

`/voidforge:setup stats` prints how often lessons fired and how many real saves you recorded in debriefs. The bar: **5 visible saves in 30 days.** If it doesn't clear that, the rules folder is still useful, and nothing more should be built on top of it.

The honest caveat: this corpus is one developer's stack, heavy on VPS + Cloudflare + systemd + Postgres RLS. It shows that delivery works; it does not yet show that the corpus generalises.

## Moving off v23

From a clone of this repo (the script needs `archive/v23/`). With no DIRs it scans git repos under `~/Projects` and your user settings; pass DIRs to limit it.

```bash
tools/unhook-v23.sh                    # dry-run: which projects still load the gate / contextmeter / thumper hooks
tools/unhook-v23.sh --apply            # remove them (backs up settings to *.v23.bak)
tools/unhook-v23.sh --remove-files DIR # also delete v23 files that are byte-identical to the shipped copy
```

The v23 methodology, agents, wizard and ADRs are preserved under [`archive/v23/`](archive/v23/) and at the `v23-final` tag. The npm packages `voidforge-build` and `voidforge-build-methodology` will be deprecated in favour of the plugin (not yet done).

## Codex and other harnesses

Lessons are markdown and the checks are POSIX shell, so `tools/export-codex.sh <dir>` writes the skills plus an `AGENTS.md` fragment. The hook, the Stop-hook campaign and `context: fork` are Claude Code only.

## Develop

```bash
bash tests/run.sh    # ~80 shell tests: checks, guard, debrief, review scope, install, campaign, Stop hook
bash tools/lint.sh   # lesson fields, unique IDs, named checks exist, always-on budget, JSON, guard size
```

Health metric: more than 70% of commits should change lessons, checks or tests, not VoidForge machinery. v23 ended at 13%. If machinery dominates for two months, delete something.

MIT licensed.
