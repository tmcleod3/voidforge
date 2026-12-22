#!/usr/bin/env bash
# export-codex.sh OUT_DIR — write VoidForge skills + an AGENTS.md fragment for Codex-style harnesses.
# Mirrors the plugin layout under OUT_DIR/voidforge/ (rules, checks, bin, lenses, skills) so the
# helper scripts' relative paths keep working; drops Claude-only frontmatter keys.
# Claude-only, not exported: hooks (guard, Stop-hook campaign enforcement), context: fork.
set -eu
R="$(cd "$(dirname "$0")/.." && pwd)"; P="$R/plugins/voidforge"; C="$R/plugins/voidforge-campaign"
out="${1:?usage: export-codex.sh OUT_DIR}"; mkdir -p "$out/voidforge/skills"; out="$(cd "$out" && pwd)"
cp -R "$P/rules" "$P/checks" "$P/bin" "$P/lenses" "$out/voidforge/"
cp "$C/bin/vf-mission" "$out/voidforge/bin/"
for s in "$P"/skills/* "$C"/skills/*; do
  n="$(basename "$s")"; [ "$n" = setup ] && continue
  sd="$out/voidforge/skills/$n"; mkdir -p "$sd"; cp -R "$s"/. "$sd/"
  awk 'NR==1&&/^---$/{f=1;print;next} f&&/^---$/{f=0;print;next} f&&/^(disable-model-invocation|context|argument-hint):/{next} {print}' \
    "$s/SKILL.md" | sed -e "s|\${CLAUDE_SKILL_DIR}|$sd|g" -e "s|\${CLAUDE_PLUGIN_ROOT}|$out/voidforge|g" > "$sd/SKILL.md"
done
cat > "$out/AGENTS.voidforge.md" <<EOT
## VoidForge field manual
- Before editing deploy scripts, systemd units, proxy config, migrations, auth/webhook code, CI or prompts, read the matching file in \`$out/voidforge/rules/\` and apply any lesson whose Trigger matches.
- Before any deploy run \`$out/voidforge/bin/vf-check static .\`; after it, \`vf-check spa-probe <url> <health-path> '<regex>'\`. A FAIL stops the deploy.
- Never run rsync --delete without excludes, rm -rf on data paths, destructive SQL, git push --force or pkill -f without saying so first and waiting for confirmation.
- Name sub-agents after VoidForge's cast (Tolkien=frontend, Marvel=backend, DC=QA, Star Wars=security, Star Trek=architecture, Anime=devops); one in-character line max.
EOT
left="$(grep -rl 'CLAUDE_SKILL_DIR\|CLAUDE_PLUGIN_ROOT' "$out/voidforge/skills" --include=SKILL.md || true)"
[ -z "$left" ] || { echo "export-codex: unreplaced Claude variables in: $left" >&2; exit 1; }
echo "exported to $out: skills in $out/voidforge/skills/<name>/SKILL.md; append AGENTS.voidforge.md to your AGENTS.md"
