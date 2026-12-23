---
paths:
  - "**/migrations/**"
  - "**/migrate*"
  - "**/*.sql"
  - "**/prisma/**"
  - "**/schema.prisma"
  - "**/alembic/**"
  - "**/drizzle/**"
  - "**/supabase/**"
  - "**/*rls*"
  - "**/*tenant*"
  - "**/conftest.py"
  - "**/db/**"
  - "**/*retry*"
  - "**/*idempot*"
  - "**/integrations/**"
---

# VoidForge field lessons: databases, migrations, tenancy and RLS

Run the named check when one exists: `~/.voidforge/bin/vf-check <name>`.

### VF-24 · A SUPERUSER or BYPASSRLS test role makes every RLS test pass
- **Trigger:** writing tenant-isolation or row-level-security tests, or test DB fixtures.
- **Symptom:** isolation tests are green, and stay green when you delete the policy. The test connection's role bypasses RLS: Postgres superusers always do, and Docker images default to one.
- **Fix:** run the assertions as a non-owner app role (`SET LOCAL ROLE app_user` inside a SAVEPOINT, the `db_as_app` fixture pattern). The table owner also bypasses RLS unless `FORCE ROW LEVEL SECURITY` is set.
- **Verify:** drop or disable the policy. At least one test must go red.
- **Also:** RLS covers SQL, not process caches. A cache of rows (options, schema, dedup results) filled by whichever tenant came first is served to the next without touching SQL. Key every such cache by the session's tenant. To test, seed a second tenant with a canary value in every table, use the app as that tenant first, then walk every endpoint as the first tenant and look for the canary.
- **Check:** `vf-check bypassrls [database-url]`
- **Source:** pattern `rls-test-fixture.py`; multi-tenant field reports; field report, December 2026.

### VF-25 · Idempotent boot-time DDL still fails on ownership
- **Trigger:** `CREATE TABLE IF NOT EXISTS`, `CREATE INDEX` or a migration runner executed at app boot.
- **Symptom:** it works in dev, which uses one role for everything. In prod, with split roles, boot fails with `must be owner of table`, or worse, serves a half-migrated schema.
- **Fix:** run migrations as the owning role in a deploy step, not at boot. Or grant the app role what the boot DDL needs, and check with `SELECT tablename, tableowner FROM pg_tables WHERE schemaname='public'`.
- **Source:** FR #354.

### VF-26 · Migration dry-runs must diff against live state
- **Trigger:** a data migration with a dry-run or mapping table.
- **Symptom:** the dry-run is clean, but the real run misses rows created at runtime (OAuth connections, multi-account entries).
- **Fix:** the dry-run queries the live tables and reports unmapped rows. Do not validate only against the authored mapping.
- **Source:** LESSONS (Kongo v6.1).

### VF-27 · Every write path to the same data needs the same safety
- **Trigger:** adding a second endpoint, job or script that mutates an existing table.
- **Symptom:** the new path skips the lock, transaction, version check or validation that the original had. Data corruption follows.
- **Fix:** grep every writer of the table (`UPDATE <table>`, `.update(`, ORM model writes) and align their safety mechanisms.
- **Source:** Picard "Data Mutation Parity"; Thanos sibling verification.

### VF-28 · Before a destructive data fix, check what a backup can restore
- **Trigger:** a recovery or cleanup that deletes or nulls rows, especially right after an incident.
- **Symptom:** the recovery destroys more than the incident did (251 DB fields cleared after 250 files were lost).
- **Fix:** snapshot first (`pg_dump -t <table>`), scope the statement with a `WHERE` you have `SELECT`ed first, and run it in a transaction you inspect before `COMMIT`.
- **Source:** FR #103.

### VF-29 · Credential-store deletion needs a consumer inventory off-repo
- **Trigger:** deleting or migrating `.env` files, vault entries, `~/.netrc`, `~/.git-credentials` or similar.
- **Symptom:** a cron job, systemd unit, PM2 app or login shell that read the store breaks days later.
- **Fix:** before deletion, search crontab, systemd units, PM2 ecosystem files and shell profiles, not just the repo. Re-trigger each consumer after migrating.
- **Source:** FR #394; pattern `credential-store-migration.md`.

### VF-56 · A queued DDL lock stalls every reader behind it
- **Trigger:** `ALTER TABLE`, `CREATE INDEX` or other lock-taking DDL on a live Postgres database, including a "harmless" dry run inside `BEGIN … ROLLBACK`.
- **Symptom:** the statement hangs or times out. Many `ALTER TABLE` forms need ACCESS EXCLUSIVE (some take weaker locks; check the manual for the form you use) and wait behind any open transaction on the table, such as a worker idle in transaction or holding a read lock through a slow model or network call. While an ACCESS EXCLUSIVE request waits, later queries on that table queue behind it.
- **Fix:** keep transactional DDL short and use `SET LOCAL lock_timeout = '10s'` inside its transaction (plain `SET` outlives the transaction). Handle operations that can't run in a transaction, such as `CREATE INDEX CONCURRENTLY`, separately, with a session-level timeout you reset. Give app roles `idle_in_transaction_session_timeout` and `lock_timeout`, and turn on `log_lock_waits`. In code, commit or end the read transaction before any network or model call.
- **Source:** field report, December 2026.

### VF-57 · Retrying a create makes duplicates
- **Trigger:** an API call that creates something (a page, record or message) wrapped in a generic retry on timeouts, transport errors and 5xx. Also a check-then-create that uses the provider's search to see whether the object exists.
- **Symptom:** duplicate objects. The first create succeeded and only its response was lost, so the retry made a second one. Search indexes lag, so a second creator misses an object made seconds earlier.
- **Fix:** send a stable idempotency key where the API supports one. Otherwise, after an ambiguous failure, settle the outcome through an authoritative lookup (by a key you chose or by exact properties) or a durable record of the operation, not the provider's search. An in-process memo of recent creates helps against search lag, but not across workers or restarts. If success is still uncertain, stop retrying automatically and report it.
- **Verify:** a test makes the first create succeed but drop its response. Exactly one object exists afterwards.
- **Source:** field report, December 2026.
