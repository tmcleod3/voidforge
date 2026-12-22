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
