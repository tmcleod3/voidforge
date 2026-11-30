#!/usr/bin/env bash
# about: VF-24 — the DB role your tests connect as cannot bypass row-level security
# usage: bypassrls.sh [DATABASE_URL]   (defaults to $TEST_DATABASE_URL, then $DATABASE_URL)
#   Call it from test setup, against the exact URL the tests use.
. "$(dirname "$0")/lib.sh"
url="${1:-${TEST_DATABASE_URL:-${DATABASE_URL:-}}}"
[ -n "$url" ] || { vf_skip bypassrls "no DATABASE_URL given"; exit 2; }
command -v psql >/dev/null || { vf_skip bypassrls "psql not installed"; exit 2; }
row="$(psql "$url" -XAtq -v ON_ERROR_STOP=1 -c \
  "select current_user, rolsuper, rolbypassrls from pg_roles where rolname = current_user" 2>&1)" || {
  vf_skip bypassrls "could not connect: ${row%%$'\n'*}"; exit 2; }
user="${row%%|*}"; rest="${row#*|}"; super="${rest%%|*}"; bypass="${rest#*|}"
if [ "$super" = "t" ] || [ "$bypass" = "t" ]; then
  vf_fail bypassrls "role '$user' has SUPERUSER=$super BYPASSRLS=$bypass — RLS tests on this connection are vacuous"
  vf_fired VF-24 bypassrls "role $user super=$super bypass=$bypass"; exit 1
fi
owned="$(psql "$url" -XAtq -c "select count(*) from pg_class c join pg_roles r on r.oid=c.relowner where r.rolname=current_user and c.relrowsecurity and not c.relforcerowsecurity" 2>/dev/null || echo 0)"
if [ "${owned:-0}" -gt 0 ] 2>/dev/null; then
  vf_fail bypassrls "role '$user' OWNS $owned RLS table(s) without FORCE ROW LEVEL SECURITY — owners bypass policies"
  vf_fired VF-24 bypassrls "role $user owns $owned unforced RLS tables"; exit 1
fi
vf_pass bypassrls "role '$user' is subject to RLS"
