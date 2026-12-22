---
paths:
  - "**/auth/**"
  - "**/*auth*"
  - "**/*session*"
  - "**/*login*"
  - "**/*signin*"
  - "**/*oauth*"
  - "**/*sso*"
  - "**/*webhook*"
  - "**/webhooks/**"
  - "**/middleware.*"
  - "**/*rate*limit*"
  - "**/*billing*"
  - "**/*payment*"
  - "**/*checkout*"
---

# VoidForge field lessons: auth, sessions, webhooks, payments

These passed green CI in real projects. Treat each as a review question for the code you are writing.

### VF-30 · Never link accounts on an unverified email claim
- **Trigger:** Sign in with Apple, Google or any OIDC provider that links to or merges an existing account by email.
- **Symptom:** account takeover. One provider's exchange checked `email_verified`; the sibling provider's didn't. 429 green tests did not catch it.
- **Fix:** link by email only when the IdP asserts the email is verified, for *every* provider path. Apple sends `email_verified` as a string or a boolean, and private-relay addresses complicate it. Otherwise create a new account or require a signed-in linking step.
- **Verify:** a test signs in through each provider with `email_verified: false` and an existing user's email. It must not get that user's session.
- **Source:** FR #388.

### VF-31 · Resolve the webhook's user from what *you* sent, not from the payload's email
- **Trigger:** a payment or subscription webhook that grants entitlements.
- **Symptom:** an email fallback grants premium to the wrong user. HMAC and idempotency were verified, but the identity trust boundary wasn't.
- **Fix:** carry your own user ID through checkout (client reference or metadata) and resolve by it. Remove email-match fallbacks. Never delete an idempotency key because a later DB write failed, or a forced error replays the event.
- **Source:** FR #296.

### VF-32 · Cancel account-scoped pending writes on every auth transition
- **Trigger:** debounced or throttled saves, queued requests, or optimistic writes in an app with sign-out or account switching.
- **Symptom:** a write scheduled by user A fires after sign-out, under user B's cookie. That is a silent cross-account write.
- **Fix:** on sign-out, user switch or token rotation, clear the timers and abort in-flight requests. Bind the principal into the request when it is scheduled, so a late fire fails closed.
- **Source:** FR #371.

### VF-33 · Compare secrets in constant time
- **Trigger:** comparing OTPs, reset tokens, API keys, CSRF tokens or webhook signatures.
- **Symptom:** `===` on a secret leaks it byte by byte through timing. One codebase used `timingSafeEqual` for CSRF but `!==` for its OTP.
- **Fix:** use `crypto.timingSafeEqual` on equal-length buffers, or `hmac.compare_digest`.
- **Source:** FR #36.

### VF-34 · Security primitives fail closed
- **Trigger:** an encryption helper, permission gate, content filter or visibility rule with a default branch.
- **Symptom:** `encrypt()` returns plaintext when the key is unset, or the unknown case in a privacy gate allows access.
- **Fix:** throw on missing configuration. The default branch denies. A hardcoded fallback (`?? 'dev-secret'`) is an incomplete fix, so grep for it.
- **Source:** Kenobi learnings; LESSONS "Fail-open defaults".

### VF-35 · Don't await best-effort side effects on the sign-in path
- **Trigger:** analytics, audit or cache-warm calls inside a login or callback handler.
- **Symptom:** when the telemetry backend is slow or down, nobody can sign in.
- **Fix:** queue the call, or fire it without awaiting and catch errors. Keep the auth path dependent only on auth.
- **Source:** FR #352.

### VF-36 · NextAuth v5 wraps errors thrown in `authorize()`
- **Trigger:** custom error messages from a credentials provider.
- **Symptom:** every failure reaches the client as a generic `CredentialsSignin`. Auto-login after signup with verification required sends duplicate emails.
- **Fix:** fetch the specific reason from a separate endpoint. Don't auto-login when verification is required, and don't redirect verification links into authenticated routes.
- **Source:** FR #115.

### VF-37 · Encrypting a field at rest doesn't cover its other exits
- **Trigger:** adding encryption to a stored field.
- **Symptom:** the DB copy is encrypted, but pub/sub messages, SSE or WebSocket broadcasts, logs and API responses still carry plaintext.
- **Fix:** grep the variable through every consumer in the same change.
- **Source:** Kenobi "Encryption Egress Audit".
