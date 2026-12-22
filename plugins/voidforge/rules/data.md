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
---

# VoidForge field lessons: databases, migrations, tenancy and RLS

Run the named check when one exists: `~/.voidforge/bin/vf-check <name>`.

### VF-24 · A SUPERUSER or BYPASSRLS test role makes every RLS test pass
- **Trigger:** writing tenant-isolation or row-level-security tests, or test DB fixtures.
- **Symptom:** isolation tests are green, and stay green when you delete the policy. The test connection's role bypasses RLS: Postgres superusers always do, and Docker images default to one.
- **Fix:** run the assertions as a non-owner app role (`SET LOCAL ROLE app_user` inside a SAVEPOINT, the `db_as_app` fixture pattern). The table owner also bypasses RLS unless `FORCE ROW LEVEL SECURITY` is set.
- **Verify:** drop or disable the policy. At least one test must go red.
- **Check:** `vf-check bypassrls [database-url]`
- **Source:** pattern `rls-test-fixture.py`; multi-tenant field reports.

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
