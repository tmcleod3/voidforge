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
  - "**/*signup*"
  - "**/*sign-up*"
  - "**/*registration*"
  - "**/*invite*"
  - "**/*ssrf*"
  - "**/*safe*fetch*"
  - "**/*url*guard*"
---

# VoidForge field lessons: auth, sessions, webhooks, payments

These passed green CI in real projects. Treat each as a review question for the code you are writing.

### VF-30 · Never attach an account or a password to an email its owner hasn't confirmed
- **Trigger:** Sign in with Apple, Google or any OIDC provider that links to or merges an existing account by email. Also email-and-password sign-up or invitations in an app that already has accounts, invites or bookings tied to an email address.
- **Symptom:** account takeover. One provider's exchange checked `email_verified`; the sibling provider's didn't. 429 green tests did not catch it. In sign-up, a password typed at registration and stored until the confirmation link is clicked lets a stranger pre-register someone else's address: when the owner confirms, the stranger's password is on the owner's account.
- **Fix:** link by email only when the IdP asserts the email is verified, for *every* provider path. Apple sends `email_verified` as a string or a boolean, and private-relay addresses complicate it. Otherwise create a new account or require a signed-in linking step. For sign-up, take only a name and an email, and ask for the password on the page the confirmation link opens. Answer a known and an unknown address the same way in public (same screen, similar timing); by email, send an existing address a sign-in link instead. Give account emails their own rate limit so they can't exhaust the sign-in link limit.
- **Verify:** a test signs in through each provider with `email_verified: false` and an existing user's email; it must not get that user's session. A second test registers a victim's address as a stranger, the victim completes the confirmation link, and the stranger's password does not sign in.
- **Source:** FR #388; field report, December 2026.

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

### VF-58 · An SSRF guard that checks only the name, or swallows its own refusal
- **Trigger:** code that fetches a URL a user or a document supplied, behind a guard against internal addresses.
- **Symptom:** internal addresses get through. In one guard the refusal was a subclass of `ValueError`, raised inside `try: ipaddress.ip_address(host) except ValueError`, so the guard's own `except` caught it and an IP-literal URL passed. Checks on the hostname alone are bypassed by DNS and by redirects, and a check followed by a separate lookup in the HTTP client can get a different answer the second time (DNS rebinding).
- **Fix:** work out the condition inside the `try`, and raise the refusal after it. Resolve the hostname, check every resolved address, and connect only to an address you validated, keeping the original hostname for the Host header and TLS verification. Follow redirects yourself and repeat the validation and pinning on every hop.
- **Verify:** in tests, make the resolver fail the test if it is called, and prove refused inputs (IP literals, internal names) never reach DNS. Add a test where an allowed host redirects to an internal address, and one where successive DNS answers differ (public, then internal).
- **Source:** field report, December 2026.
