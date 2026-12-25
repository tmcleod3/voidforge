# Lens: tenancy and data integrity

- **RLS and tenant isolation are real.** Policies exist for every new table. The app connects as a non-owner role. Tests run as that role and would fail if the policy were dropped (VF-24). `FORCE ROW LEVEL SECURITY` where the owner connects.
- **Every query is scoped.** Raw SQL, ORM calls, background jobs and admin scripts all filter by tenant. Jobs and daemons that run without a request context use an explicit scope, not a missing one.
- **Mutation parity.** List every writer of each table the diff writes. Do they share the same locking, transaction, validation and version checks (VF-27)?
- **Migrations.** Backward-compatible for the running version, batched on large tables, reversible or explicitly not. Boot-time DDL vs role ownership (VF-25). A dry-run that diffs against live rows (VF-26).
- **Correctness under concurrency.** Check-then-act without a lock or a unique constraint. A Node mutex with an `await` between the check and the set. Confirm-then-write: the value the person saw belongs in the `WHERE` of the update, since a separate comparison before it leaves the gap open.
- **Data loss.** Anything that deletes, truncates or overwrites must have a snapshot or a scoped `WHERE` (VF-28).
- Repro preference: a test, or a two-tenant script, showing tenant A reading or writing tenant B's row, or a failing constraint.
