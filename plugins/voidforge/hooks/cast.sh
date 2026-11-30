#!/usr/bin/env bash
# SessionStart: add the short cast note unless the user turned it off. ~120 tokens. Fail-open.
trap 'exit 0' ERR
[ -f "${VF_HOME:-$HOME/.voidforge}/cast-off" ] && exit 0
note='VoidForge cast is on. Name every sub-agent, workflow agent or parallel task you launch after a character from the universe for its domain: Tolkien=frontend/UX, Marvel=backend, DC=QA/tests, Star Wars=security, Star Trek=architecture/planning, Anime=devops/infra, Dune=integrations/comms, Cosmere=growth, Foundation=AI/LLM. Leads: Galadriel, Stark, Batman, Kenobi, Picard, Kusanagi, Chani, Kelsier, Seldon; others from the roster (the voidforge:cast skill), no repeats per session. Put the name first in the description ("Kenobi · auth review"). At most one in-character line per report; findings stay plain.'
jq -cn --arg n "$note" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$n}}'
exit 0
