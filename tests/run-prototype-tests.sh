#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

# Dumps resolved prototypes for vanilla Space Age, each mod alone, and every mod together (Stargate Network
# in a set of its own, because it is incompatible with Stargate), plus
# Stargate in the base game and with a test mod replacing its bill, then checks each mod's tests/prototypes.py expectations. Factorio runs through tests/factorio.sh,
# with its own mod and write-data directories, so installed mods and the user's script-output are
# untouched.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FACTORIO_BIN="${FACTORIO_BIN:-/Applications/factorio.app/Contents/MacOS/factorio}"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/bte-prototype-tests.XXXXXX")"
ALL_MODS=(spacelab warp-drive stargate)

cleanup() {
  if [[ "${KEEP_TEST_ARTIFACTS:-0}" == "1" ]]; then
    printf 'Test artifacts: %s\n' "$TEST_ROOT"
  else
    rm -rf "$TEST_ROOT"
  fi
}
trap cleanup EXIT

export FACTORIO_BIN

# dump_data <label> [mod-directory...]; prints the dump path. EXTRA_MODS adds unpackaged test mods.
dump_data() {
  local label="$1"
  shift
  local run_dir="$TEST_ROOT/$label"
  mkdir -p "$run_dir/mods"
  if [[ $# -gt 0 ]]; then
    FACTORIO_MODS_DIR="$run_dir/mods" "$REPO_DIR/make.sh" "$@" >/dev/null
  fi
  # shellcheck disable=SC2086
  if ! "$REPO_DIR/tests/factorio.sh" dump "$run_dir/out" "$run_dir"/mods/*.zip ${EXTRA_MODS:-}; then
    printf 'Factorio failed to load mod set %s:\n' "$label" >&2
    tail -20 "$run_dir/out/factorio.log" >&2
    exit 1
  fi
  printf '%s\n' "$run_dir/out/data-raw-dump.json"
}

check() {
  local label="$1" dump="$2"
  shift 2
  python3 -B "$REPO_DIR/tests/prototype_checks.py" --vanilla "${BASELINE:-$VANILLA}" --dump "$dump" --label "$label" "$@"
}

VANILLA="$(dump_data vanilla)"
status=0
for mod in "${ALL_MODS[@]}"; do
  check "alone" "$(dump_data "$mod" "$mod")" "$mod" || status=1
done
check "together with Stargate" "$(dump_data together "${ALL_MODS[@]}")" "${ALL_MODS[@]}" || status=1

# Stargate in the base game alone, without Space Age, Quality, and Elevated Rails.
export BTE_VANILLA=1
BASE_GAME="$(dump_data base-game)"
BASELINE="$BASE_GAME" check "base game" "$(dump_data stargate-base-game stargate)" stargate || status=1
unset BTE_VANILLA
# Space Age without Quality: each mod alone and all together.
export BTE_NO_QUALITY=1
NO_QUALITY="$(dump_data no-quality)"
for mod in "${ALL_MODS[@]}"; do
  BASELINE="$NO_QUALITY" check "no quality" "$(dump_data "$mod-no-quality" "$mod")" "$mod" || status=1
done
BASELINE="$NO_QUALITY" check "together with Stargate, no quality" "$(dump_data together-no-quality "${ALL_MODS[@]}")" "${ALL_MODS[@]}" || status=1
unset BTE_NO_QUALITY
# Another mod replacing the construction site's bill (bte-stargate-construction-bill).
check "bill override" "$(EXTRA_MODS="$REPO_DIR/stargate/tests/mods/bte-stargate-bill-test" dump_data stargate-bill stargate)" stargate || status=1

# Stargate Network: declared incompatible with Stargate, so it gets its own runs. It requires Space Age,
# so it has no base game run.
NETWORK_MODS=(spacelab warp-drive stargate-network)
check "alone" "$(dump_data stargate-network stargate-network)" stargate-network || status=1
check "together with Stargate Network" "$(dump_data together-network "${NETWORK_MODS[@]}")" "${NETWORK_MODS[@]}" || status=1
export BTE_NO_QUALITY=1
BASELINE="$NO_QUALITY" check "no quality" "$(dump_data stargate-network-no-quality stargate-network)" stargate-network || status=1
BASELINE="$NO_QUALITY" check "together with Stargate Network, no quality" "$(dump_data together-network-no-quality "${NETWORK_MODS[@]}")" "${NETWORK_MODS[@]}" || status=1
unset BTE_NO_QUALITY
check "bill override" "$(EXTRA_MODS="$REPO_DIR/stargate-network/tests/mods/bte-stargate-network-bill-test" dump_data stargate-network-bill stargate-network)" stargate-network || status=1
# Three planets from another mod, which get addresses drawn from their names; BTE_EXPECT_TEST_PLANETS
# makes the checks fail if the helper mod did not load.
BTE_EXPECT_TEST_PLANETS=1 check "mod planets" "$(EXTRA_MODS="$REPO_DIR/stargate-network/tests/mods/bte-stargate-network-planet-test" dump_data stargate-network-planets stargate-network)" stargate-network || status=1

if [[ $status -ne 0 ]]; then
  printf 'PROTOTYPE_TEST_FAIL: see failures above\n' >&2
  exit 1
fi
printf 'PROTOTYPE_TEST_PASS: all prototype tests\n'
