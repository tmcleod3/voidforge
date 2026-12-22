---
name: prd
description: Sisko's PRD interview. Turns an idea into .voidforge/campaign/PRD.md with numbered requirements ([R1], [R2]…) that missions and the claims table can trace.
disable-model-invocation: true
argument-hint: "[idea or path to notes]"
---

*Sisko runs the war room. Direct questions, real answers, then a plan you can hold him to.*

Interview the user in five short acts. Ask one act at a time, at most four questions per act, and skip anything `$ARGUMENTS` or the existing repo already answers. Read the repo first if one exists.

1. **Vision.** What it is in one sentence, who it's for, and what "it worked" looks like in a month.
2. **Users and flows.** The 3–6 flows that matter, each as a short sequence of steps. Which one is the critical path?
3. **Scope.** What is in v1 and what is explicitly out. Integrations, payments, auth, multi-tenancy, AI features.
4. **Constraints.** Stack, hosting and deploy target, data stores, budgets, deadlines, compliance. Flag contradictions: payments without auth, websockets on a static host, workers on serverless, per-item gating with no roles.
5. **Done.** For each flow, how a script could tell it works: a command, a request, a test, a screenshot that must exist.

Then write `.voidforge/campaign/PRD.md`:

- A title, the one-liner, and the users.
- **Requirements** as one line each, in the form `- [R<n>] <testable statement>`, numbered in priority order. Every flow and every in-scope item becomes at least one requirement. A requirement that cannot be tested gets rewritten until it can.
- **Out of scope**, **Constraints**, and **Open questions** sections. Only the user can close an open question. Mark any number or limit you suggested `(proposed, confirm)`.

Show it, apply the user's corrections, and finish with: "Next: `/voidforge-campaign:campaign` plans the missions."
