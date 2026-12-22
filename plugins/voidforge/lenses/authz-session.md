# Lens: authz and sessions

Trace every request path the diff touches: route registration → middleware → handler → service → query. Never assume a control exists; read it.

- **Identity binding.** Who is the principal at the end of each path? For OAuth/OIDC, Apple and Google, magic links and webhooks: is identity taken from something verified (a signed token claim with `email_verified`, your own reference ID carried through checkout), or from an attacker-influenced field such as an email in a payload? Check *every* sibling provider path; asymmetry between them is the classic bug (VF-30, VF-31).
- **Authorization on every object access.** Each user-scoped read and write filters by owner or tenant in the query itself (no IDOR). A missing check returns 404, not 403.
- **Fail closed.** Default and else branches deny. Missing config throws. No `?? 'dev-secret'` (VF-34).
- **Secrets.** Constant-time compares (VF-33). Nothing secret is logged, echoed in errors, or sent to analytics.
- **Session transitions.** Pending writes are cancelled on sign-out or switch (VF-32). Tokens rotate on privilege change. Logout really invalidates the session server-side.
- **Rate limits and IP.** Limiter keys come from a trusted IP source, never the first `X-Forwarded-For` hop (VF-17).
- **Idempotency and replay.** Webhooks verify the signature over the raw body, dedupe by event ID, and never delete the key because a later step failed.
- Repro preference: a request, run with curl or a test, that crosses the boundary as the wrong user.
