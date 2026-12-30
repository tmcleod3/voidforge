---
name: done-check
description: Use when asked whether a campaign, mission or PRD requirement is done or shipped, in a repo with .voidforge/campaign/. Answers from vf-mission output (claims table and ledger), never from memory or prose.
---

Answer only from the script:

```bash
bash "${CLAUDE_SKILL_DIR}/../../bin/vf-mission" list
bash "${CLAUDE_SKILL_DIR}/../../bin/vf-mission" claims
```

Report each requirement's status exactly as printed. A requirement is done only if it shows `PASS`. If a line below the claims table says a mission passed at an earlier commit, say so too: it passed then, nobody has seen it hold now. `OPEN`, `FAIL`, `UNMAPPED` and `pending` all mean not done. `BLOCKED` means not built, by agreement. If the user asks about a single mission, run `vf-mission run <M>` to re-check it at the current commit instead of quoting an old result.
