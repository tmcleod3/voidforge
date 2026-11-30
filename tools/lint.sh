#!/usr/bin/env bash
# lint.sh — structural checks for the corpus and plugins. Run in CI and before every release.
set -u
R="$(cd "$(dirname "$0")/.." && pwd)"; cd "$R"
err=0; e() { echo "lint: $*"; err=1; }

# 1. Every lesson has the required fields, a unique ID, and any named check exists.
ids="$(grep -hoE '^### VF-[0-9]+' plugins/voidforge/rules/*.md | cut -c5-)"
dups="$(printf '%s\n' "$ids" | sort | uniq -d)"; [ -z "$dups" ] || e "duplicate lesson IDs: $dups"
for f in plugins/voidforge/rules/*.md; do
  head -1 "$f" | grep -q '^---$' || e "$f: missing frontmatter"
  awk 'NR==1{next} /^---$/{exit} /paths:/{p=1} END{exit !p}' "$f" || e "$f: frontmatter has no paths:"
  awk -v f="$f" '
    function done_() { if (id != "") for (k in need) if (!(k in got)) { printf "lint: %s %s missing **%s:**\n", f, id, k; bad = 1 } delete got }
    BEGIN { need["Trigger"]; need["Symptom"]; need["Fix"]; need["Source"] }
    /^### / { done_(); id = $2; next }
    /^- \*\*[A-Za-z ]+:\*\*/ { k = $0; sub(/^- \*\*/, "", k); sub(/:\*\*.*/, "", k); got[k] = 1 }
    END { done_(); exit bad }' "$f" || err=1
  for c in $(grep -oE 'vf-check [a-z-]+' "$f" | awk '{print $2}' | sort -u); do
    [ -f "plugins/voidforge/checks/$c.sh" ] || e "$f names missing check '$c'"
  done
done
n="$(printf '%s\n' "$ids" | grep -c .)"; [ "$n" -le 60 ] || e "corpus has $n lessons; the design caps it at 60 — merge or retire some"

# 2. Skills and agents have frontmatter with name + description; budget the always-on text.
total=0
for f in plugins/*/skills/*/SKILL.md plugins/*/agents/*.md; do
  awk 'NR==1&&/^---$/{f=1;next} f&&/^---$/{exit} f&&/^name:/{n=1} f&&/^description:/{d=1} END{exit !(n&&d)}' "$f" || e "$f: needs name and description"
  # model-invocable skills and all agents are listed every session
  if ! awk 'NR==1{next} /^---$/{exit} /^disable-model-invocation: *true/{x=1} END{exit !x}' "$f"; then
    c="$(awk 'NR==1{next} /^---$/{exit} /^description:/{sub(/^description: */,""); print}' "$f" | wc -c)"
    total=$((total + c))
  fi
done
echo "always-on description text: $total chars (~$((total / 4)) tokens)"
[ "$total" -le 4000 ] || e "always-on descriptions exceed 4000 chars (~1k tokens)"

# 3. Scripts parse; shellcheck when available.
for s in $(grep -rlE '^#!/usr/bin/env bash' plugins tools tests); do bash -n "$s" || e "$s: syntax error"; done
for s in plugins/*/checks/lib.sh; do bash -n "$s" || e "$s: syntax error"; done
if command -v shellcheck >/dev/null; then
  shellcheck -S error $(grep -rlE '^#!/usr/bin/env bash' plugins tools tests) || err=1
fi
for j in .claude-plugin/marketplace.json plugins/*/.claude-plugin/plugin.json plugins/*/hooks/hooks.json; do
  jq -e . "$j" >/dev/null || e "$j: invalid JSON"
done

# 4. Guard hook stays small (a hard rule; the v23 gate started small too).
[ "$(wc -l < plugins/voidforge/hooks/guard.sh)" -lt 80 ] || e "guard.sh must stay under 80 lines"
[ $err -eq 0 ] && echo "lint: ok ($n lessons)"
exit $err
