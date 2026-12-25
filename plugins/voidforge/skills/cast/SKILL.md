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

**Session call signs** (opt-in, off by default). Each session claims one free character for its whole life, so no name is in use twice at once:

- `bash "${CLAUDE_SKILL_DIR}/callsign.sh" on` keeps the register on this machine (`~/.voidforge/callsigns/`). `on <git-url>` shares it through a git repo of your own, so names are unique across machines: the first push wins, and a refused push means someone was first, so the script picks again. `off` stops new claims.
- At session start the hook claims a name and tells the agent; type `/rename <name>` to set the session title. Resume and compact keep the name.
- A name is freed when the session ends, or after 24 hours without a sign of life (`VF_CALLSIGN_TTL`); a prompt renews it at most every 6 hours.
- `claim NAME --session ID` asks for a given name, `hold NAME` keeps one for a long-lived job, `free NAME` releases one, `list` shows who holds what. Stark is never drawn at random (`VF_CALLSIGN_RESERVED`).
- Herdr, optional: `callsign.sh herdr SPACE-ID NAME` renames that space; set `VF_HERDR_SPACE_ID` to do it at session start. Giving a running session a space of its own is Herdr's job, not this script's.
- A register file holds the name, session id, short host name and times. Keep a shared register private.
