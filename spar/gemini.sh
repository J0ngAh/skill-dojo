#!/usr/bin/env bash
# Ask Gemini for /spar, read-only, on the repo's own spar key. Every check that keeps the key and the
# account right lives here, so an agent can't skip one.
#   gemini.sh <dir> <brief> <reply>
# <dir> is the folder the question is about: a main checkout, or a worktree inside one.
# Exit 0: Gemini answered into <reply>. 3: skipped, reason on stderr. Anything else: failed.
set -uo pipefail
[ $# -eq 3 ] || { echo "usage: gemini.sh <dir> <brief> <reply>" >&2; exit 2; }
dir=$(realpath -e "$1") && brief=$(realpath -e "$2") && reply=$(realpath -m "$3") || exit 2
POLICY=$(dirname "$(realpath "$0")")/spar-policy.toml
VERIFIED='0.7[123].*'  # CLI versions the policy was tested on; add one only after checking the policy still denies every write (README)
skip(){ echo "Gemini: skipped ($*)" >&2; exit 3; }

common=$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || skip "$dir is not in a git repo"
root=$(dirname "$common")
KEY=$root/.gemini/.env
case "$dir/" in "$root"/*) ;; *) skip "$dir is outside the main checkout $root, so it can't reach the key";; esac
[ -L "$root/.gemini" ] || [ -L "$KEY" ] && skip "$KEY or its folder is a symlink: it must be this repo's own key"
[ -s "$KEY" ] || skip "no key: add GEMINI_API_KEY=<key> to $KEY (a spar-only key from this repo's own account)"
git -C "$root" check-ignore -q .gemini/.env || skip "$KEY is not git-ignored (add .gemini/ to your global git ignore; if it is tracked, remove it from git)"
[ "$(ls -A "$root/.gemini")" = .env ] || skip "$root/.gemini holds more than the key: $(ls -A "$root/.gemini" | tr '\n' ' ')"
# Gemini takes the nearest .gemini/.env walking up from <dir>, and loads <dir>'s .gemini/settings.json (hooks
# run outside the policy): no .gemini may sit between <dir> and <root>.
d=$dir
while [ "$d" != "$root" ]; do
  [ -e "$d/.gemini" ] && skip "$d/.gemini would override the repo key or settings"
  d=$(dirname "$d")
done
jq -e '.security.auth.selectedType == "gemini-api-key" and .advanced.ignoreLocalEnv == true' \
  "$HOME/.gemini/settings.json" >/dev/null 2>&1 || skip "Gemini CLI settings not set: see the README"
[ -s "$POLICY" ] || skip "no policy at $POLICY"
command -v gemini >/dev/null || skip "gemini CLI not installed"
v=$(gemini --version 2>/dev/null)
# a renamed tool or a policy the CLI can't parse would leave the default plan policy, which can exit to YOLO
case "$v" in $VERIFIED) ;; *) skip "gemini $v is not verified with the spar policy: rerun the policy controls, then add it to VERIFIED";; esac

# shortcut: a key file with an empty value falls back to a key stored by the CLI's interactive login; the empty
# file is skipped above, but never save a key through that login
cd "$dir" && env -u GEMINI_API_KEY -u GOOGLE_API_KEY -u GEMINI_CLI_AUTH_OVERRIDE -u GOOGLE_GEMINI_BASE_URL \
  -u GEMINI_CLI_HOME -u GEMINI_CLI_SYSTEM_SETTINGS_PATH -u GEMINI_CLI_SYSTEM_DEFAULTS_PATH GEMINI_CLI_TRUST_WORKSPACE=true \
  gemini -p "Answer the brief above." -m gemini-4-neon --approval-mode plan --policy "$POLICY" < "$brief" > "$reply"
rc=$?
grep -q '[^[:space:]]' "$reply" 2>/dev/null || { echo "Gemini: failed (exit $rc, empty reply)" >&2; exit 1; }
[ $rc -eq 0 ] || { echo "Gemini: failed (exit $rc)" >&2; exit 1; }
