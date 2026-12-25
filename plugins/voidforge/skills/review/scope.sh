#!/usr/bin/env bash
# scope.sh [BASE] — describe the diff for /voidforge:review.
# Prints: base, changed files, changed line count, matched rules files, risk flags, suggested lenses.
set -u
here="$(cd "$(dirname "$0")" && pwd)"
rules="$(cd "$here/../../rules" && pwd)"
lenses="$(cd "$here/../../lenses" && pwd)"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "not a git repo" >&2; exit 2; }
base="${1:-}"
if [ -z "$base" ]; then
  for b in origin/main origin/master main master; do
    git rev-parse --verify -q "$b" >/dev/null && { base="$(git merge-base HEAD "$b")"; break; }
  done
fi
[ -n "$base" ] || base="HEAD"
git rev-parse --verify -q "$base^{commit}" >/dev/null || { echo "unknown base: $base" >&2; exit 2; }
# Dedupe the raw NUL-separated names first; only then show control chars as ? (one name, one line).
files="$( { git diff --name-only -z "$base"; git ls-files -z --others --exclude-standard; } |
  LC_ALL=C sort -zu | LC_ALL=C tr '\001-\037\177' '?' | tr '\0' '\n')"
lines="$(git diff --numstat "$base" | awk '{a+=$1; d+=$2} END {print a+d+0}')"

glob_re() { # glob -> ERE: **/ -> (.*/)? ; ** -> .* ; * -> [^/]* ; ? -> [^/]
  printf '%s' "$1" | sed -e 's/[.+(){}|^$]/\\&/g' -e 's/\*\*\//@DS@/g' -e 's/\*\*/@DD@/g' \
    -e 's/\*/[^\/]*/g' -e 's/?/[^\/]/g' -e 's/@DS@/(.*\/)?/g' -e 's/@DD@/.*/g'
}
matched=""
for rf in "$rules"/*.md; do
  globs="$(awk 'NR==1&&/^---$/{f=1;next} f&&/^---$/{exit} f&&/^ *- /{sub(/^ *- *"?/,""); sub(/"? *$/,""); print}' "$rf")"
  hit=0
  set -f
  for g in $globs; do
    re="^$(glob_re "$g")\$"
    printf '%s\n' "$files" | grep -Eq "$re" && { hit=1; break; }
  done
  set +f
  [ $hit -eq 1 ] && matched="$matched $(basename "$rf" .md)"
done

has() { printf '%s\n' "$files" | grep -Eiq "$1"; }
sel="contracts"
has 'auth|session|login|signin|oauth|sso|webhook|token|password|middleware|permission|role|billing|payment|checkout' && sel="$sel authz-session"
has 'migrat|\.sql$|prisma|alembic|drizzle|supabase|rls|tenant|/db/|models?/|repositor' && sel="$sel tenancy-data"
has 'deploy|\.service$|nginx|caddy|docker|compose|\.github/workflows|systemd|terraform|ecosystem|\.env|wrangler|vercel' && sel="$sel runtime-ops"
has '\.(tsx|jsx|vue|svelte|css|scss|html)$|/components?/|/pages?/|/app/' && sel="$sel ui-states"
has '(^|/)(prd|readme|changelog|roadmap)[^/]*\.md$|/docs/' && sel="$sel claims-vs-code"
risk=no; case " $sel " in *" authz-session "*|*" tenancy-data "*|*" runtime-ops "*) risk=yes ;; esac

echo "base: $base"
echo "changed_lines: $lines"
echo "changed_files: $(printf '%s\n' "$files" | grep -c .)"
echo "risk_paths: $risk"
echo "matched_rules:${matched:- none}"
for m in $matched; do echo "  $rules/$m.md"; done
echo "lenses: $sel"
for l in $sel; do echo "  $lenses/$l.md"; done
echo "files:"; printf '%s\n' "$files" | sed 's/^/  /' | head -200
