# shellcheck shell=bash
# Shared helpers for VoidForge checks. Sourced, never executed.
VF_HOME="${VF_HOME:-$HOME/.voidforge}"
# In a git hook GIT_DIR and others point at the hook's repo and would win over the folder that a check is given.
[ -z "${!GIT_*}" ] || unset $(git rev-parse --local-env-vars 2>/dev/null)

# vf_clean <text> — control characters (newline, tab, ESC) from a file name become '?', so a name
# cannot fake an output line, send terminal escapes or add a field to the tab-separated logs.
vf_clean() { printf '%s' "$1" | LC_ALL=C tr '\001-\037\177' '?'; }
# vf_fired <lesson> <check> <detail> — record that a lesson caught something.
vf_fired() {
  mkdir -p "$VF_HOME" 2>/dev/null || return 0
  printf '%s\tcheck\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" "$2" "$(vf_clean "$(pwd)")" "$(vf_clean "$3")" \
    >> "$VF_HOME/fired.log" 2>/dev/null || true
}
vf_pass() { printf 'PASS  %-15s %s\n' "$1" "$2"; }
vf_fail() { printf 'FAIL  %-15s %s\n' "$1" "$2"; }   # callers pass file names through vf_clean
vf_skip() { printf 'SKIP  %-15s %s\n' "$1" "$2"; }

VF_NAMES=(-name '*.sh' -o -name '*.bash' -o -name Makefile -o -name '*.yml' -o -name '*.yaml' -o -name '*deploy*')
# vf_scripts <dir> — candidate shell/deploy files tracked in a project (or found, if not git).
# NUL-separated, so every file name arrives intact: git's "quoted\303\251" form, a newline, a | or &.
# Sorted with LC_ALL=C: a locale can collate two different names (two emoji) as one and drop it.
# Runs in a subshell with pipefail, so a git or find that fails gives a non-zero exit. Use vf_list, which checks it.
vf_scripts() (
  d="$1"; set -o pipefail; export LC_ALL=C
  case "$d" in -*) d="./$d" ;; esac   # a dir named -x is not an option to find
  if git -C "$d" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git -C "$d" ls-files -z --cached --others --exclude-standard -- '*.sh' '*.bash' 'Makefile' '*/Makefile' '*.yml' '*.yaml' 'Procfile' '*deploy*' \
      | sort -zu | while IFS= read -r -d '' f; do printf '%s/%s\0' "$d" "$f"; done
  else
    # -H: <dir> itself may be a symlink. Folders come along because macOS find says nothing (exit 0) about one it can list but not enter.
    find -H "$d" \( -name node_modules -o -name .git \) -prune -o \( -type d -o \
      \( -type f -o -type l \) \( "${VF_NAMES[@]}" \) \) -print0 \
      | while IFS= read -r -d '' f; do
          if [ -L "$f" ] || [ ! -d "$f" ]; then printf '%s\0' "$f"
          elif [ -r "$f" ] && [ ! -x "$f" ]; then printf 'find: %s: folder cannot be entered\n' "$(vf_clean "$f")" >&2; fi
        done
  fi
)

# vf_all_ignored <dir> <git's warning> — true if the warning is about a folder it could not open and git's rules
# ignore all that can be in it ("pgdata/*"; "pgdata/" needs no such care, git then never opens the folder).
# Sets VF_DIR to its name as seen from <dir>; git's warning has it from the top of the repo. Any doubt is
# false: a rule for some names only, a rule from outside a .gitignore, or a "!" rule that comes later or lies
# nearer to the folder and may take a file back.
vf_all_ignored() {
  local top pre l src n pat p g
  case "$2" in "warning: could not open directory '"*"': "*) ;; *) return 1 ;; esac
  VF_DIR="${2#*"'"}"; VF_DIR="${VF_DIR%"': "*}"
  top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" && pre="$(git -C "$1" rev-parse --show-prefix)" || return 1
  p="${VF_DIR%/}"; VF_DIR="${VF_DIR#"$pre"}"
  l="$(git -C "$top" check-ignore -v -- "$p/vf-probe" 2>/dev/null)" || return 1   # file:line:rule<TAB>path
  src="${l%%:*}"; l="${l#*:}"; n="${l%%:*}"; pat="${l#*:}"; pat="${pat%%$'\t'*}"
  case "$pat" in '!'*) return 1 ;; '*'|'**'|*'/*'|*'/**') ;; *) return 1 ;; esac
  while case "$p" in */*) p="${p%/*}"; g="$p/.gitignore" ;; *) p=""; g=.gitignore ;; esac; [ "$g" != "$src" ]; do
    [ -n "$p" ] || return 1
    [ ! -e "$top/$g" ] || { [ -r "$top/$g" ] && ! grep -q '^!' "$top/$g"; } || return 1
  done
  ! tail -n "+$((n+1))" "$top/$g" | grep -q '^!'
}
# vf_unlisted <check> <stderr file> [git dir] — a FAIL line for each folder that git or find could not open and for
# each error; true if there was one. Git's other warnings (an unreadable ~/.config/git, say) are harmless.
vf_unlisted() {
  local l found=1
  while IFS= read -r l; do [ -n "${3:-}" ] && vf_all_ignored "$3" "$l" && continue; vf_fail "$1" "not everything was scanned: $(vf_clean "$l")"; found=0
  done < <(LC_ALL=C grep -E '^(error|fatal|find): |^warning: could not open directory' "$2")
  return $found
}
# vf_list <check> <dir> — put the names from vf_scripts in files[]. If part of <dir> could not be listed,
# say so in FAIL lines and return 1: the caller must not end in PASS.
vf_list() {
  local f w rc; files=()
  vf_named "$1" "$2" folder || return 1
  w="$(mktemp -d "${TMPDIR:-/tmp}/vf-list.XXXXXX")" || { vf_fail "$1" "no temp dir; nothing scanned"; return 1; }
  vf_scripts "$2" > "$w/l" 2> "$w/e"; rc=$?
  while IFS= read -r -d '' f; do files+=("$f"); done < "$w/l"
  if vf_unlisted "$1" "$w/e" "$2"; then rc=1
  elif [ $rc -ne 0 ]; then vf_fail "$1" "listing the files failed (exit $rc); not everything was scanned"; fi
  rm -rf "$w"
  [ $rc -eq 0 ]
}
# vf_blocked <path> — true if <path> cannot be looked up because a folder above it, or above the target of a
# symlink on the way, cannot be entered. Such a file is not missing: [ -f ] is false for it, but it must be
# reported, not passed over. Gives up after 40 links, as the system does (a loop leads to no file).
vf_blocked() {
  local p="$1" q t hop=0
  [ -e "$p" ] && return 1
  while [ $((hop+=1)) -le 40 ]; do
    q="$p"
    while [ ! -L "$q" ]; do   # up to the nearest link or existing folder
      [ -d "$q" ] && { [ ! -x "$q" ]; return; }
      case "$q" in */*) q="${q%/*}" ;; *) return 1 ;; esac
    done
    t="$(readlink "$q"; echo .)"; t="${t%??}${p#"$q"}"   # the "." keeps a newline at the end of a name
    case "$t" in /*) p="$t" ;; *) case "$q" in */*) p="${q%/*}/$t" ;; *) p="$t" ;; esac ;; esac
  done
  return 1
}
# vf_named <check> <path> file|folder — a path given on the command line must exist and be of that kind (a link
# counts as what it leads to); if not, a FAIL line and return 1.
vf_named() {
  if [ -e "$2" ]; then
    case "$3" in file) [ -f "$2" ] && return 0 ;; *) [ -d "$2" ] && return 0 ;; esac
    vf_fail "$1" "'$(vf_clean "$2")' is not a ${3/#file/regular file}; not scanned"
  elif vf_blocked "$2"; then vf_fail "$1" "$(vf_clean "$2") is not readable; not scanned"
  else vf_fail "$1" "'$(vf_clean "$2")' not found; not scanned"; fi
  return 1
}

# vf_left_names <dir> — NUL-separated folders that the scans leave out on purpose. In git: ignored folders,
# nested repos (listed as "name/") and submodules; outside git: node_modules, and script links that lead to no file.
vf_left_names() (
  d="$1"; [ "$d" = / ] || d="${d%/}"; export LC_ALL=C
  case "$d" in -*) d="./$d" ;; esac
  if git -C "$d" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if git -C "$d" check-ignore -q .; then printf './\0'; exit; fi   # all of <dir> is ignored
    { git -C "$d" ls-files -z --others --ignored --exclude-standard --directory
      git -C "$d" ls-files -z --others --exclude-standard
    } | while IFS= read -r -d '' f; do case "$f" in */) printf '%s\0' "$f" ;; esac; done
    git -C "$d" ls-files --others --exclude-standard 2>&1 >/dev/null | while IFS= read -r l; do
      vf_all_ignored "$d" "$l" && printf '%s\0' "$VF_DIR"; done
    git -C "$d" ls-files -z --stage | while IFS= read -r -d '' f; do
      case "$f" in 160000\ *) printf '%s/\0' "${f#*$'\t'}" ;; esac; done
  else
    find -H "$d" -name .git -prune -o -type d -name node_modules -prune -print0 -o -type l \( "${VF_NAMES[@]}" \) -print0 |
      while IFS= read -r -d '' f; do
        if [ "$f" = "$d" ]; then printf './\0'
        elif [ ! -L "$f" ]; then printf '%s/\0' "${f#"$d"/}"
        elif [ ! -f "$f" ] && ! vf_blocked "$f"; then printf '%s\0' "${f#"$d"/}"; fi   # a blocked one is a FAIL
      done
  fi
) 2>/dev/null
# vf_left_out <dir> — after a result: one line with up to three of those folders and a count, or nothing.
# It never changes the exit code. `vf-check static` sets VF_LEFT_LATER and prints it once at the end.
vf_left_out() {
  local f prev="" n=0 self=0 out=""
  [ -z "${VF_LEFT_LATER:-}" ] && [ -d "$1" ] || return 0
  while IFS= read -r -d '' f || [ -n "$prev" ]; do
    [ "$f" = ./ ] && { self=1; continue; }
    if [ -n "$prev" ]; then case "$f" in "${prev%/}"/*) ;;   # sorted: git also lists the parent of an ignored folder
      *) n=$((n+1)); [ $n -gt 3 ] || out="$out${out:+, }$(vf_clean "$prev")" ;; esac; fi
    prev="$f"
  done < <(vf_left_names "$1" | LC_ALL=C sort -zu)
  [ $n -eq 0 ] && [ $self = 1 ] && { out=./; n=1; }
  [ $n -gt 3 ] && out="$out and $((n-3)) more"
  [ $n -eq 0 ] || printf 'Not looked at: %s\n' "$out"
  return 0
}

# vf_join_lines <file> — print logical lines (backslash continuations joined) as "lineno:text".
vf_join_lines() {
  awk '{ if (buf == "") start = NR; line = $0
         if (sub(/\\[ \t]*$/, "", line)) { buf = buf line " "; next }
         print start ":" buf line; buf = "" }
       END { if (buf != "") print start ":" buf }' < "$1"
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

# vf_cmdwords <command text>: one line per simple command (split at newline ; | & ( ) `), its words
# separated by \037, quotes removed and #-comments dropped. Text only: never evaluates the input.
vf_cmdwords() {
  printf '%s\n' "$1" | awk 'BEGIN { RS = "\001"; US = sprintf("%c", 31) }
  function put() { if (inw) { line = line (line == "" ? "" : US) w; w = ""; inw = 0 } }
  { s = $0; n = length(s); q = ""; w = ""; inw = 0; line = ""
    for (i = 1; i <= n; i++) { c = substr(s, i, 1)
      if (q != "") { if (c == q) q = ""; else if (c == "\\" && q == "\"" && i < n) { i++; w = w substr(s, i, 1) } else w = w c; continue }
      if (c == "\047" || c == "\"") { q = c; inw = 1; continue }
      if (c == "\\" && i < n) { i++; if (substr(s, i, 1) != "\n") { w = w substr(s, i, 1); inw = 1 } continue }
      if (c == "#" && !inw) { while (i < n && substr(s, i + 1, 1) != "\n") i++; continue }
      if (c == " " || c == "\t") { put(); continue }
      if (index("\n;|&()`", c)) { put(); if (line != "") print line; line = ""; continue }
      w = w c; inw = 1 }
    put(); if (line != "") print line }'
}

VF_RMPATH='( /( |$|\*)| ~/?( |$)|\$\{?HOME\}?/?( |$)|/var/lib|/srv/|/etc/|/opt/|uploads|avatars|backups?(/| |$)|/data(/| |$)| data/?( |$)|media/|pgdata|\.git( |$))'   # VF-14 paths; words are space-joined, quotes gone
# vf_proc_risk <command text>: prints pkill-trailing, pkill-self, prune-all, rm-data or fuser-kill for the
# first risky pkill, docker prune, recursive rm on a VF_RMPATH path or fuser -k, judged per command on
# its words. Peels VAR=x, the wrappers sudo, env, command (not -v/-V), nohup, exec, time, xargs, and
# the shell words { ! do then else elif if while until. Known limits: ssh "…", env -S, a quoted word
# holding < or > (read as a redirection), docker global options not listed below, pkill options not in BSD's set.
vf_proc_risk() {
  local line t i n opts pat all wv; local -a w
  while IFS= read -r line; do
    IFS=$'\037' read -r -a w <<< "$line"; n=${#w[@]}; i=0; wv=""
    while [ $i -lt $n ]; do t="${w[$i]}"
      case "$t" in
        -*) [ -n "$wv" ] || break; case "$t" in $wv) i=$((i+2));; *) i=$((i+1));; esac; continue;;
        [A-Za-z_]*=*) i=$((i+1)); continue;;
      esac
      case "${t##*/}" in
        sudo) wv='-[ugCDhprtU]';; env) wv='-[uPS]';; exec) wv='-a';; xargs) wv='-[IJLnPRsdEe]';; nohup|time|\{|!|do|then|else|elif|if|while|until) wv='-@';;
        command) wv='-@'; case "${w[$((i+1))]-}" in -[vV]) continue 2;; esac;;   # command -v only looks up
        *) break;;
      esac; i=$((i+1))
    done
    case "${w[$i]##*/}" in
    pkill) i=$((i+1)); opts=""; pat=""
      while [ $i -lt $n ]; do t="${w[$i]}"; i=$((i+1))
        case "$t" in
          --) pat="${w[$i]-}"; i=$((i+1)); break;;
          -[0-9]*|-[A-Z][A-Z0-9]*[A-Z0-9]) ;;            # a signal: -9, -HUP, -KILL
          --signal|--euid|--uid|--group|--session|--terminal|--pgroup|--parent|--pidfile|--ns|--nslist|--cgroup|--older)
            i=$((i+1));;                                  # long option, value is the next word
          -*[FGgPUtusJ]) opts="$opts$t"; i=$((i+1));;     # takes a value: -u app, -F pidfile
          -?*) opts="$opts$t";;
          *) pat="$t"; break;;
        esac
      done
      [ -n "$pat" ] || continue
      while [ $i -lt $n ]; do case "${w[$i]}" in          # macOS: every later word is one more pattern
        *[\<\>]) i=$((i+2));; *[\<\>]*) i=$((i+1));; *) echo pkill-trailing; return;; esac; done
      case "$opts" in *f*) case "$pat" in *\[*\]*) ;; *) echo pkill-self; return;; esac;; esac;;
    rm) all=0; for t in "${w[@]:i+1}"; do [[ $t =~ ^(-[a-zA-Z]*[rR][a-zA-Z]*|--recursive)$ ]] && all=1; done
      [ $all = 1 ] && printf ' %s ' "${w[*]:i+1}" | grep -Eqi -- "$VF_RMPATH" && { echo rm-data; return; };;
    fuser) for t in "${w[@]:i+1}"; do [[ $t =~ ^-[a-zA-Z]*k ]] && { echo fuser-kill; return; }; done;;
    docker) i=$((i+1))
      while [ $i -lt $n ]; do case "${w[$i]}" in
        --context|-c|--host|-H|--config|--log-level|-l|--tlscacert|--tlscert|--tlskey) i=$((i+2));; -*) i=$((i+1));; *) break;; esac; done
      case "${w[$i]-} ${w[$((i+1))]-}" in "image prune"|"system prune") ;; *) continue;; esac
      all=0; i=$((i+2))
      while [ $i -lt $n ]; do case "${w[$i]}" in
        --help|-h) all=0; break;; --all|--all=true|--all=1) all=1;; --*) ;; -*a*) all=1;; esac; i=$((i+1)); done
      [ $all = 1 ] && { echo prune-all; return; };;
    esac
  done < <(vf_cmdwords "$1"   # and a copy with each $(...) as one word, so an argument stays with its command
            [[ $1 == *'$('* ]] && vf_cmdwords "$(printf '%s' "$1" | sed -E 's/\$\([^()]*\)/X/g')")
}
