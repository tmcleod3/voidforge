#!/usr/bin/env bash
# export-codex.sh OUT_DIR — write VoidForge skills + an AGENTS.md fragment for Codex-style harnesses.
# Copies skills (dropping Claude-only frontmatter keys), the corpus, checks and vf-check.
# Claude-only, not exported: hooks (guard, Stop-hook campaign enforcement), context: fork.
set -eu
R="$(cd "$(dirname "$0")/.." && pwd)"; P="$R/plugins/voidforge"; C="$R/plugins/voidforge-campaign"
out="${1:?usage: export-codex.sh OUT_DIR}"; mkdir -p "$out/skills" "$out/voidforge"
cp -R "$P/rules" "$P/checks" "$P/bin" "$P/lenses" "$C/bin/vf-mission" "$out/voidforge/"
for s in "$P"/skills/* "$C"/skills/*; do
  n="$(basename "$s")"; [ "$n" = setup ] && continue
  mkdir -p "$out/skills/$n"; cp -R "$s"/. "$out/skills/$n/"
  awk 'NR==1&&/^---$/{f=1;print;next} f&&/^---$/{f=0;print;next} f&&/^(disable-model-invocation|context|argument-hint):/{next} {print}' \
    "$s/SKILL.md" | sed "s|\${CLAUDE_SKILL_DIR}/../../rules|$out/voidforge/rules|g; s|\${CLAUDE_SKILL_DIR}/../../bin|$out/voidforge/bin|g" > "$out/skills/$n/SKILL.md"
done
cat > "$out/AGENTS.voidforge.md" <<EOT
## VoidForge field manual
- Before editing deploy scripts, systemd units, proxy config, migrations, auth/webhook code, CI or prompts, read the matching file in \`$out/voidforge/rules/\` and apply any lesson whose Trigger matches.
- Before any deploy run \`$out/voidforge/bin/vf-check static .\`; after it, \`vf-check spa-probe <url> <health-path> '<regex>'\`. A FAIL stops the deploy.
- Never run rsync --delete without excludes, rm -rf on data paths, destructive SQL, git push --force or pkill -f without saying so first and waiting for confirmation.
- Name sub-agents after VoidForge's cast (Tolkien=frontend, Marvel=backend, DC=QA, Star Wars=security, Star Trek=architecture, Anime=devops); one in-character line max.
EOT
echo "exported to $out (append AGENTS.voidforge.md to your AGENTS.md; skills dir layout: <dir>/<name>/SKILL.md)"
