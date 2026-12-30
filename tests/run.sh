#!/usr/bin/env bash
# VoidForge v24 test suite. Plain bash, no framework. Exit non-zero on any failure.
set -u
R="$(cd "$(dirname "$0")/.." && pwd)"
P="$R/plugins/voidforge"; C="$R/plugins/voidforge-campaign"
T="$(mktemp -d "${TMPDIR:-/tmp}/vf-test.XXXXXX")"; trap 'rm -rf "$T"' EXIT
export VF_HOME="$T/vfhome" CLAUDE_RULES_DIR="$T/rules" HOME_REAL="$HOME"
pass=0; fail=0
ok()   { pass=$((pass+1)); printf '  ok   %s\n' "$1"; }
bad()  { fail=$((fail+1)); printf '  FAIL %s\n' "$1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/       /'; }
expect_rc() { # expect_rc <want> <name> <cmd…>
  local want="$1" name="$2"; shift 2; local out; out="$("$@" 2>&1)"; local rc=$?
  [ "$rc" = "$want" ] && ok "$name" || bad "$name (rc=$rc want $want)" "$out"; }
decision() { local o; o="$(jq -cn --arg c "$2" '{tool_input:{command:$c}}' | bash "$1")"
  if [ -z "$o" ]; then echo -; else printf '%s' "$o" | jq -r '.hookSpecificOutput.permissionDecision // "-"'; fi; }

echo "checks"
mkdir -p "$T/p1" && cd "$T/p1" && git init -q && git config user.email t@t && git config user.name t
printf '#!/bin/sh\nrsync -avz --delete \\\n  ./ host:/app\n' > deploy.sh
printf '#!/bin/sh\nrsync -avz --delete --exclude public/uploads ./ host:/app\n' > deploy-ok.sh
expect_rc 1 "rsync-excludes flags --delete without excludes (continuation line)" bash "$P/checks/rsync-excludes.sh" deploy.sh
expect_rc 0 "rsync-excludes passes with excludes" bash "$P/checks/rsync-excludes.sh" deploy-ok.sh
VF_RSYNC_REQUIRE="data/" expect_rc 1 "rsync-excludes enforces VF_RSYNC_REQUIRE" bash "$P/checks/rsync-excludes.sh" deploy-ok.sh
grep -q "VF-01" "$VF_HOME/fired.log" && ok "failures are logged to fired.log" || bad "fired.log entry missing"
printf 'export $(cat .env | xargs)\n' > load.sh
printf 'while IFS== read -r k v; do export "$k=$v"; done < .env\n' > load-ok.sh
expect_rc 1 "env-eval flags export \$(cat .env | xargs)" bash "$P/checks/env-eval.sh" load.sh
expect_rc 0 "env-eval passes literal parser" bash "$P/checks/env-eval.sh" load-ok.sh
git remote add origin https://bob:ghp_abcdefghijklmnop@github.com/x/y.git
expect_rc 1 "remote-creds flags token in remote" bash "$P/checks/remote-creds.sh" .
git remote set-url origin git@github.com:x/y.git
expect_rc 0 "remote-creds passes ssh remote" bash "$P/checks/remote-creds.sh" .
printf "const sha = fs.readFileSync('.git/refs/heads/main','utf8')\n" > sha.js
git add -A && git commit -qm init
expect_rc 1 "git-sha flags loose-ref read without packed-refs" bash "$P/checks/git-sha.sh" .
printf "const sha = execSync('git rev-parse HEAD')\n// fallback: fs.readFileSync('.git/refs/heads/main')\n" > sha.js
git add -A && git commit -qm fix
expect_rc 0 "git-sha passes with rev-parse" bash "$P/checks/git-sha.sh" .
expect_rc 2 "spa-probe usage error without args" bash "$P/checks/spa-probe.sh"
expect_rc 2 "bypassrls skips without a URL" env -u DATABASE_URL -u TEST_DATABASE_URL bash "$P/checks/bypassrls.sh"
expect_rc 0 "vf-check list" bash "$P/bin/vf-check" list
expect_rc 2 "vf-check unknown check" bash "$P/bin/vf-check" nope

if command -v python3 >/dev/null && [ "${VF_TEST_NET:-1}" = 1 ]; then
  mkdir -p "$T/www/api" && printf '{"ok":true}' > "$T/www/api/health.json" && printf '<html></html>' > "$T/www/index.html"
  (cd "$T/www" && exec python3 -m http.server 18765 --bind 127.0.0.1 >/dev/null 2>&1) & srv=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do curl -s -o /dev/null http://127.0.0.1:18765/ && break; sleep 0.5; done
  expect_rc 0 "spa-probe passes JSON endpoint with body match" bash "$P/checks/spa-probe.sh" http://127.0.0.1:18765 /api/health.json '"ok":true'
  expect_rc 1 "spa-probe fails when path serves text/html" bash "$P/checks/spa-probe.sh" http://127.0.0.1:18765 /index.html
  expect_rc 1 "spa-probe fails on 404" bash "$P/checks/spa-probe.sh" http://127.0.0.1:18765 /api/missing
  expect_rc 0 "redirect-loop passes direct URL" bash "$P/checks/redirect-loop.sh" http://127.0.0.1:18765/
  kill $srv 2>/dev/null; wait $srv 2>/dev/null
fi

echo "guard hook"
G="$P/hooks/guard.sh"
for c in 'rsync -az --delete ./ h:/app' 'rm -rf /var/lib/postgresql' 'sudo rm -rf public/uploads' 'psql -c "DROP TABLE users"' \
         'psql "$U" -c "delete from orders;"' 'git push --force origin main' 'git push -f' 'pkill -f server.js' \
         'docker compose down -v' 'fuser -k 3000/tcp' 'npx prisma migrate reset' 'rm -rf "$HOME"' \
         'git -C repo push --force' 'git push -fu origin main' 'kill -9 $(lsof -ti:3000)' 'kill $(lsof -i :3000 -t)' \
         'pkill -9 -f node' 'rsync -a --del ./ h:/app' 'rsync -aN --delete ./ h:/app' \
         "pkill -f '[n]ext-server' -n" 'pkill node -f' 'docker image prune -af --filter until=168h' 'docker system prune -a' \
         "/usr/bin/pkill -f '[n]ode' -n" "pkill -f -- '[n]ode' -n" "pkill -f '[n]ode' \"-n\"" "pkill -f '[n]ode' --newest" \
         'pkill -HUP worker -n' 'pkill -u app -f node' "pkill -f '[n]ode' && pkill -f worker" 'docker image prune -a; echo done' \
         'docker system prune -af&& echo done' 'docker --context prod image prune -a' \
         'pkill -f "[n]ext-server" Docker' '(pkill -f "next-server" -n)' 'fuser -n tcp 3000 -k' 'rm -f -r /etc/nginx' \
         "env pkill -f '[n]ode' -n" "command pkill -f '[n]ode' -n" 'nohup pkill -f node' 'fuser -k3000/tcp' \
         'ls | xargs rm -rf /var/lib/app' 'for d in a b; do rm -rf /var/lib/$d; done' 'if true; then rm -rf /etc/nginx; fi' \
         '! rm -rf /srv/app' 'rm -rf $(pwd)/uploads' 'docker exec app rm -rf /data' \
         'ssh prod "cd /app && rm -rf /var/lib/postgresql"' 'bash -c "fuser -k 3000/tcp"' 'timeout 30 rm -rf /etc/nginx' \
         'rm -rf $(echo /etc/nginx)' 'pkill --signal TERM nginx worker'; do
  [ "$(decision "$G" "$c")" = ask ] && ok "asks: $c" || bad "should ask: $c"
done
for c in 'rsync -az --delete --exclude uploads ./ h:/app' 'rsync -azn --delete ./ h:/app' 'rm -rf node_modules dist .next' \
         'psql -c "delete from orders where id=1"' 'git push --force-with-lease' 'git push origin main' "pkill -f '[s]erver.js'" \
         'ls -la' 'docker compose down' 'pkill -F /run/app.pid' 'grep -rn "DROP TABLE" migrations/' 'git push -u origin main' \
         "pkill -u app -f '[n]ext-server'" 'docker image prune -f' 'docker system prune -f' \
         "pkill -f '[n]ode -x'" $'pkill -f \'[n]ode\'\nls -la' 'docker image prune --all=false' 'docker image prune -a --help' \
         'echo docker image prune -a' $'docker image prune -f\nls -a' \
         'rm -rf /tmp/build && ls /etc/hosts' "pkill -f '[n]ode' >/dev/null 2>&1" "(pkill -f '[n]ode')" 'fuser -n tcp 3000' \
         'rm -f /etc/nginx/sites-enabled/old' "env FOO=1 nohup pkill -f '[s]erver.js'" 'command -v pkill' \
         'grep -rn "rm -rf /etc/nginx" docs/' 'echo "rm -rf /etc/nginx"' 'echo "foo" && git commit -m "rm -rf /etc/nginx"' \
         $'fuser -n tcp 3000\nls -k' 'command -v docker image prune -a' 'git commit -m "document fuser and the -k flag"' \
         'echo "read the fuser manual for -k"' 'grep -rn "fuser" docs/ -k' 'grep -n rm /var/lib -r' \
         'git commit -m "call rm only with --recursive after checking /var/lib"' 'echo "do rm -rf /etc"' 'pkill --signal TERM nginx'; do
  [ "$(decision "$G" "$c")" = - ] && ok "allows: $c" || bad "should allow: $c"
done
mkdir -p "$T/ro" && chmod 555 "$T/ro"; out="$(jq -cn '{tool_input:{command:"rm -rf /"}}' | VF_HOME="$T/ro" bash "$G" 2>&1)"; chmod 755 "$T/ro"
printf '%s' "$out" | jq -e '.hookSpecificOutput.permissionDecision == "ask"' >/dev/null 2>&1 && ok "asks even when the log is unwritable" || bad "guard log failure lost the prompt" "$out"
out="$(printf '{not json' | bash "$G")"; [ $? -eq 0 ] && [ -z "$out" ] && ok "fails open on bad input" || bad "guard not fail-open"
[ "$(wc -l < "$G")" -lt 80 ] && ok "guard under 80 lines" || bad "guard is $(wc -l < "$G") lines"

echo "lessons finder"
cd "$T/p1"
out="$(bash "$P/skills/lessons/find.sh" redirect cloudflare)"
printf '%s' "$out" | grep -q "VF-16" && ok "find.sh finds VF-16 by symptom" || bad "find.sh missed VF-16" "$out"
printf '%s' "$(bash "$P/skills/lessons/find.sh" zzqqxx)" | grep -q "No lesson" && ok "find.sh reports no match" || bad "find.sh no-match"
expect_rc 0 "find.sh: a made-up word is a clean miss" bash "$P/skills/lessons/find.sh" zzqqxx
mkdir -p "$T/fl/skills/lessons" "$T/fl-home" && cp "$P/skills/lessons/find.sh" "$T/fl/skills/lessons/"
lost() { (cd "$T/fl-home" && CLAUDE_RULES_DIR="${rules:-$T/fl-none}" bash "$T/fl/skills/lessons/find.sh" "$@" 2>&1); }
says() { # says <want rc> <text> <name> <term…>
  local want="$1" text="$2" name="$3"; shift 3; local out; out="$(lost "$@")"; local rc=$?
  [ "$rc" = "$want" ] && printf '%s' "$out" | grep -qF -- "$text" && ok "$name" || bad "$name (rc=$rc want $want)" "$out"; }
says 2 "shipped lessons: none in" "find.sh: lessons moved away is not a clean miss" redirect
mkdir -p "$T/fl/rules"
says 2 "shipped lessons: none in" "find.sh: an empty lessons folder is not a clean miss" redirect
cp "$P"/rules/*.md "$T/fl/rules/"
[ "$(lost redirect cloudflare | grep -c '^### VF-16 ')" = 1 ] && ok "find.sh finds it again once the lessons are back" || bad "find.sh after the lessons are back"
if [ "$(id -u)" != 0 ]; then
  chmod 000 "$T/fl/rules/deploy.md"
  says 2 "rules/deploy.md" "find.sh names a lessons file it cannot read" zzqqxx
  says 0 "rules/deploy.md" "find.sh shows a match and still names the unread file" bypassrls
  chmod 600 "$T/fl/rules/deploy.md"
  mkdir -p "$T/fl-closed" && printf '### P-1 · zzqqxx\n' > "$T/fl-closed/voidforge-personal-a.md" && chmod 000 "$T/fl-closed"
  rules="$T/fl-closed" says 2 "personal lessons: cannot open" "find.sh names a personal folder it cannot open" zzqqxx
  chmod 700 "$T/fl-closed"
  mkdir -p "$T/fl-home/.claude/rules" && chmod 000 "$T/fl-home/.claude/rules"
  says 2 "project lessons: cannot open" "find.sh names a project folder it cannot open" zzqqxx
  chmod 700 "$T/fl-home/.claude/rules"; chmod 000 "$T/fl-home/.claude"
  says 2 "project lessons: cannot open" "find.sh names a project folder below a locked one" zzqqxx
  chmod 700 "$T/fl-home/.claude"
  mkdir -p "$T/fl-shut"
  out="$(cd "$T/fl-shut" && chmod 000 . && CLAUDE_RULES_DIR="$T/fl-none" perl -e 'alarm 10; exec @ARGV' bash "$T/fl/skills/lessons/find.sh" zzqqxx 2>&1)"; rc=$?; chmod 700 "$T/fl-shut"
  [ "$rc" = 2 ] && printf '%s' "$out" | grep -q 'project lessons: cannot open' && ok "find.sh ends in a start folder it cannot open" || bad "find.sh in a locked start folder (rc=$rc)" "$out"
fi
says 0 "### VF-16 " "find.sh takes a line break between terms as a space" "redirect
cloudflare"
mkdir -p "$T/fl-home/.claude/rules"; r="$T/fl-home/.claude/rules"
ln -s "$T/fl-nowhere.md" "$r/a.md"
says 2 "cannot read .claude/rules/a.md" "find.sh names a lessons link that leads nowhere" zzqqxx
rm "$r/a.md"; ln -s "$T/fl-nowhere" "$T/fl-link"
rules="$T/fl-link" says 2 "personal lessons: cannot open" "find.sh names a personal folder link that leads nowhere" zzqqxx
rules="$T/fl-none/deeper" says 0 "No lesson matches" "find.sh: no personal folder at all is no fault" zzqqxx
printf '### P-2 · first caf\351\n- text\n\n### P-3 · later zzqqyy\n' > "$r/latin.md"
for l in C en_US.UTF-8; do LC_ALL=$l says 0 "P-3" "find.sh reads past a byte that is no UTF-8 ($l)" zzqqyy; done
rm "$r/latin.md"
mkdir -p "$T/fl sp/a b" "$T/fl sp/rules" && cp -R "$T/fl/." "$T/fl sp/a b/" && printf '### P-4 · zzqqss\n' > "$T/fl sp/rules/voidforge-personal-a.md"
out="$(cd "$T/fl-home" && CLAUDE_RULES_DIR="$T/fl sp/rules" bash "$T/fl sp/a b/skills/lessons/find.sh" redirect cloudflare 2>&1)"
printf '%s' "$out" | grep -q '^### VF-16 ' && ! printf '%s' "$out" | grep -q 'NOT SEARCHED' && ok "find.sh works below a folder with a space" || bad "find.sh below a folder with a space" "$out"
rules="$T/fl sp/rules" says 0 "P-4" "find.sh reads a personal folder with a space in its path" zzqqss

echo "debrief"
D="$P/skills/debrief/debrief.sh"
cat > "$T/l.md" <<'EOF'
### NEW · widgets explode on Tuesdays
- **Trigger:** `widgetctl run` on Tuesday
- **Symptom:** explosion
- **Fix:** run on Wednesday
- **Source:** test, 2026-11
EOF
out="$(bash "$D" add deploy "$T/l.md")"
printf '%s' "$out" | grep -q "VP-01" && grep -q "### VP-01 · widgets" "$T/rules/voidforge-personal-deploy.md" && ok "debrief add assigns VP-01 in personal tier" || bad "debrief add" "$out"
head -3 "$T/rules/voidforge-personal-deploy.md" | grep -q 'paths:' && ok "personal lesson file inherits path frontmatter" || bad "no frontmatter"
bash "$D" add deploy "$T/l.md" >/dev/null; grep -q "### VP-02" "$T/rules/voidforge-personal-deploy.md" && ok "second lesson gets VP-02" || bad "VP-02 missing"
(cd "$T/p1" && bash "$D" add --project data "$T/l.md" >/dev/null) && grep -q "### VL-01" "$T/p1/.claude/rules/voidforge-lessons.md" && ok "project lesson VL-01" || bad "project lesson"
printf '### NEW · x\n- **Trigger:** y\n' > "$T/bad.md"; expect_rc 2 "debrief add rejects lesson missing fields" bash "$D" add deploy "$T/bad.md"
bash "$D" save VF-01 "stopped rsync" >/dev/null && bash "$D" stats | grep -q "total saves: 1" && ok "save + stats" || bad "save/stats"
printf '%s' "$(bash "$D" fired 1)" | grep -q "VF-01" && ok "fired lists today's entries for this project" || bad "fired"

echo "review scope"
cd "$T/p1" && b0="$(git symbolic-ref --short HEAD)" && git checkout -qb feat && mkdir -p src/auth && printf 'x\n' > src/auth/login.ts && printf 'echo y\n' >> deploy.sh; git add -A; git commit -qm feat
out="$(bash "$P/skills/review/scope.sh" "$b0" 2>&1)"
bash "$P/skills/review/scope.sh" no-such-branch >/dev/null 2>&1; [ $? -eq 2 ] && ok "scope rejects unknown base" || bad "scope unknown base"
printf '%s' "$out" | grep -q "authz-session" && ok "scope selects authz lens for auth path" || bad "scope lens" "$out"
printf '%s' "$out" | grep -q "matched_rules:.*auth" && ok "scope matches auth rules by glob" || bad "scope rules" "$out"
printf '%s' "$out" | grep -q "matched_rules:.*deploy" && ok "scope matches deploy rules by glob" || bad "scope deploy rules" "$out"

echo "install"
H="$T/home"; mkdir -p "$H"
HOME="$H" VF_HOME="$H/.voidforge" CLAUDE_RULES_DIR="$H/.claude/rules" bash "$P/bin/vf-install" --quiet
[ -L "$H/.claude/rules/voidforge-deploy.md" ] && grep -q "VF-01" "$H/.claude/rules/voidforge-deploy.md" && ok "rules linked per file into ~/.claude/rules" || bad "rules link"
[ -x "$H/.voidforge/bin/vf-check" ] && HOME="$H" "$H/.voidforge/bin/vf-check" list >/dev/null && ok "vf-check via stable symlink" || bad "vf-check link"
printf 'mine\n' > "$H/.claude/rules/voidforge-personal-deploy.md"
HOME="$H" VF_HOME="$H/.voidforge" CLAUDE_RULES_DIR="$H/.claude/rules" bash "$P/bin/vf-install" --quiet && ok "install idempotent" || bad "reinstall"
HOME="$H" VF_HOME="$H/.voidforge" CLAUDE_RULES_DIR="$H/.claude/rules" bash "$P/bin/vf-install" --uninstall --quiet
[ ! -e "$H/.claude/rules/voidforge-deploy.md" ] && [ -f "$H/.claude/rules/voidforge-personal-deploy.md" ] && ok "uninstall removes links, keeps personal lessons" || bad "uninstall"
echo "loaded hook"
out="$(jq -cn '{file_path:"/h/.claude/rules/voidforge-auth.md",load_reason:"path_glob_match",trigger_file_path:"src/auth/x.ts"}' | bash "$P/hooks/loaded.sh")"
grep -q "rule	voidforge-auth	path_glob_match" "$VF_HOME/fired.log" && ok "InstructionsLoaded logs rule loads" || bad "loaded hook"
jq -cn '{file_path:"/h/CLAUDE.md",load_reason:"session_start"}' | bash "$P/hooks/loaded.sh"; ok "ignores non-voidforge files"
out="$(bash "$P/hooks/cast.sh")"; printf '%s' "$out" | jq -e '.hookSpecificOutput.additionalContext | test("Kenobi")' >/dev/null && ok "cast note on by default" || bad "cast note"
bash "$P/skills/cast/cast.sh" off >/dev/null; [ -z "$(bash "$P/hooks/cast.sh")" ] && ok "cast off silences note" || bad "cast off"; bash "$P/skills/cast/cast.sh" on >/dev/null

echo "campaign"
VM="$C/bin/vf-mission"
mkdir -p "$T/c" && cd "$T/c" && git init -q && git config user.email t@t && git config user.name t
mkdir -p .voidforge/campaign && printf '.voidforge/\n' > .gitignore
cat > .voidforge/campaign/PRD.md <<'EOF'
# Test
- [R1] hello file exists
- [R2] world file exists
- [R3] never built
EOF
cat > .voidforge/campaign/missions.md <<'EOF'
## M1 · hello
covers: R1

```done_when
test -f hello
```

## M2 · world
covers: R2, R3

```done_when
test -f world
grep -q planet world
```
EOF
git add -A && git commit -qm plan
expect_rc 2 "start refuses unapproved mission" bash "$VM" start M1
expect_rc 2 "approve refuses without a terminal" bash "$VM" approve
{ echo "M1 $(bash "$VM" hash M1)"; echo "M2 $(bash "$VM" hash M2)"; } > .voidforge/campaign/approved   # test-only stand-in for a human
expect_rc 0 "start approved mission" bash "$VM" start M1
expect_rc 1 "run fails before work" bash "$VM" run M1
touch hello; expect_rc 1 "run refuses dirty tree (one mission, one commit)" bash "$VM" run M1
git add -A && git commit -qm m1
out="$(bash "$VM" run M1)"; printf '%s' "$out" | grep -Eq '^M1 PASS 1/1 @ [0-9a-f]+' && ok "run prints M1 PASS 1/1 @ sha" || bad "M1 pass" "$out"
[ ! -f .voidforge/campaign/active ] && ok "PASS clears active mission" || bad "active not cleared"
printf 'planet\n' > world
expect_rc 1 "M2 refuses same commit as M1... (dirty first)" bash "$VM" run M2
git stash -q -u; expect_rc 1 "M2 refuses HEAD that already passed M1" bash "$VM" run M2; git stash pop -q
git add -A && git commit -qm m2
sed -i.bak 's/grep -q planet world/true/' .voidforge/campaign/missions.md && rm .voidforge/campaign/missions.md.bak
expect_rc 1 "run refuses weakened done_when" bash "$VM" run M2
sed -i.bak 's/^true$/grep -q planet world/' .voidforge/campaign/missions.md && rm .voidforge/campaign/missions.md.bak
expect_rc 0 "M2 passes after restoring exam" bash "$VM" run M2
[ "$(bash "$VM" next)" = VERIFY ] && ok "next asks to verify when M1 passed at an earlier commit" || bad "next before verify"
out="$(bash "$VM" claims)"; printf '%s' "$out" | grep -q '^Passed at an earlier commit.*: M1\. Run' && ok "claims names the mission that passed earlier" || bad "claims earlier" "$out"
expect_rc 0 "verify passes while both hold" bash "$VM" verify
[ "$(bash "$VM" next)" = ALL-DONE ] && ok "next reports ALL-DONE" || bad "next"
[ "$(bash "$VM" claims | grep -c '^Passed at')" = 0 ] && ok "claims has no such line after verify" || bad "claims after verify"
out="$(bash "$VM" claims)"; printf '%s' "$out" | grep -Eq '^R1 .*PASS' && printf '%s' "$out" | grep -Eq '^R3 .*PASS' && ok "claims maps R1..R3" || bad "claims" "$out"
git rm -q hello && git commit -qm "hello is gone"
[ "$(bash "$VM" next)" = VERIFY ] && ok "a new commit asks to verify again" || bad "next after new commit"
touch loose; expect_rc 2 "verify refuses a dirty tree" bash "$VM" verify; rm loose
out="$(bash "$VM" verify)"; rc=$?; [ $rc = 1 ] && printf '%s' "$out" | grep -q '^M1 NO LONGER HOLDS 0/1' && printf '%s' "$out" | grep -q '^M2 still holds 2/2' && ok "verify names the mission a later commit undid" || bad "verify undone" "$out"
[ "$(bash "$VM" next)" = M1 ] && ok "it is open again" || bad "next after failed verify"
out="$(bash "$VM" claims)"; printf '%s' "$out" | grep -Eq '^R1 .*OPEN' && ok "claims shows it OPEN" || bad "claims after failed verify" "$out"
git revert -n HEAD && git commit -qm "hello is back"
expect_rc 0 "verify closes it again when it holds" bash "$VM" verify
[ "$(bash "$VM" next)" = ALL-DONE ] && ok "ALL-DONE after the repair" || bad "next after repair"
sed -i.bak 's/^test -f hello$/test -s hello/' .voidforge/campaign/missions.md && rm .voidforge/campaign/missions.md.bak
{ echo "M1 $(bash "$VM" hash M1)"; echo "M2 $(bash "$VM" hash M2)"; } > .voidforge/campaign/approved   # test-only stand-in for a human
[ "$(bash "$VM" next)" = M1 ] && ok "a changed exam, approved again, has to be passed again" || bad "next after new exam"
echo hi > hello && git add -A && git commit -qm "hello has text"
expect_rc 0 "M1 passes the new exam" bash "$VM" run M1
sed -E 's/,"exam":"[^"]*"//' .voidforge/campaign/ledger.jsonl > "$T/old-ledger" && cp "$T/old-ledger" .voidforge/campaign/ledger.jsonl
[ "$(bash "$VM" next)" = VERIFY ] && ok "a ledger from before keeps its PASS lines" || bad "old ledger"
git commit -q --allow-empty -m "M2 may run here"
expect_rc 0 "an old ledger can be verified" bash "$VM" verify
sed -E 's/,"exam":"[^"]*"//' .voidforge/campaign/ledger.jsonl > "$T/old-ledger" && cp "$T/old-ledger" .voidforge/campaign/ledger.jsonl
sed -i.bak 's/^test -f world$/test -f never-there/' .voidforge/campaign/missions.md && rm .voidforge/campaign/missions.md.bak
[ "$(bash "$VM" next)" = VERIFY ] && ok "an old line at this commit does not count for a changed exam" || bad "F4: next with an old line"
expect_rc 2 "verify refuses the exam nobody approved" bash "$VM" verify
{ echo "M1 $(bash "$VM" hash M1)"; echo "M2 $(bash "$VM" hash M2)"; } > .voidforge/campaign/approved
out="$(bash "$VM" verify)"; rc=$?; [ $rc = 1 ] && printf '%s' "$out" | grep -q '^M2 NO LONGER HOLDS 1/2' && ok "and runs it once approved" || bad "F4: verify with an old line" "$out"
sed -i.bak 's/^test -f never-there$/test -f world/' .voidforge/campaign/missions.md && rm .voidforge/campaign/missions.md.bak
{ echo "M1 $(bash "$VM" hash M1)"; echo "M2 $(bash "$VM" hash M2)"; } > .voidforge/campaign/approved
out="$(bash "$VM" verify)"; printf '%s' "$out" | grep -Eq '^VERIFIED 2 missions @ [0-9a-f]+ \(1 run now, 1 seen at this commit before\)$' && ok "verify says what it ran and what it had seen" || bad "verify counts" "$out"
cp .voidforge/campaign/missions.md "$T/missions.keep"
git rm -q hello && git commit -qm "hello is gone again"
sed -i.bak 's/^test -s hello$/true/' .voidforge/campaign/missions.md && rm .voidforge/campaign/missions.md.bak
bash "$VM" verify >/dev/null; cp "$T/missions.keep" .voidforge/campaign/missions.md
[ "$(bash "$VM" next)" = VERIFY ] && ok "a mission that verify left out is not ALL-DONE when its exam is back" || bad "F1: next after exam came back"
git rm -q world && git commit -qm "both are gone"; bash "$VM" verify >/dev/null
echo hi > hello; echo planet > world; git add -A && git commit -qm "one repair for both"
expect_rc 0 "after one repair M1 passes" bash "$VM" run M1
expect_rc 0 "and M2 passes at the same commit, it had its own before" bash "$VM" run M2
[ "$(bash "$VM" next)" = ALL-DONE ] && ok "one repair closes both" || bad "F2a: next after one repair"
touch loose; bash "$VM" run M1 >/dev/null; rm loose
expect_rc 0 "a refused look at a finished mission can be repeated" bash "$VM" run M1
printf '## M4 · leaves a file\ncovers: R3\n\n```done_when\ntouch left-over\n```\n\n## M5 · sees it\ncovers: R3\n\n```done_when\ntest ! -f left-over\n```\n' >> .voidforge/campaign/missions.md
for i in M1 M2 M4 M5; do echo "$i $(bash "$VM" hash $i)"; done > .voidforge/campaign/approved   # test-only stand-in for a human
git commit -q --allow-empty -m m4; bash "$VM" run M4 >/dev/null; rm left-over
expect_rc 1 "a new mission still needs its own commit" bash "$VM" run M5
git commit -q --allow-empty -m m5; expect_rc 0 "M5 passes at its own commit" bash "$VM" run M5
git commit -q --allow-empty -m later
out="$(bash "$VM" verify 2>&1)"; rc=$?; [ $rc = 2 ] && printf '%s' "$out" | grep -q 'the checks of M4 changed the tree, so M5 was not run: ?? left-over. Do not commit' && ok "verify stops when one mission's leftovers would reach the next" || bad "F3: leftovers" "$out"
rm left-over; out="$(bash "$VM" verify)"; printf '%s' "$out" | grep -q '^M5 still holds 1/1' && ! printf '%s' "$out" | grep -q '^M4' && ok "verify goes on where it stopped" || bad "verify goes on" "$out"
cp "$T/missions.keep" .voidforge/campaign/missions.md; { echo "M1 $(bash "$VM" hash M1)"; echo "M2 $(bash "$VM" hash M2)"; } > .voidforge/campaign/approved
printf '## M3 · empty\ncovers: R3\n\n```done_when\n```\n' >> .voidforge/campaign/missions.md
expect_rc 1 "a mission with zero checks cannot pass" bash "$VM" run M3

echo "stop hook"
S="$C/hooks/stop.sh"
out="$(jq -cn --arg d "$T/c" '{cwd:$d}' | bash "$S")"; [ -z "$out" ] && ok "no active mission: allows stop" || bad "stop w/o active" "$out"
echo "M2" > .voidforge/campaign/active; out="$(jq -cn --arg d "$T/c" '{cwd:$d}' | bash "$S")"
[ -z "$out" ] && [ ! -f .voidforge/campaign/active ] && ok "active mission passing: allows stop" || bad "stop passing" "$out"
echo "M3" > .voidforge/campaign/active
for i in 1 2 3; do out="$(jq -cn --arg d "$T/c" '{cwd:$d,stop_hook_active:true}' | bash "$S")"; done
printf '%s' "$out" | jq -e '.decision == "block"' >/dev/null && ok "failing mission blocks stop" || bad "stop should block" "$out"
out="$(jq -cn --arg d "$T/c" '{cwd:$d,stop_hook_active:true}' | bash "$S")"
printf '%s' "$out" | jq -e '.systemMessage and (.decision == null)' >/dev/null && ok "gives up after 3 blocks at the same commit" || bad "stop loop cap" "$out"
out="$(jq -cn --arg d "$T/c" '{cwd:$d,stop_hook_active:true}' | bash "$S")"
[ -z "$out" ] && ok "after giving up, stays quiet until a new commit" || bad "stop re-armed after give-up" "$out"
rm -f .voidforge/campaign/stop-blocks; mkdir -p sub
out="$(jq -cn --arg d "$T/c/sub" '{cwd:$d}' | bash "$S")"
printf '%s' "$out" | jq -e '.decision == "block"' >/dev/null && ok "blocks when cwd is a subfolder" || bad "stop from subfolder" "$out"
rm -f .voidforge/campaign/stop-blocks
bash "$VM" block M3 "no sandbox for it" >/dev/null; out="$(jq -cn --arg d "$T/c" '{cwd:$d}' | bash "$S")"
printf '%s' "$out" | jq -e '.systemMessage | test("BLOCKED")' >/dev/null && ok "pending block lets session stop with a note" || bad "blocked stop" "$out"
expect_rc 2 "ack refuses without a terminal" bash "$VM" ack M3
PR="$C/hooks/protect.sh"
[ "$(decision "$PR" 'echo x > .voidforge/campaign/approved')" = ask ] && ok "protect: asks on direct write to approved" || bad "protect write"
[ "$(decision "$PR" 'cat .voidforge/campaign/ledger.jsonl')" = - ] && ok "protect: reads pass" || bad "protect read"
[ "$(decision "$PR" '(sleep 2; printf "y\n") | script -q /dev/null bash vf-mission approve')" = ask ] && ok "protect: asks on pty-wrapped approve" || bad "protect pty approve"
[ "$(decision "$PR" 'vf-mission ack M1')" = ask ] && ok "protect: asks on ack" || bad "protect ack"
[ "$(decision "$PR" 'bash /x/bin/vf-mission pause')" = ask ] && ok "protect: asks on pause" || bad "protect pause"
[ "$(decision "$PR" 'cd .voidforge/campaign && echo "M1 abc" > approved')" = ask ] && ok "protect: asks on cd-then-write" || bad "protect cd write"
[ "$(decision "$PR" 'bash /x/bin/vf-mission run M1')" = - ] && ok "protect: run passes" || bad "protect run"
for c in 'rm .voidforge/campaign/active' 'git checkout HEAD~1 -- .voidforge/campaign/approved' 'git stash push .voidforge/campaign/approved' \
         'ln -sf /tmp/x .voidforge/campaign/approved' 'printf x | sponge .voidforge/campaign/approved' \
         'vf-mission run M1 `cp /tmp/x .voidforge/campaign/approved`' 'vf-mission run M1 $(cp /tmp/x .voidforge/campaign/approved)'; do
  [ "$(decision "$PR" "$c")" = ask ] && ok "protect asks: $c" || bad "protect should ask: $c"
done
[ "$(decision "$PR" 'cat .voidforge/campaign/ledger.jsonl 2>/dev/null')" = - ] && ok "protect: read with 2>/dev/null passes" || bad "protect 2>/dev/null"

echo "review fixes"
mkdir -p "$T/rf" && cd "$T/rf" && git init -q && git config user.email t@t && git config user.name t
printf '# m\n## M1: colon title\ncovers: R1\n```done_when\ntrue\n```\n' > m.md; mkdir -p .voidforge/campaign; cp m.md .voidforge/campaign/missions.md
bash "$VM" list | grep -q 'checks:1' && ok "mission heading with colon keeps its checks" || bad "colon heading" "$(bash "$VM" list)"
printf '#!/bin/sh\nrsync -az --delete ./ host:/srv\n' > deploy.sh
expect_rc 1 "static scans untracked deploy script" bash "$P/bin/vf-check" static .
rm deploy.sh; mkdir -p .github/workflows; printf "if: github.ref == 'refs/heads/main'\nrun: cat package.json\n" > .github/workflows/ci.yml; git add -A; git commit -qm ci
expect_rc 0 "git-sha ignores CI yaml" bash "$P/checks/git-sha.sh" --dir .
mkdir -p "$T/ng" && printf "const s = fs.readFileSync('.git/refs/heads/main')\n" > "$T/ng/x.js"
expect_rc 1 "git-sha fails with trailing slash dir" bash "$P/checks/git-sha.sh" --dir "$T/ng/"
printf 'eval $(cat .env | sed "s/^/export /")\n' > "$T/e.sh"
expect_rc 1 "env-eval catches eval cat .env" bash "$P/checks/env-eval.sh" "$T/e.sh"
expect_rc 2 "vf-check rejects lib" bash "$P/bin/vf-check" lib
mkdir -p "$T/sg" && cd "$T/sg" && git init -q && git config user.email t@t && git config user.name t && b1="$(git symbolic-ref --short HEAD)"
echo a > a && git add a && git commit -qm a && git checkout -qb f && mkdir x && echo y > x/deploy.sh && echo z > deploy.sh && git add -A && git commit -qm f
bash "$P/skills/review/scope.sh" "$b1" | grep -q "matched_rules:.*deploy" && ok "scope globs not expanded against cwd" || bad "scope set -f"
H2="$T/home2"; mkdir -p "$H2/.claude/rules"; echo mine > "$H2/.claude/rules/voidforge-auth.md"; ln -s /elsewhere/mine.md "$H2/.claude/rules/voidforge-personal-x.md"
HOME="$H2" VF_HOME="$H2/.voidforge" CLAUDE_RULES_DIR="$H2/.claude/rules" bash "$P/bin/vf-install" --quiet 2>/dev/null; rc=$?
[ $rc -ne 0 ] && [ -L "$H2/.claude/rules/voidforge-deploy.md" ] && [ -x "$H2/.voidforge/bin/vf-check" ] && ok "install continues past a blocked file, exits non-zero" || bad "install continue (rc=$rc)"
HOME="$H2" VF_HOME="$H2/.voidforge" CLAUDE_RULES_DIR="$H2/.claude/rules" bash "$P/bin/vf-install" --uninstall --quiet
[ -L "$H2/.claude/rules/voidforge-personal-x.md" ] && [ -f "$H2/.claude/rules/voidforge-auth.md" ] && ok "uninstall keeps personal symlinks and user files" || bad "uninstall personal"
printf '### NEW - no dot\n- **Trigger:** x\n' > "$T/badl.md"
expect_rc 2 "debrief add rejects heading without ·" bash "$P/skills/debrief/debrief.sh" add data "$T/badl.md"
cd "$T"; rm -rf "$T/cx"; bash "$R/tools/export-codex.sh" "$T/cx" >/dev/null 2>&1 && [ -x "$T/cx/voidforge/bin/vf-mission" ] && (cd /; bash "$T/cx/voidforge/skills/lessons/find.sh" rsync | grep -q VF-01) && ok "codex export: helpers find the corpus" || bad "codex export"
mkdir -p "$T/cxh" && cd "$T/cxh" && CX="$(pwd -P)"   # physical, as the export writes it (TMPDIR can end in /; /var is /private/var on macOS)
for nm in '$(touch PWNED)' '`touch PWNED`' 'q"uote' 'back\sl' "$(printf 'n\nl')"; do
  bash "$R/tools/export-codex.sh" "$nm" >/dev/null 2>&1; r=$?
  [ $r = 2 ] && [ ! -e "$nm" ] && [ ! -e PWNED ] && ok "codex export refuses OUT_DIR $(printf %s "$nm" | tr '\n' '?') (would run or change in exported commands)" || bad "codex export accepted $(printf %s "$nm" | tr '\n' '?') (rc=$r)"
done
for nm in 'a&b' 'p|q' '-dash' "it's"; do
  bash "$R/tools/export-codex.sh" "$nm" >/dev/null 2>&1 && grep -qF "bash \"$CX/$nm/voidforge/skills/debrief/debrief.sh\" fired" "$CX/$nm/voidforge/skills/debrief/SKILL.md" &&
    ok "codex export writes correct paths for OUT_DIR $nm" || bad "codex export path for $nm"
done
bash "$R/tools/export-codex.sh" 'sp ace' >/dev/null 2>&1 && grep -qF "\`\"$CX/sp ace/voidforge/bin/vf-check\" static .\`" "$CX/sp ace/AGENTS.voidforge.md" && ok "codex AGENTS fragment quotes the path" || bad "codex AGENTS path unquoted"
mkdir -p el o1 o2 o3/voidforge && ln -s ../el o1/voidforge && ln -s ../el/a.md o2/AGENTS.voidforge.md && ln -s ../../el o3/voidforge/rules && echo keep > el/a.md
r=""; for o in o1 o2 o3; do bash "$R/tools/export-codex.sh" $o >/dev/null 2>&1; r="$r$?"; done
[ "$r" = 222 ] && [ "$(ls el)" = a.md ] && [ "$(cat el/a.md)" = keep ] && ok "codex export refuses to write through symlinks in OUT_DIR" || bad "codex export symlinks ($r)" "$(ls el)"
mkdir -p dd/a/target/voidforge/skills dd/b/sub dd/outside && echo keep > dd/outside/s.md && ln -s ../b/sub dd/a/link && ln -s ../../outside/s.md dd/a/target/AGENTS.voidforge.md
bash "$R/tools/export-codex.sh" dd/a/link/../target >/dev/null 2>&1
[ "$(cat dd/outside/s.md)" = keep ] && [ -f dd/b/target/AGENTS.voidforge.md ] && ok "codex export checks and writes the same folder for OUT_DIR link/.." || bad "codex export link/.. wrote elsewhere" "$(head -c 40 dd/outside/s.md)"
mkdir -p cdp/rel && CDPATH="$CX/cdp" bash "$R/tools/export-codex.sh" rel >/dev/null 2>&1 && [ -f rel/AGENTS.voidforge.md ] && [ ! -e cdp/rel/AGENTS.voidforge.md ] &&
  ok "codex export ignores CDPATH for a relative OUT_DIR" || bad "codex export follows CDPATH"
mkdir -p hl/voidforge/rules && echo keep > el/h1 && echo keep > el/h2 && ln el/h1 hl/AGENTS.voidforge.md && ln el/h2 hl/voidforge/rules/data.md
bash "$R/tools/export-codex.sh" hl >/dev/null 2>&1; r=$?
[ $r = 2 ] && [ "$(cat el/h1)$(cat el/h2)" = keepkeep ] && ok "codex export refuses to overwrite hard-linked files" || bad "codex export hard links (rc=$r)"
mkdir -p "tg"$'\n' tg && ln -s "tg"$'\n' via
bash "$R/tools/export-codex.sh" via >/dev/null 2>&1; r=$?
[ $r = 2 ] && [ ! -e tg/AGENTS.voidforge.md ] && ok "codex export refuses a folder that resolves to a name ending in a newline" || bad "codex export trailing newline (rc=$r)"
cd "$T"
mkdir -p "$T/uh/home/.claude" "$T/uh/p/.claude/agents" "$T/uh/p/docs/mine"; cp "$R/archive/v23/.claude/agents/batman-qa.md" "$T/uh/p/.claude/agents/"
printf '{"hooks":{"PreToolUse":[{"matcher":"Agent","hooks":[{"type":"command","command":"bash scripts/surfer-gate/check.sh"}]}]}}' > "$T/uh/p/.claude/settings.json"
printf '{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"bash x/context-awareness-hook.sh"}]}]}}' > "$T/uh/home/.claude/settings.json"
HOME="$T/uh/home" bash "$R/tools/unhook-v23.sh" --apply --remove-files "$T/uh/p" >/dev/null 2>&1
! grep -q surfer-gate "$T/uh/p/.claude/settings.json" && grep -q context-awareness "$T/uh/home/.claude/settings.json" && [ -d "$T/uh/p/docs/mine" ] && [ ! -e "$T/uh/p/.claude/agents/batman-qa.md" ] \
  && ok "unhook: DIR-scoped, leaves user settings and unrelated empty dirs" || bad "unhook scope"

echo "low fixes"
mkdir -p "$T/lf/home" "$T/lf/proj" "$T/lf/project/sub"; L="$(cd "$T/lf" && pwd)"; now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
printf '%s\tcheck\tVF-01\trsync\t%s\tmine\n%s\tcheck\tVF-02\tspa\t%s\tsibling\n%s\tcheck\tVF-03\tx\t%s\tbelow\n' \
  "$now" "$L/proj" "$now" "$L/project" "$now" "$L/proj/deep" > "$T/lf/home/fired.log"
out="$(cd "$T/lf/proj" && VF_HOME="$T/lf/home" bash "$P/skills/debrief/debrief.sh" fired 1)"
printf '%s' "$out" | grep -q mine && printf '%s' "$out" | grep -q below && ! printf '%s' "$out" | grep -q sibling \
  && ok "debrief fired: this folder and below, not a sibling with the same prefix" || bad "debrief fired prefix match" "$out"
mkdir -p "$T/lf/gh"; jq -cn '{tool_input:{command:"git push --force origin main"}}' | VF_HOME="$T/lf/gh" bash "$P/hooks/guard.sh" >/dev/null
[ "$(cut -f3 "$T/lf/gh/fired.log")" = G-PUSH ] && ok "guard logs force-push as G-PUSH" || bad "guard force-push id" "$(cat "$T/lf/gh/fired.log")"
grep -q 'never use it to write' "$P/agents/vf-lens.md" && ok "vf-lens states its Bash limits" || bad "vf-lens Bash note"

echo "guard-exclude fixes"
# 1. an exclude that protects nothing runtime (node_modules) must not satisfy the rsync guard or check
[ "$(decision "$G" 'rsync -az --delete --exclude node_modules ./ h:/app')" = ask ] && ok "guard asks: --delete excluding only node_modules" || bad "guard node_modules-only exclude"
[ "$(decision "$G" 'rsync -az --delete --exclude metadata.json ./ h:/app')" = ask ] && ok "guard: 'metadata' does not count as data" || bad "guard metadata"
for c in "rsync -az --delete --exclude=.env --exclude node_modules ./ h:/app" "rsync -az --delete --filter='P uploads/' ./ h:/app" 'rsync -az --delete --exclude-from=.rsyncignore ./ h:/app'; do
  [ "$(decision "$G" "$c")" = - ] && ok "guard allows: $c" || bad "guard should allow: $c"
done
mkdir -p "$T/gx" && printf 'rsync -az --delete \\\n  --exclude node_modules ./ h:/app\n' > "$T/gx/deploy.sh"
expect_rc 1 "rsync-excludes fails when only node_modules is excluded" bash "$P/checks/rsync-excludes.sh" "$T/gx/deploy.sh"
# 2. uninstall must stop the SessionStart sync from re-linking
H3="$T/h3"; mkdir -p "$H3"; E3="HOME=$H3 VF_HOME=$H3/.voidforge CLAUDE_RULES_DIR=$H3/.claude/rules"
env $E3 bash "$P/bin/vf-install" --quiet; env $E3 bash "$P/bin/vf-install" --uninstall --quiet; env $E3 bash "$P/hooks/sync.sh" </dev/null >/dev/null
[ ! -e "$H3/.claude/rules/voidforge-deploy.md" ] && ok "after uninstall, the next session does not re-link" || bad "sync re-linked after uninstall"
# 3. unhook --remove-files names what it will delete
mkdir -p "$T/uh2/home/.claude" "$T/uh2/p/.claude/agents"; cp "$R/archive/v23/.claude/agents/batman-qa.md" "$T/uh2/p/.claude/agents/"
out="$(HOME="$T/uh2/home" bash "$R/tools/unhook-v23.sh" --remove-files "$T/uh2/p" 2>&1)"
printf '%s' "$out" | grep -q 'would remove.*\.claude/agents/batman-qa\.md' && [ -f "$T/uh2/p/.claude/agents/batman-qa.md" ] && ok "unhook dry run names each file it would delete" || bad "unhook listing" "$out"
# 4. VF-16's stated limit matches redirect-loop's default
want="$(sed -n 's/.*must be \([0-9]\) or fewer.*/\1/p' "$P/rules/host.md")"; have="$(sed -n 's/.*max="\${2:-\([0-9]\)}".*/\1/p' "$P/checks/redirect-loop.sh")"
[ -n "$want" ] && [ "$want" = "$have" ] && ok "VF-16 text and redirect-loop agree ($have hops)" || bad "VF-16 says '${want:-?}', check allows '${have:-?}'"
# 5. nothing claims the npm packages are already deprecated
! grep -nE 'packages? .*(are|is) deprecated|^- \*\*Deprecated\*\*: the npm' "$R/README.md" "$R/CHANGELOG.md" "$R/docs/website-brief.md" && ok "no premature npm-deprecated claim" || bad "docs claim npm deprecation"

echo "rsync table (Codex review cases: H = must ask, M/C = controls)"
mkdir -p "$T/rt"; n=0
while IFS="$(printf '\t')" read -r id want cmd; do
  n=$((n+1)); g="$(decision "$G" "$cmd")"
  printf '%s\n' "$cmd" > "$T/rt/$n.sh"; bash "$P/checks/rsync-excludes.sh" "$T/rt/$n.sh" >/dev/null 2>&1 && c=- || c=ask
  [ "$g" = "$want" ] && [ "$c" = "$want" ] && ok "rsync $id: $want" || bad "rsync $id: want $want, guard $g, check $c" "$cmd"
done <<'CASES'
H1	ask	rsync -a --delete -e 'ssh -F ./ssh_config' build/ fixture.invalid:site/
H2	ask	rsync -a --delete --delete-excluded --exclude=uploads/ build/ fixture.invalid:site/
H3	ask	rsync -an --delete build/ fixture.invalid:site/ && rsync -a --delete build/ fixture.invalid:site/
H4	ask	rsync -a --delete --exclude=uploads/ build/ alpha.invalid:site/ && rsync -a --delete build/ beta.invalid:site/
H5	ask	rsync -a --delete build/ fixture.invalid:site/ # try --dry-run first
H6	ask	sudo -n rsync -a --delete build/ fixture.invalid:site/
H7	ask	/usr/bin/rsync -a --delete build/ fixture.invalid:site/
H8	ask	rsync -a --delete --exclude=uploads/cache/ build/ fixture.invalid:site/
H13	ask	rsync -a --delete --exclude 'uploads/*.tmp' build/ fixture.invalid:site/
M1	-	rsync -a --delete --filter='-r uploads/' build/ fixture.invalid:site/
M2	-	rsync -a --delete --filter=P_uploads/ build/ fixture.invalid:site/
M3	-	rsync -a --delete -f'P uploads/' build/ fixture.invalid:site/
M6	-	rsync -a --delete '--exclude' 'uploads/' build/ fixture.invalid:site/
M7	-	rsync -a --delete --exclude	'uploads/' build/ fixture.invalid:site/
C1	ask	rsync -az --delete build/ fixture.invalid:site/
C2	ask	rsync -az --delete --exclude node_modules build/ fixture.invalid:site/
C3	ask	rsync -az --delete --exclude metadata.json build/ fixture.invalid:site/
C4	ask	rsync -a --del --exclude .git build/ fixture.invalid:site/
C5	ask	rsync -aN --delete-after build/ fixture.invalid:site/
C6	-	rsync -azn --delete build/ fixture.invalid:site/
C7	-	rsync -a --delete --dry-run --itemize-changes build/ fixture.invalid:site/
C8	-	rsync -az --delete --exclude=uploads/ build/ fixture.invalid:site/
C9	-	rsync -a --delete --filter='P uploads/' build/ fixture.invalid:site/
C10	-	rsync -a --delete --exclude-from=.rsyncignore build/ fixture.invalid:site/
C11	-	rsync -a --delete --filter='protect /uploads/' build/ fixture.invalid:site/
C12	-	rsync -a --delete --exclude='**/uploads/***' build/ fixture.invalid:site/
C13	-	rsync -a build/ fixture.invalid:site/
C14	ask	rsync -a --delete --exclude=.env.example build/ fixture.invalid:site/
C15	-	rsync -a --delete --delete-excluded --filter='P uploads/' build/ fixture.invalid:site/
CASES
[ "$(decision "$G" "$(printf 'rsync -a \\\n  --delete ./ h:/app')")" = ask ] && ok "rsync: continued line still judged" || bad "rsync continuation"

echo "hostile file names"
RS=$'#!/bin/sh\nrsync -a --delete ./ fixture.invalid:/srv/app/\n'
mkdir -p "$T/hn" && cd "$T/hn" && git init -q && git config user.email t@t && git config user.name t && git commit -q --allow-empty -m 0
printf '%s' "$RS" > "$(printf 'd\xc3\xa9ploy.sh')"; printf '%s' "$RS" > "$(printf 'd\xd0\xb5ploy.sh')"; printf '%s' "$RS" > '"q.sh'; printf '%s' "$RS" > "$(printf 'a\nb.sh')"
n="$(bash "$P/checks/rsync-excludes.sh" --dir . | grep -c '^FAIL')"
[ "$n" = 4 ] && ok "rsync-excludes scans non-ASCII, look-alike, quoted and newline names in git" || bad "git-quoted names skipped ($n/4)"
mkdir -p "$T/hn2" && printf '%s' "$RS" > "$T/hn2/$(printf 'a\nb.sh')"
expect_rc 1 "rsync-excludes scans a newline name outside git" bash "$P/checks/rsync-excludes.sh" --dir "$T/hn2"
mkdir -p "$T/p|q&r" && printf '%s' "$RS" > "$T/p|q&r/a.sh" && git -C "$T/p|q&r" init -q
expect_rc 1 "rsync-excludes scans a dir named with | and &" bash "$P/checks/rsync-excludes.sh" --dir "$T/p|q&r"
printf '%s' "$RS" > x=y.sh
expect_rc 1 "rsync-excludes reads a file named x=y.sh (not an awk assignment)" bash "$P/checks/rsync-excludes.sh" x=y.sh </dev/null
printf 'eval "export $(cat .env)"\n' > ./-v.sh
expect_rc 1 "env-eval reads a file named -v.sh (not a grep option)" bash "$P/checks/env-eval.sh" -v.sh
printf 'fs.readFileSync(".git/refs/heads/main")\n' > "$(printf 'r\xc3\xa9f.js')"
bash "$P/checks/git-sha.sh" . | grep -q "f.js reads git ref files" && ok "git-sha reads a non-ASCII, untracked name" || bad "git-sha hostile name" "$(bash "$P/checks/git-sha.sh" .)"
mkdir -p "$T/hn3" && printf '%s' "$RS" > "$T/hn3/$(printf 'x.sh\nPASS  fake\033[2K.sh')"
o="$(bash "$P/checks/rsync-excludes.sh" --dir "$T/hn3")"
[ "$(printf '%s\n' "$o" | wc -l | tr -d ' ')" = 1 ] && case "$o" in "FAIL  rsync-excludes  $T/hn3/x.sh?PASS  fake?[2K.sh:2 "*) true ;; *) false ;; esac && ok "a newline or ESC in a name cannot fake an output line" || bad "control chars in output"
grep -q 'x.sh?PASS  fake?\[2K.sh:2$' "$VF_HOME/fired.log" && [ "$(awk -F'\t' '{print NF}' "$VF_HOME/fired.log" | sort -u)" = 6 ] && ok "fired.log keeps 6 fields with hostile names" || bad "fired.log fields"
bash "$P/skills/review/scope.sh" HEAD 2>/dev/null | grep -qx "  $(printf 'd\xc3\xa9ploy.sh')" && ok "scope lists names unquoted" || bad "scope quoted names"
printf '### NEW · t\n**Trigger:** a\n**Symptom:** b\n**Fix:** c\n**Source:** d\n' > ./-v.md
bash "$P/skills/debrief/debrief.sh" add general -v.md | grep -q '^Added' && ok "debrief adds from a file named -v.md" || bad "debrief -v.md"
printf 'x\n' > "$(printf 'n\nl\033[2K.ts')"
o="$(bash "$P/skills/review/scope.sh" HEAD 2>/dev/null)"
printf '%s\n' "$o" | grep -qx '  n?l?\[2K.ts' && ! printf '%s' "$o" | grep -q "$(printf '\033')" && ok "scope keeps a newline name as one entry, no raw ESC" || bad "scope newline/ESC name" "$o"
SA="$(printf '\xf0\x9f\x98\x80.sh')"; SB="$(printf '\xf0\x9f\x98\x81.sh')"
mkdir -p "$T/em" && git -C "$T/em" init -q && printf 'echo hi\n' > "$T/em/$SA" && printf '%s' "$RS" > "$T/em/$SB"
LC_ALL=en_US.UTF-8 expect_rc 1 "two emoji names are not merged by sort (risky one scanned)" bash "$P/checks/rsync-excludes.sh" --dir "$T/em"
printf '\teval "export $(cat .env)"\n' > Makefile
bash "$P/checks/env-eval.sh" Makefile | grep -q "$(printf ':1 shell-expands .env values: \teval')" && ok "env-eval shows the matched line as written (tab kept)" || bad "env-eval line text mangled" "$(bash "$P/checks/env-eval.sh" Makefile | cat -v)"
rm Makefile
GR='fs.readFileSync(".git/refs/heads/main")'
mkdir -p "$T/dd/-proj" && printf '%s\n' "$GR" > "$T/dd/-proj/x.js"
expect_rc 1 "git-sha scans --dir -proj (not an option)" bash -c 'cd "$1" && bash "$2" --dir -proj' _ "$T/dd" "$P/checks/git-sha.sh"
mkdir -p "$T/sr" && cd "$T/sr" && git init -q && git config user.email t@t && git config user.name t && git config submodule.recurse true
printf '%s\n' "$GR" > t.js && git add t.js && git commit -qm t
expect_rc 1 "git-sha with submodule.recurse=true still scans tracked files" bash "$P/checks/git-sha.sh" .
git rm -q --cached t.js && git commit -qm untrack
expect_rc 1 "git-sha with submodule.recurse=true still scans untracked files" bash "$P/checks/git-sha.sh" .
mkdir -p "$T/ff" && mkfifo "$T/ff/pipe.js" && printf '%s\n' "$GR" > "$T/ff/x.js"
bash "$P/checks/git-sha.sh" "$T/ff" > "$T/ff.out" 2>&1 & wp=$!; i=0
while kill -0 $wp 2>/dev/null && [ $i -lt 50 ]; do sleep 0.1; i=$((i+1)); done
if kill -0 $wp 2>/dev/null; then kill $wp; wait $wp 2>/dev/null; bad "git-sha hangs on a named pipe outside git"
else wait $wp; [ $? -eq 1 ] && ok "git-sha skips a named pipe outside git (no hang)" || bad "git-sha fifo rc" "$(cat "$T/ff.out")"; fi
mkdir -p "$T/ur" && printf '%s' "$RS" > "$T/ur/deploy.sh" && cp "$T/ur/deploy.sh" "$T/ur/load.sh" && chmod 000 "$T/ur/deploy.sh" "$T/ur/load.sh"
if [ -r "$T/ur/deploy.sh" ]; then ok "unreadable script (skipped: running as root)"
else bash "$P/checks/rsync-excludes.sh" "$T/ur/deploy.sh" >/dev/null; r1=$?; bash "$P/checks/env-eval.sh" "$T/ur/load.sh" >/dev/null; r2=$?
  [ $r1 = 1 ] && [ $r2 = 1 ] && ok "an unreadable script fails rsync-excludes and env-eval, not PASS" || bad "unreadable script ($r1 $r2)"; fi
chmod 600 "$T/ur/deploy.sh" "$T/ur/load.sh"
mkdir -p "$T/gu" && cd "$T/gu" && git init -q && git config user.email t@t && git config user.name t
printf '%s\n' "$GR" > b.js && git add b.js && git commit -qm b && chmod 000 b.js
if [ -r b.js ]; then ok "unreadable tracked file (skipped: running as root)"
else expect_rc 1 "git-sha fails when git grep cannot read a tracked file" bash "$P/checks/git-sha.sh" .; fi
chmod 600 b.js
rm b.js && git rm -q --cached b.js && git commit -qm rm && printf 'x\n' > ok.js && git add ok.js && git commit -qm ok
mkdir -p "$T/xdg/git" && chmod 000 "$T/xdg/git"
if [ -r "$T/xdg/git" ]; then ok "git warning (skipped: running as root)"
else XDG_CONFIG_HOME="$T/xdg" expect_rc 0 "git-sha passes a clean project despite a harmless git warning" bash "$P/checks/git-sha.sh" .; fi
chmod 700 "$T/xdg/git"
mkdir -p "$T/gi" && cd "$T/gi" && git init -q && git config user.email t@t && git config user.name t
printf '%s\n' "$GR" > a.js && printf '%s' "$RS" > deploy.sh && git add a.js deploy.sh && git commit -qm a && printf 'a.js\ndeploy.sh\n' > .gitignore
bash "$P/checks/git-sha.sh" . >/dev/null; r1=$?; bash "$P/checks/rsync-excludes.sh" --dir . >/dev/null; r2=$?
[ $r1 = 1 ] && [ $r2 = 1 ] && ok "tracked files matching an ignore rule are still scanned" || bad "tracked ignored files ($r1 $r2)"
mkdir -p "$T/sd" && cd "$T/sd" && git init -q && git config user.email t@t && git config user.name t && git commit -q --allow-empty -m 0
: > "$(printf 'a\nb')"; : > "$(printf 'a\tb')"; : > 'a?b'
[ "$(bash "$P/skills/review/scope.sh" HEAD | grep -cx '  a?b')" = 3 ] && ok "scope keeps a\\nb, a\\tb and a?b as three names" || bad "scope dedupe after cleaning" "$(bash "$P/skills/review/scope.sh" HEAD | cat -A 2>/dev/null || bash "$P/skills/review/scope.sh" HEAD)"
echo "hard links and unreadable folders"
EV=$'eval "export $(cat .env)"\n'
risky() { mkdir -p "$1" && printf '%s' "$RS" > "$1/deploy.sh" && printf '%s' "$EV" > "$1/env.sh" && printf '%s\n' "$GR" > "$1/ref.js"; }
three() { # three <dir> <folder>: exit codes of the three scans, and "named" if each has a FAIL line naming the folder
  local c o r s="" k=0
  for c in rsync-excludes env-eval git-sha; do
    o="$(bash "$P/checks/$c.sh" --dir "$1" 2>/dev/null)"; r=$?; s="$s$r"
    printf '%s\n' "$o" | grep '^FAIL' | grep -q "$2" && k=$((k+1)); done
  [ $k = 3 ] && s="$s named"; echo "$s"; }
for m in git plain; do
  H="$T/hl-$m"; mkdir -p "$H/a/scripts"; risky "$H/a/node_modules"; ln "$H/a/node_modules"/* "$H/a/scripts/"
  [ $m = git ] && git -C "$H/a" init -q && echo node_modules/ > "$H/a/.gitignore"
  r="$(three "$H/a" scripts/)"
  [ "$r" = "111 named" ] && ok "$m: a file hard-linked into a skipped and a scanned folder is scanned" || bad "$m: hard link in two folders ($r)"
  mkdir -p "$H/b" && ln "$H/a/scripts"/* "$H/b/" && { [ $m = plain ] || git -C "$H/b" init -q; }
  r="$(three "$H/b" .)"
  [ "$r" = "111 named" ] && ok "$m: a hard link to a file outside the project is scanned" || bad "$m: hard link from outside ($r)"
  # Folder modes: 000 closed; 444 names can be listed, files not opened. The risky files have a second name elsewhere.
  for mode in 000 444; do
    L="$H/l$mode"; mkdir -p "$L/locked" && echo 'echo hi' > "$L/ok.sh" && ln "$H/b"/*.* "$L/locked/" && { [ $m = plain ] || git -C "$L" init -q; }
    chmod $mode "$L/locked"
    if [ -x "$L/locked" ]; then ok "$m: unreadable folder $mode (skipped: running as root)"
    else r="$(three "$L" locked)"
      [ "$r" = "111 named" ] && ok "$m: hard links in an unreadable folder ($mode) fail all three scans, folder named" || bad "$m: unreadable folder $mode ($r)"; fi
    chmod 700 "$L/locked"
  done
done
L="$T/hl-git/tracked"; mkdir -p "$L" && cd "$L" && git init -q && git config user.email t@t && git config user.name t
risky locked/in && echo 'echo hi' > ok.sh && echo 'echo hi' > gone.sh && git add . && git commit -qm a && rm gone.sh && chmod 000 locked
if [ -x locked ]; then ok "tracked files in an unreadable folder (skipped: running as root)"
else r="$(three . locked)"; [ "$r" = "111 named" ] && ok "tracked files in an unreadable folder fail all three scans" || bad "tracked files in an unreadable folder ($r)"; fi
chmod 700 locked && git rm -rq --cached locked && rm -rf locked && git commit -qm b
r="$(three . none)"; [ "$r" = 000 ] && ok "a tracked file that was deleted does not fail the scans" || bad "deleted tracked file ($r)"
mkdir cache && echo cache/ > .gitignore && chmod 000 cache
r="$(three . none)"; [ "$r" = 000 ] && ok "an unreadable folder that git ignores does not fail the scans" || bad "ignored unreadable folder ($r)"
chmod 700 cache; mkdir -p "$T/xdg2/git" && chmod 000 "$T/xdg2/git"
r="$(XDG_CONFIG_HOME="$T/xdg2" three . none)"; [ "$r" = 000 ] && ok "a harmless git warning does not fail the scans" || bad "harmless git warning ($r)"
chmod 700 "$T/xdg2/git"; echo junk > .git/index
r="$(three . index)"; [ "$r" = "111 named" ] && ok "a git listing that fails is a FAIL, not a skip" || bad "broken git index ($r)"
echo "paths that do not exist"
mkdir -p "$T/np" && cd "$T/np" && echo 'echo hi' > ok.sh && ln -s nowhere dangling.sh
for c in rsync-excludes env-eval; do
  o="$(bash "$P/checks/$c.sh" nofile.sh)"; r=$?
  [ $r = 1 ] && [ "$o" = "$(printf 'FAIL  %-15s %s' $c "'nofile.sh' not found; not scanned")" ] && ok "$c: a named file that does not exist is a FAIL with its name" || bad "$c nofile.sh (rc=$r)" "$o"
  o="$(bash "$P/checks/$c.sh" ok.sh dangling.sh "")"; r=$?
  [ $r = 1 ] && [ "$(printf '%s\n' "$o" | grep -c '^FAIL.*not found')" = 2 ] && ! printf '%s' "$o" | grep -q PASS && ok "$c: one good file does not hide a dangling link or an empty name" || bad "$c mixed names (rc=$r)" "$o"
  expect_rc 0 "$c: an existing file still passes" bash "$P/checks/$c.sh" ok.sh
  expect_rc 2 "$c: no file named is still a skip" bash "$P/checks/$c.sh"
done
for c in rsync-excludes env-eval git-sha remote-creds; do
  o="$(bash "$P/checks/$c.sh" --dir no/dir 2>&1)"; r=$?
  [ $r = 1 ] && printf '%s' "$o" | grep -q "^FAIL.*'no/dir' not found" && ok "$c: a folder that does not exist is a FAIL with its name" || bad "$c --dir no/dir (rc=$r)" "$o"
done
expect_rc 1 "static fails on a folder that does not exist" bash "$P/bin/vf-check" static no/dir
expect_rc 0 "static still passes an existing plain folder" bash "$P/bin/vf-check" static .
echo "folders left out"
left() { bash "$P/bin/vf-check" static "$1" 2>/dev/null | grep '^Not looked at'; }   # static prints it once, not per check
W="$T/left"; mkdir -p "$W" && cd "$W" && git init -q g && cd g && git config user.email t@t && git config user.name t
echo 'echo hi' > ok.sh && git add ok.sh && git commit -qm a
[ -z "$(left .)" ] && ok "nothing left out: no extra line" || bad "extra line without a left-out folder" "$(left .)"
printf 'node_modules/\ncache/\n*.log\n' > .gitignore && mkdir -p web/node_modules/x cache/in && : > web/node_modules/x/i.js && : > cache/in/f && : > a.log
git init -q nested && echo 'echo hi' > nested/a.sh
o="$(left .)"; [ "$o" = "Not looked at: cache/, nested/, web/node_modules/" ] && ok "git: ignored folders and a nested repo are named, once" || bad "git: left-out folders" "$o"
for c in rsync-excludes env-eval git-sha; do
  o="$(bash "$P/checks/$c.sh" --dir . 2>/dev/null)"; r=$?
  [ $r = 0 ] && [ "$(printf '%s\n' "$o" | sed -n 1p | cut -c1-4)" = PASS ] && [ "$(printf '%s\n' "$o" | sed -n '2,$p')" = "Not looked at: cache/, nested/, web/node_modules/" ] && ok "$c alone: the line follows the result, exit code 0" || bad "$c alone: left-out line (rc=$r)" "$o"
done
o="$(bash "$P/checks/env-eval.sh" ok.sh)"; case "$o" in *"Not looked"*) bad "the line shows for a single named file" "$o" ;; *) ok "a single named file gets no such line" ;; esac
chmod 000 cache; o="$(left .)"; chmod 700 cache
[ "$o" = "Not looked at: cache/, nested/, web/node_modules/" ] && ok "git: an unreadable ignored folder is named too" || bad "git: unreadable ignored folder" "$o"
o="$(left cache/in)"; [ "$o" = "Not looked at: ./" ] && ok "git: a scan started inside an ignored folder says so" || bad "git: inside an ignored folder" "$o"
git init -q sub && (cd sub && git config user.email t@t && git config user.name t && git commit -q --allow-empty -m s) && git add sub 2>/dev/null
mkdir -p "cache/node_modules" "z/$(printf 'q\nPASS\033[2K')/cache"
o="$(left . | cat -v)"; [ "$o" = "Not looked at: cache/, nested/, sub/ and 2 more" ] && ok "git: a submodule is named; more than three folders end in a count" || bad "git: submodule or count" "$o"
o="$(left z)"; [ "$o" = "Not looked at: q?PASS?[2K/cache/" ] && ok "git: control characters in a left-out name are cleaned" || bad "git: left-out name cleaning" "$o"
cd "$W" && mkdir -p p/node_modules/a/node_modules p/s/node_modules && echo 'echo hi' > p/ok.sh && chmod 000 p/s/node_modules
o="$(left p/)"; r="$(bash "$P/bin/vf-check" static p >/dev/null 2>&1; echo $?)"; chmod 700 p/s/node_modules
[ "$o" = "Not looked at: node_modules/, s/node_modules/" ] && [ $r = 0 ] && ok "plain: node_modules is named, also when unreadable, exit code 0" || bad "plain: left-out folders (rc=$r)" "$o"
printf '%s' "$RS" > p/deploy.sh; bash "$P/bin/vf-check" static p > out 2>/dev/null; r=$?
[ $r = 1 ] && [ "$(tail -1 out)" = "Not looked at: node_modules/, s/node_modules/" ] && ok "a FAIL keeps exit code 1; the line comes last" || bad "left-out line after a FAIL (rc=$r)" "$(cat out)"
echo "the wrong kind of path"
mkdir -p "$T/kind/folder" && cd "$T/kind" && mkfifo pipe && echo 'echo hi' > ok.sh && ln -s ok.sh link.sh
for c in rsync-excludes env-eval; do
  for a in folder pipe; do o="$(bash "$P/checks/$c.sh" ok.sh $a)"; r=$?
    [ $r = 1 ] && [ "$o" = "$(printf 'FAIL  %-15s %s' $c "'$a' is not a regular file; not scanned")" ] && ok "$c: a $a given as a file is a FAIL with its name" || bad "$c $a (rc=$r)" "$o"; done
  expect_rc 0 "$c: a link to a file is a file" bash "$P/checks/$c.sh" link.sh
done
for c in rsync-excludes env-eval git-sha remote-creds; do
  o="$(bash "$P/checks/$c.sh" --dir ok.sh 2>&1)"; r=$?
  [ $r = 1 ] && printf '%s' "$o" | grep -q "^FAIL.*'ok.sh' is not a folder" && ok "$c: a file given as a folder is a FAIL with its name" || bad "$c --dir ok.sh (rc=$r)" "$o"
done
echo "a project path that is a symlink"
mkdir -p "$T/pl" && cd "$T/pl" && risky real/in && mkdir -p real/node_modules && ln -s real current
for a in current current/; do r="$(three $a in/)"
  [ "$r" = "111 named" ] && ok "plain: all three scans read the project behind $a" || bad "plain: linked project path $a ($r)"; done
[ "$(left current)" = "Not looked at: node_modules/" ] && ok "plain: left-out folders behind a linked project path are named" || bad "plain: left-out line behind a link" "$(left current)"
git -C real init -q; r="$(three current in/)"; [ "$r" = "111 named" ] && ok "git: all three scans read the project behind a link" || bad "git: linked project path ($r)"
echo "scripts that are symlinks"
for m in plain git; do
  K="$T/sl-$m"; mkdir -p "$K/p" && cd "$K" && risky sec/in && echo 'echo hi' > p/ok.sh && for f in deploy.sh env.sh ref.js; do ln -s ../sec/in/$f p/$f; done
  [ $m = plain ] || { git -C p init -q && git -C p add .; }
  r="$(three p ref.js)"; case "$r" in 111*) ok "$m: a script that is a symlink is scanned" ;; *) bad "$m: linked scripts ($r)" ;; esac
  for lock in sec sec/in; do chmod 000 $lock   # the folder that holds the target, and one above it
    if [ -x $lock ]; then ok "$m: linked scripts, target locked (skipped: running as root)"
    else o="$(bash "$P/bin/vf-check" static p 2>&1)"; r=$?
      [ $r = 1 ] && [ "$(printf '%s\n' "$o" | grep -cE '^FAIL  (rsync-excludes  p/deploy.sh is not |env-eval        p/env.sh is not |git-sha         ref.js listed but un)readable')" = 3 ] && ok "$m: a script that links into a locked folder ($lock) is a FAIL with its name" || bad "$m: link into locked $lock (rc=$r)" "$o"; fi
    chmod 700 $lock; done
  rm p/*.sh p/ref.js; ln -s ../way sec/hop; ln -s sec/in way; ln -s ../sec/hop/deploy.sh p/deploy.sh; chmod 000 sec/in; [ $m = plain ] || git -C p add -A
  if [ -x sec/in ]; then ok "$m: chain of links (skipped: running as root)"
  else expect_rc 1 "$m: a chain of links into a locked folder is followed" bash "$P/checks/rsync-excludes.sh" --dir p; fi
  chmod 700 sec/in
done
mkdir -p "$T/sl-odd/t" && cd "$T/sl-odd" && echo 'echo hi' > ok.sh && ln -s loop.sh loop.sh && ln -s gone gone.sh && ln -s . t/again && ln -s t deploy && ln -s ok.sh fine.sh
o="$(bash "$P/bin/vf-check" static . 2>/dev/null)"; r=$?
[ $r = 0 ] && [ "$(printf '%s\n' "$o" | tail -1)" = "Not looked at: deploy, gone.sh, loop.sh" ] && ok "plain: script links that lead to no file are named; loops end" || bad "plain: odd links (rc=$r)" "$o"
echo "which repository is asked"
mkdir -p "$T/env" && cd "$T/env" && git init -q hook && git init -q other && git -C other remote add origin 'https://user:not-a-real-pw@fixture.invalid/x.git' && risky other/s
hooked() { GIT_DIR="$T/env/hook/.git" GIT_WORK_TREE="$T/env/hook" GIT_INDEX_FILE="$T/env/hook/.git/index" GIT_PREFIX= "$@"; }
o="$(hooked bash "$P/checks/remote-creds.sh" other)"; r=$?
[ $r = 1 ] && ! printf '%s' "$o" | grep -q not-a-real && ok "remote-creds from a git hook reads the named repo, value hidden" || bad "remote-creds with GIT_DIR set (rc=$r)" "$o"
r="$(hooked three other s/)"; [ "$r" = "111 named" ] && ok "the three scans from a git hook read the named repo" || bad "scans with GIT_DIR set ($r)"
echo node_modules/ > other/.gitignore; mkdir other/node_modules; [ "$(hooked left other)" = "Not looked at: node_modules/" ] && ok "the left-out line from a git hook is about the named repo" || bad "left-out line with GIT_DIR set" "$(hooked left other)"
broken() { # broken <name> <text git must be quoted with>
  local o r; o="$(bash "$P/checks/remote-creds.sh" b/s 2>&1)"; r=$?
  [ $r = 1 ] && printf '%s\n' "$o" | grep -q "^FAIL.*$2" && [ "$(printf '%s\n' "$o" | wc -l | tr -d ' ')" = 1 ] && ok "remote-creds: $1 is a FAIL with git's error" || bad "remote-creds: $1 (rc=$r)" "$o"; }
git init -q b && mkdir b/s && cp b/.git/config cfg && echo '[broken' > b/.git/config && broken "a damaged .git/config" "bad config line 1"; cp cfg b/.git/config
chmod 000 b/.git/config; if [ -r b/.git/config ]; then ok "unreadable .git/config (skipped: running as root)"; else broken "an unreadable .git/config" "ermission denied"; fi; chmod 600 b/.git/config
chmod 000 b/.git; if [ -r b/.git ]; then ok "unreadable .git (skipped: running as root)"; else broken "an unreadable .git" "not a git repository"; fi; chmod 700 b/.git
mv b/.git/HEAD h && broken "a .git without HEAD" "not a git repository"; mv h b/.git/HEAD
expect_rc 0 "remote-creds: the repaired repo passes" bash "$P/checks/remote-creds.sh" b/s
mkdir -p n/.git; expect_rc 2 "remote-creds: a plain folder, even with an empty .git, is still a skip" bash "$P/checks/remote-creds.sh" n
echo "an unreadable folder whose whole content git ignores"
mkdir -p "$T/ai" && cd "$T/ai" && git init -q && mkdir -p pg/in sub/pg && echo 'echo hi' > ok.sh && : > pg/f && : > sub/pg/f && chmod 000 pg
if [ -x pg ]; then ok "ignored content (skipped: running as root)"; else
  row() { # row <want: exit codes> <name> <root .gitignore> [sub/.gitignore]
    local r l; printf "$3" > .gitignore; rm -f sub/.gitignore; [ -z "${4:-}" ] || printf "$4" > sub/.gitignore
    r="$(three . pg)"; l="$(left .)"
    case "$1$l" in 000*pg/*|111*) [ "${r%% *}" = "$1" ] && ok "$2" || bad "$2 ($r)" "$l" ;; *) bad "$2: not named ($r)" "$l" ;; esac; }
  row 000 "pg/* : not a FAIL, named under Not looked at" 'pg/*\n'
  row 000 "a ! rule above pg/* does not matter" '!keep.sh\npg/*\n'
  row 000 "pg/** is read the same way" '/pg/**\n'
  row 111 "a ! rule below pg/* may take a file back: FAIL" 'pg/*\n!pg/keep.sh\n'
  row 111 "a last rule !pg/* takes everything back: FAIL" 'pg/*\n!pg/*\n'
  row 111 "a rule for some names only: FAIL" 'pg/*.log\npg/v*\n'
  row 111 "no rule: FAIL" '*.log\n'
  chmod 700 pg; rm -r pg; chmod 000 sub/pg
  row 000 "sub/pg/* from the root file" 'sub/pg/*\n'
  row 000 "pg/* from the nearer file" '*.log\n' 'pg/*\n'
  row 111 "a ! rule in a nearer .gitignore: FAIL" 'sub/pg/*\n' '!pg/keep.sh\n'
  printf 'sub/pg/*\n' > .gitignore; rm -f sub/.gitignore; [ "$(left sub)" = "Not looked at: pg/" ] && expect_rc 0 "a scan started in a subfolder decides the same" bash "$P/bin/vf-check" static sub || bad "scan of a subfolder" "$(left sub)"
  chmod 700 sub/pg; : > sub/pg/deploy.sh; git add -f sub/pg/deploy.sh; chmod 000 sub/pg
  expect_rc 1 "a tracked file in such a folder is still a FAIL" bash "$P/checks/rsync-excludes.sh" --dir .
fi; chmod -R u+rwx .
cd "$R"

echo "lint"
expect_rc 0 "tools/lint.sh" bash "$R/tools/lint.sh"

echo
echo "passed $pass, failed $fail"
[ $fail -eq 0 ]
