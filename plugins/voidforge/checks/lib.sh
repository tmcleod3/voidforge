# shellcheck shell=bash
# Shared helpers for VoidForge checks. Sourced, never executed.
VF_HOME="${VF_HOME:-$HOME/.voidforge}"

# vf_fired <lesson> <check> <detail> — record that a lesson caught something.
vf_fired() {
  mkdir -p "$VF_HOME" 2>/dev/null || return 0
  printf '%s\tcheck\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" "$(pwd)" "$3" \
    >> "$VF_HOME/fired.log" 2>/dev/null || true
}
vf_pass() { printf 'PASS  %-15s %s\n' "$1" "$2"; }
vf_fail() { printf 'FAIL  %-15s %s\n' "$1" "$2"; }
vf_skip() { printf 'SKIP  %-15s %s\n' "$1" "$2"; }

# vf_scripts <dir> — candidate shell/deploy files tracked in a project (or found, if not git).
vf_scripts() {
  local d="$1"
  if git -C "$d" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "$d" ls-files --cached --others --exclude-standard -- '*.sh' '*.bash' 'Makefile' '*/Makefile' '*.yml' '*.yaml' 'Procfile' '*deploy*' \
      | sed "s|^|$d/|" | sort -u
  else
    find "$d" \( -name node_modules -o -name .git \) -prune -o -type f \
      \( -name '*.sh' -o -name '*.bash' -o -name Makefile -o -name '*.yml' -o -name '*.yaml' -o -name '*deploy*' \) -print
  fi
}

# vf_join_lines <file> — print logical lines (backslash continuations joined) as "lineno:text".
vf_join_lines() {
  awk '{ if (buf == "") start = NR; line = $0
         if (sub(/\\[ \t]*$/, "", line)) { buf = buf line " "; next }
         print start ":" buf line; buf = "" }
       END { if (buf != "") print start ":" buf }' "$1"
}

# vf_rsync_risky <command text>: exit 0 (risky) if any rsync in it deletes on the receiver with no
# clear protection for a runtime-content folder. Shared by guard.sh (VF-01 ask) and rsync-excludes.sh.
# Text only: never evaluates the input. Each rsync is judged alone (split at && || ; | newline);
# comments, the -e/--rsh value and a leading sudo/path are dropped; quotes are removed.
# Passes: dry run; a filter file (--exclude-from, -F, --filter merge); a rule naming the folder itself
# (uploads, uploads/, uploads/*, **/uploads/***), not something inside it. --delete-excluded: only P/protect.
# Known limits (ask or pass wrongly, accepted to stay a small grep, not a parser):
#   quoted names with spaces ('uploads old/'); rule order (--include before --exclude, '!' clears);
#   sender-only H rules; a filter file's contents are trusted unseen; protecting .env alone passes;
#   --list-only, --max-delete=0 and a quoted rsync inside grep/echo still ask.
VF_RT='uploads|avatars|media|storage|data|shared|backups?|\.env|user-?content'
vf_rsync_risky() {
  local seg a rule risky=1 nl=$'\n' in="$1"
  in="${in//\\$nl/ }"                      # join backslash-continued lines
  while IFS= read -r seg; do
    seg="$(printf '%s' "$seg" | tr '\t' ' ' | sed -E "s/(^|[[:space:]])#.*//; s/(-e|--rsh)([[:space:]]+|=)('[^']*'|\"[^\"]*\"|[^[:space:]]+)//g" | tr -d "\"'")"
    a="$(printf '%s' "$seg" | sed -nE 's/^[[:space:]]*(sudo([[:space:]]+-[^[:space:]]+)*[[:space:]]+)?([^[:space:]]*\/)?rsync([[:space:]]+(.*)|$)/ \5 /p')"
    [ -n "$a" ] || continue
    printf '%s' "$a" | grep -Eq -- ' --del(ete[-a-z]*)? ' || continue
    printf '%s' "$a" | grep -Eq -- ' --dry-run | -[a-zA-Z]*n[a-zA-Z]* ' && continue
    printf '%s' "$a" | grep -Eq -- ' --exclude-from| -[a-zA-Z]*F | --filter[= ]+(:|\.|merge|dir-merge)| -f ?(:|\.)' && continue
    rule='(--filter[= ]+|-f ?)(P|protect)[ _]+'
    printf '%s' "$a" | grep -Eq -- ' --delete-excluded ' || rule="((--exclude[= ]+)|(--filter[= ]+|-f ?)((-r?|P|protect|exclude)[ _]+))"
    printf '%s' "$a" | grep -Eq -- " $rule([^ ]*/)?($VF_RT)(/|/\*|/\*\*|/\*\*\*)? " && continue
    risky=0
  done < <(printf '%s\n' "$in" | awk '{gsub(/&&|\|\||;|\|/,"\n"); print}')
  return $risky
}
