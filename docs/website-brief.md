# Brief: bring the VoidForge marketing site in line with v24

For a Claude Code session working in `voidforge-marketing-site`. The source of truth is the `v24-field-manual` branch of `tmcleod3/voidforge`: its `README.md`, `CHANGELOG.md` [24.0.0], and `plugins/`. Read those first. Where this brief and the repo disagree, the repo wins.

## Rules

1. **Prepare the change on a branch. Do not deploy** until v24 is merged and `claude plugin marketplace add tmcleod3/voidforge` works for a stranger. Until then the site would advertise an install path that fails.
2. **Derive every number from the repo at build time,** or delete it: lesson count (`grep -c '^### VF-' plugins/voidforge/rules/*.md`), check count, skill count, test count. The site drifted 12 ADRs behind once because counts were hardcoded (LEARNINGS LRN-10).
3. **Use no unmeasured adjectives:** no "production-grade", "full engineering team", or agent-count bragging. Claim only what the README claims, and include its caveat that the corpus is one developer's stack, measured by saves in `/voidforge:setup stats`.
4. **Keep the universes and characters.** They are now the cast layer (`/voidforge:cast`): every sub-agent gets a character name from its domain's universe, at about 120 tokens per session. The characters are identity, not product claims. Show them as the crew who run the skills, not as 264 specialists:
   - Bashir: debrief
   - Kusanagi: preflight
   - Thanos: review
   - Galadriel: UX
   - Sisko: campaign
   - Batman: planted bugs
   - Kenobi, Spock, Riker and Troi: review lenses
   - Deathstroke, Feyd-Rautha and Loki: refuters

## The new story (hero → sections)

- **Hero:** "The field manual for shipping agent-built software. Every production failure it has seen, put in front of the agent just before it repeats one."
- **Why it changed:** native Claude Code now does orchestration (sub-agents, workflows, `/code-review`, `/security-review`, `/goal`). VoidForge keeps what native lacks: real production traps from about 400 field reports, plus evidence-first review. It went from about 20k tokens per session to under 1k.
- **How lessons reach the agent,** most reliable first:
  1. Shell checks in your deploy scripts.
  2. A guard hook that asks before data-loss commands.
  3. Rules that load when a matching file is touched.
  4. A symptom-search skill.

  Use 2–3 real examples: rsync `--delete` wiping uploads (VF-01); an SPA catch-all making health checks lie (VF-02); a superuser test role making RLS tests vacuous (VF-24).
- **Review:** native review first, then lesson-seeded lenses, a refuter on every Critical/High, and verify-the-fix. The anecdote: it caught a Sign-in-with-Apple account takeover under 429 green tests.
- **Campaign (optional plugin):** PRD → missions with `done_when` shell checks. "Done" is `vf-mission` printing `M3 PASS 5/5 @ sha`, enforced by a Stop hook. Prose doesn't count.
- **Install:** the three `claude plugin …` lines from the README, plus `/voidforge:setup`.
- **Moving from v23:** `tools/unhook-v23.sh`. The npm packages will be deprecated (not yet done), and v23 is archived at the `v23-final` tag.

## Remove from the site

- The `npx voidforge-build` install and the wizard UI.
- The pages for 33 commands and 264 agents as a product feature.
- The Silver Surfer gate, Thumper/Telegram, Danger Room, Cultivation/Treasury/Portfolio, Deep Current, `/contextmeter`.
- The Holocron and Prophecy links, which now live under `archive/v23/`.
- Any stats sourced from v23.

## Done when

- `grep -riE 'npx voidforge-build|264|260\+|33 commands|silver surfer|holocron' src/` returns nothing, except deliberate archive or history mentions.
- Every number on the site comes from a build-time read of the repo.
- Desktop and mobile screenshots of every page have been read and checked.
- The install commands, copied from the site into a clean shell, work once v24 is published.
