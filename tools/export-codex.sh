#!/usr/bin/env bash
# export-codex.sh OUT_DIR — write VoidForge skills + an AGENTS.md fragment for Codex-style harnesses.
# Mirrors the plugin layout under OUT_DIR/voidforge/ (rules, checks, bin, lenses, skills) so the
# helper scripts' relative paths keep working; drops Claude-only frontmatter keys.
# Claude-only, not exported: hooks (guard, Stop-hook campaign enforcement), context: fork.
# Known limit: OUT_DIR is checked, then written. Someone who can change OUT_DIR while the export
# runs (swap a folder for a symlink in between) can still redirect a write. Export only into a
# folder that you alone can write to.
set -eu
unset CDPATH   # a set CDPATH would send a relative cd elsewhere and print the path into $(...)
R="$(cd -P "$(dirname "$0")/.." && pwd -P)"; P="$R/plugins/voidforge"; C="$R/plugins/voidforge-campaign"
out="${1:?usage: export-codex.sh OUT_DIR}"; case "$out" in -*) out="./$out" ;; esac   # -x is a name, not an option
# The exported files tell another agent to run commands with this path inside double quotes, so
# $ ` " \ or a control character in it would be run as shell code or silently change the path.
bad_path() { case "$1" in *[\$\`\"\\]*) return 0 ;; esac; [ "$(printf '%s' "$1" | LC_ALL=C tr -d '\001-\037\177')" != "$1" ]; }
refuse() { echo "export-codex: $1; choose another folder" >&2; exit 2; }
case "$out" in /*) abs="$out" ;; *) abs="$PWD/$out" ;; esac   # check the path as given before creating anything
bad_path "$abs" && refuse "the OUT_DIR path may not contain \$ \` \" \\ or control characters (the exported commands would run them)"
# Resolve once, physically (cd -P), and from here on check and write only that path: a logical cd
# goes a/link/.. a different way than the file system does, so checks and writes could land apart.
# The trailing x keeps $(...) from dropping a newline at the end of the resolved name.
mkdir -p "$out"; out="$(cd -P "$out" && pwd -P && echo x)" || refuse "cannot enter OUT_DIR"; out="${out%?x}"
bad_path "$out" && refuse "the resolved OUT_DIR path $(printf '%s' "$out" | LC_ALL=C tr '\001-\037\177' '?') contains \$ \` \" \\ or control characters"
# A symlink already in OUT_DIR would make cp and > write outside it (VoidForge ships none).
for l in "$out/voidforge" "$out/AGENTS.voidforge.md"; do
  [ -L "$l" ] && refuse "$l is a symlink; the export would write outside OUT_DIR. Remove it"
done
[ -d "$out/voidforge" ] && [ -n "$(find "$out/voidforge" -type l -print -quit)" ] &&
  refuse "$out/voidforge contains symlinks; the export would write through them. Remove them"
# A file with a second hard link elsewhere would be overwritten in place, outside OUT_DIR too.
[ -n "$(find "$out/voidforge" "$out/AGENTS.voidforge.md" -type f -links +1 -print -quit 2>/dev/null)" ] &&
  refuse "a file in OUT_DIR from an earlier export has another hard link; the export would overwrite it there too. Remove the old export"
mkdir -p "$out/voidforge/skills"
sedrep() { printf '%s' "$1" | sed -e 's/[&|]/\\&/g'; }   # & and | are literal in the sed replacement
cp -R "$P/rules" "$P/checks" "$P/bin" "$P/lenses" "$out/voidforge/"
cp "$C/bin/vf-mission" "$out/voidforge/bin/"
for s in "$P"/skills/* "$C"/skills/*; do
  n="$(basename "$s")"; [ "$n" = setup ] && continue
  sd="$out/voidforge/skills/$n"; mkdir -p "$sd"; cp -R "$s"/. "$sd/"
  awk 'NR==1&&/^---$/{f=1;print;next} f&&/^---$/{f=0;print;next} f&&/^(disable-model-invocation|context|argument-hint):/{next} {print}' \
    "$s/SKILL.md" | sed -e "s|\${CLAUDE_SKILL_DIR}|$(sedrep "$sd")|g" -e "s|\${CLAUDE_PLUGIN_ROOT}|$(sedrep "$out/voidforge")|g" > "$sd/SKILL.md"
done
cat > "$out/AGENTS.voidforge.md" <<EOT
## VoidForge field manual
- Before editing deploy scripts, systemd units, proxy config, migrations, auth/webhook code, CI or prompts, read the matching file in \`"$out/voidforge/rules/"\` and apply any lesson whose Trigger matches.
- Before any deploy run \`"$out/voidforge/bin/vf-check" static .\`; after it, \`vf-check spa-probe <url> <health-path> '<regex>'\`. A FAIL stops the deploy.
- Never run rsync --delete without excludes, rm -rf on data paths, destructive SQL, git push --force or pkill -f without saying so first and waiting for confirmation.
- Name sub-agents after VoidForge's cast (Tolkien=frontend, Marvel=backend, DC=QA, Star Wars=security, Star Trek=architecture, Anime=devops); one in-character line max.
EOT
left="$(grep -rl 'CLAUDE_SKILL_DIR\|CLAUDE_PLUGIN_ROOT' "$out/voidforge/skills" --include=SKILL.md || true)"
[ -z "$left" ] || { echo "export-codex: unreplaced Claude variables in: $left" >&2; exit 1; }
echo "exported to $out: skills in $out/voidforge/skills/<name>/SKILL.md; append AGENTS.voidforge.md to your AGENTS.md"
