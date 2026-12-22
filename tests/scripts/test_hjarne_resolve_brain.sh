#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/assert.sh"
source "$REPO_ROOT/bin/harness-lib.sh"   # blacksmith_workspace_dir / _blacksmith_die
source "$REPO_ROOT/bin/hjarne-lib.sh"    # units under test

WS=$(cd "$(mktemp -d)" && pwd)           # canonicalized so /tmp symlinks don't break ==
trap 'rm -rf "$WS"' EXIT
mkdir -p "$WS/.oskr"
bash "$REPO_ROOT/bin/hjarne-skeleton.sh" "$WS/hjarne"
export OSKR_WORKSPACE="$WS"
BRAIN="$WS/hjarne"

# M1: resolve_brain == workspace/hjarne == the skeleton stamp target.
GOT=$(hjarne_resolve_brain)
assert_eq "$WS/hjarne" "$GOT" "resolve_brain == workspace/hjarne"
test -d "$GOT/wiki" || { echo "FAIL: resolve_brain path is not the skeleton stamp target ($GOT)" >&2; exit 1; }

# --- hjarne_dir in .oskr/config.json relocates the brain ---------------------------
ELSEWHERE=$(cd "$(mktemp -d)" && pwd)
trap 'rm -rf "$WS" "$ELSEWHERE"' EXIT
cfg() { printf '%s\n' "$1" > "$WS/.oskr/config.json"; }

# M2: a config without the key, or with an empty/null value, keeps the default.
cfg '{"version":1,"forge":"forgejo"}'
assert_eq "$WS/hjarne" "$(hjarne_resolve_brain)" "no hjarne_dir key -> default" || exit 1
cfg '{"hjarne_dir":""}'
assert_eq "$WS/hjarne" "$(hjarne_resolve_brain)" "empty hjarne_dir -> default" || exit 1
cfg '{"hjarne_dir":null}'
assert_eq "$WS/hjarne" "$(hjarne_resolve_brain)" "null hjarne_dir -> default" || exit 1

# M3: an absolute path is used as-is; a trailing slash is dropped.
cfg "{\"hjarne_dir\":\"$ELSEWHERE/brain/\"}"
assert_eq "$ELSEWHERE/brain" "$(hjarne_resolve_brain)" "absolute hjarne_dir" || exit 1

# M4: ~/ expands against $HOME.
cfg '{"hjarne_dir":"~/Vault/claude/hjarne"}'
assert_eq "/fake/home/Vault/claude/hjarne" "$(HOME=/fake/home; hjarne_resolve_brain)" "tilde hjarne_dir" || exit 1

# M5: any other relative path is relative to the workspace root.
cfg '{"hjarne_dir":"brains/main"}'
assert_eq "$WS/brains/main" "$(hjarne_resolve_brain)" "workspace-relative hjarne_dir" || exit 1

# M6: hjarne_brain_for_workspace resolves from an explicit workspace dir, with no
# OSKR_WORKSPACE and no upward walk — the form oskr-setup's skeleton verb uses.
cfg "{\"hjarne_dir\":\"$ELSEWHERE/brain\"}"
assert_eq "$ELSEWHERE/brain" "$(unset OSKR_WORKSPACE; cd /; hjarne_brain_for_workspace "$WS")" \
  "brain_for_workspace with explicit ws" || exit 1

# M7: an unreadable config falls back to the default and still exits 0.
cfg '{not json'
assert_eq "$WS/hjarne" "$(hjarne_resolve_brain)" "malformed config -> default" || exit 1

# zsh leg: the libs are sourced from zsh sessions too (see #131/#133).
if command -v zsh >/dev/null 2>&1; then
  cfg '{"hjarne_dir":"~/Vault/claude/hjarne/"}'
  GOT=$(HOME=/fake/home zsh -c "source '$REPO_ROOT/bin/harness-lib.sh'; hjarne_resolve_brain")
  assert_eq "/fake/home/Vault/claude/hjarne" "$GOT" "zsh: tilde hjarne_dir" || exit 1
  cfg '{"version":1}'
  GOT=$(zsh -c "source '$REPO_ROOT/bin/harness-lib.sh'; hjarne_resolve_brain")
  assert_eq "$WS/hjarne" "$GOT" "zsh: default brain" || exit 1
else
  echo "test_hjarne_resolve_brain: zsh not installed; zsh leg skipped"
fi

echo "test_hjarne_resolve_brain: PASS"
