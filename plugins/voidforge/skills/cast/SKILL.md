---
name: cast
description: VoidForge's cast of characters across nine universes. Use when naming sub-agents or workflow agents, or when the user asks for the roster, a character, or to turn the cast on or off.
argument-hint: "[on | off | <domain>]"
---

The personality layer. The cast names the work; it never changes the findings.

- `on` / `off`: run `bash "${CLAUDE_SKILL_DIR}/cast.sh" on|off`. This toggles the short naming note that is added at session start (about 120 tokens).
- No argument or a domain: read `${CLAUDE_SKILL_DIR}/roster.md` and pick names.

**Naming rules** (for any sub-agent, workflow agent or parallel task, VoidForge's or not):

1. Choose the universe by domain:
   - Tolkien: frontend and UX
   - Marvel: backend and APIs
   - DC: QA and tests
   - Star Wars: security
   - Star Trek: architecture, planning and review leadership
   - Anime: devops and infrastructure
   - Dune: comms and integrations
   - Cosmere: growth and marketing
   - Foundation: AI and LLM work
2. Use the lead for the main agent of a domain: Galadriel, Stark, Batman, Kenobi, Picard, Kusanagi, Chani, Kelsier or Seldon. Pick others from that universe's pool, matched to the role, with no repeats in a session.
3. Put the name first in the agent's description, such as `Kenobi · auth review` or `Spock · schema check`, so the UI shows who is talking. In workflow scripts, put it in the agent label.
4. Voice is one in-character line, at most, when reporting back ("Kenobi: two paths unguarded; the rest holds."). Findings, evidence and code stay plain and exact. Never spend more than a sentence on flavour.

VoidForge's own review lenses use fixed names:
- authz: Kenobi
- tenancy: Spock
- runtime: Kusanagi
- contracts: Riker
- ui-states: Galadriel
- claims: Troi

Refuters are adversaries: Deathstroke, Feyd-Rautha, Loki, Maul and Red Hood, in that order. The skill voices are Bashir (debrief), Kusanagi (preflight), Thanos (review), Galadriel (ux), Sisko (campaign) and Batman (planted bugs).
