#!/usr/bin/env bash
# spar/gemini.sh: which folder and key Gemini would run with, and every skip. A stub gemini on PATH
# records what it was given, so nothing is billed; the key files hold a dummy value.
set -u
L=$(cd "$(dirname "$0")/.." && pwd)/spar/gemini.sh
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok(){ if [ "$1" = "$2" ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $3 (got '$1', want '$2')"; fi; }

export HOME=$T/home; unset XDG_CONFIG_HOME GIT_CONFIG_GLOBAL; export GIT_CONFIG_NOSYSTEM=1
mkdir -p "$HOME/.gemini" "$HOME/.config/git" "$T/bin"
printf '.gemini/\n' > "$HOME/.config/git/ignore"
good='{"security":{"auth":{"selectedType":"gemini-api-key"}},"advanced":{"ignoreLocalEnv":true}}'
printf '%s' "$good" > "$HOME/.gemini/settings.json"
cat > "$T/bin/gemini" <<'EOF'
#!/usr/bin/env bash
[ "${1-}" = --version ] && { echo "${STUB_VERSION:-0.71.1}"; exit 0; }
{ echo "cwd=$PWD"
  echo "env=${GEMINI_API_KEY-u} ${GOOGLE_API_KEY-u} ${GEMINI_CLI_AUTH_OVERRIDE-u} ${GOOGLE_GEMINI_BASE_URL-u} ${GEMINI_CLI_HOME-u} ${GEMINI_CLI_SYSTEM_SETTINGS_PATH-u} ${GEMINI_CLI_SYSTEM_DEFAULTS_PATH-u} trust=${GEMINI_CLI_TRUST_WORKSPACE-u}"
  echo "args=$*"; echo "stdin=$(cat)"; } > "$STUB_LOG"
echo "${STUB_REPLY-REPLY}"; exit "${STUB_RC:-0}"
EOF
chmod +x "$T/bin/gemini"; export PATH=$T/bin:$PATH STUB_LOG=$T/stub.log
echo "the brief" > "$T/brief"

fresh(){ rm -rf "$T/r" "$T/ext" "$T/stub.log"; mkdir -p "$T/r/.gemini" "$T/r/.claude/worktrees/w"; git init -q "$T/r"
  printf 'GEMINI_API_KEY=dummy\n' > "$T/r/.gemini/.env"; }
run(){ "$L" "$1" "$T/brief" "$T/reply" 2>"$T/err"; echo $?; }

fresh
export GEMINI_API_KEY=x GOOGLE_API_KEY=x GEMINI_CLI_AUTH_OVERRIDE=x GOOGLE_GEMINI_BASE_URL=x GEMINI_CLI_HOME=x \
  GEMINI_CLI_SYSTEM_SETTINGS_PATH=x GEMINI_CLI_SYSTEM_DEFAULTS_PATH=x
ok "$(run "$T/r")" 0 "main checkout runs"
ok "$(sed -n 1p "$T/stub.log")" "cwd=$T/r" "runs from the main checkout"
ok "$(sed -n 2p "$T/stub.log")" "env=u u u u u u u trust=true" "keys, auth override, base URL and settings paths cleared; folder trusted"
unset GEMINI_API_KEY GOOGLE_API_KEY GEMINI_CLI_AUTH_OVERRIDE GOOGLE_GEMINI_BASE_URL GEMINI_CLI_HOME \
  GEMINI_CLI_SYSTEM_SETTINGS_PATH GEMINI_CLI_SYSTEM_DEFAULTS_PATH
ok "$(grep -c -- "-m gemini-4-neon --approval-mode plan --policy /.*/spar/spar-policy.toml\$" "$T/stub.log")" 1 "Neon, plan mode, the repo's policy"
ok "$(sed -n 4p "$T/stub.log")" "stdin=the brief" "the brief reaches Gemini"
ok "$(cat "$T/reply")" REPLY "reply written"
fresh; (cd "$T" && "$L" r/.claude/worktrees/w brief reply 2>/dev/null); ok "$?:$(cat "$T/reply")" 0:REPLY "relative paths resolve from the caller, not <dir>"

fresh; ok "$(run "$T/r/.claude/worktrees/w")" 0 "nested folder runs, on the root key"
fresh; git -C "$T/r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init; git -C "$T/r" worktree add -q "$T/ext"
ok "$(run "$T/ext")" 3 "worktree outside the main checkout skips"
fresh; mkdir -p "$T/r/.claude/worktrees/w/.gemini"; printf 'GEMINI_API_KEY=other\n' > "$T/r/.claude/worktrees/w/.gemini/.env"
ok "$(run "$T/r/.claude/worktrees/w")" 3 "nearer key in the worktree is refused"
fresh; mkdir -p "$T/r/.claude/worktrees/.gemini"; ok "$(run "$T/r/.claude/worktrees/w")" 3 "a .gemini between worktree and root is refused"
fresh; mkdir -p "$T/r/.claude/worktrees/w/.gemini"; echo '{}' > "$T/r/.claude/worktrees/w/.gemini/settings.json"
ok "$(run "$T/r/.claude/worktrees/w")" 3 "workspace settings in the worktree are refused"
fresh; echo '{}' > "$T/r/.gemini/settings.json"; ok "$(run "$T/r")" 3 "anything but the key in root .gemini is refused"
fresh; mv "$T/r/.gemini/.env" "$T/other"; ln -s "$T/other" "$T/r/.gemini/.env"; ok "$(run "$T/r")" 3 "a symlinked key is refused"
fresh; rm "$T/r/.gemini/.env"; ok "$(run "$T/r")" 3 "no key file skips"
ok "$(grep -c "no key: add GEMINI_API_KEY" "$T/err")" 1 "missing key says what to add"
fresh; : > "$T/r/.gemini/.env"; ok "$(run "$T/r")" 3 "empty key file skips"
mkdir -p "$T/plain"; ok "$(run "$T/plain")" 3 "a folder outside any git repo skips"
fresh; : > "$HOME/.config/git/ignore"; ok "$(run "$T/r")" 3 "key not git-ignored skips"; printf '.gemini/\n' > "$HOME/.config/git/ignore"
fresh; echo '{"security":{"auth":{"selectedType":"oauth-personal"}},"advanced":{"ignoreLocalEnv":true}}' > "$HOME/.gemini/settings.json"
ok "$(run "$T/r")" 3 "personal-login settings skip"; printf '%s' "$good" > "$HOME/.gemini/settings.json"
fresh; ok "$(STUB_VERSION=0.72.0 run "$T/r")" 0 "a verified CLI version (0.72) runs"
fresh; ok "$(STUB_VERSION=0.73.0 run "$T/r")" 0 "a verified CLI version (0.73) runs"
fresh; ok "$(STUB_VERSION=0.74.0 run "$T/r")" 3 "an unverified CLI version skips"
fresh; ok "$(STUB_RC=1 run "$T/r")" 1 "a failed call is a failure, not a skip"
fresh; ok "$(STUB_REPLY= run "$T/r")" 1 "an empty reply is a failure"
fresh; rm "$T/r/.gemini/.env"; run "$T/r" >/dev/null; ok "$([ -e "$T/stub.log" ] && echo called || echo not)" not "a skip never calls gemini"

echo "spar gemini launcher: $pass passed, $fail failed"; [ $fail -eq 0 ]
