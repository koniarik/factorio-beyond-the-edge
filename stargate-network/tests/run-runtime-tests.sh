#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$(cd "$ROOT_DIR/.." && pwd)"
FACTORIO_BIN="${FACTORIO_BIN:-/Applications/factorio.app/Contents/MacOS/factorio}"
TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/bte-sgn-tests.XXXXXX")"
BUILD_MODS="$TEST_ROOT/build-mods"

cleanup() {
  if [[ "${KEEP_TEST_ARTIFACTS:-0}" == "1" ]]; then
    printf 'Test artifacts: %s\n' "$TEST_ROOT"
  else
    rm -rf "$TEST_ROOT"
  fi
}
trap cleanup EXIT

export FACTORIO_BIN
RUN="$REPO_DIR/tests/factorio.sh"

mkdir "$BUILD_MODS"
FACTORIO_MODS_DIR="$BUILD_MODS" "$REPO_DIR/make.sh" stargate-network

PACKAGE="$(printf '%s\n' "$BUILD_MODS"/bte-stargate-network_*.zip)"
if [[ ! -f "$PACKAGE" ]]; then
  printf 'Stargate Network package was not created\n' >&2
  exit 1
fi
if unzip -Z1 "$PACKAGE" | grep -E -q '/(tests|docs|__pycache__)/|\.(py|pyc|sh)$'; then
  printf 'Packaged mod unexpectedly contains tests/, docs/, or scripts:\n' >&2
  unzip -Z1 "$PACKAGE" | grep -E '/(tests|docs|__pycache__)/|\.(py|pyc|sh)$' >&2
  exit 1
fi

# Space Age is required, so there is no base game pass.
# Smoke test of the shipped package alone, added to a fresh save.
"$RUN" run 120 "$PACKAGE" > "$TEST_ROOT/smoke.log"
printf 'STARGATE_TEST_PASS: fresh-save smoke test\n'

"$RUN" run 56000 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-runtime-test" | tee "$TEST_ROOT/run.log"

if ! grep -q 'STARGATE_TEST_PASS: filters, exact slots, completion, staged build, replacement, grid snapping, gate links, power, circuit, transfer, vehicle and enemy transfer, train transfer, and mining paths completed' "$TEST_ROOT/run.log"; then
  printf 'Stargate Network runtime test did not emit its pass marker\n' >&2
  exit 1
fi
# Addresses and the address book, with three planets from a helper mod.
"$RUN" run 600 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-planet-test" \
  "$ROOT_DIR/tests/mods/bte-stargate-network-address-test" | tee "$TEST_ROOT/address.log"
if ! grep -q 'STARGATE_ADDRESS_TEST_PASS: addresses, mod planets, address book, and force merging' "$TEST_ROOT/address.log"; then
  printf 'Stargate Network address test did not emit its pass marker\n' >&2
  exit 1
fi
# Dialing between planets: the chevrons, the planet rules, one-way travel, and circuit dialing.
"$RUN" run 12000 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-dialing-test" | tee "$TEST_ROOT/dialing.log"
if ! grep -q 'STARGATE_DIALING_TEST_PASS: chevrons, energy, primary gate, busy planets, one-way travel, cancelling, races, circuit dialing, DHD, and own planet' "$TEST_ROOT/dialing.log"; then
  printf 'Stargate Network dialing test did not emit its pass marker\n' >&2
  exit 1
fi
# The dialing console on Aquilo: a frozen one gives its gate nothing, its lights follow thawing and
# freezing, its own heat store and glow, and a removed gate leaves no light on it.
"$RUN" run 12000 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-console-test" | tee "$TEST_ROOT/console.log"
if ! grep -q 'STARGATE_CONSOLE_TEST_PASS: a frozen console gives its gate nothing' "$TEST_ROOT/console.log"; then
  printf 'Stargate Network dialing console test did not emit its pass marker\n' >&2
  exit 1
fi
# The 38-minute limit, shortened to 10 s, its critical phase (3 s), and the time-open output.
"$RUN" run 2000 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-overload-test" | tee "$TEST_ROOT/overload.log"
if ! grep -q 'STARGATE_OVERLOAD_TEST_PASS: time-open output, the limit, the critical phase, and the blast' "$TEST_ROOT/overload.log"; then
  printf 'Stargate Network overload test did not emit its pass marker\n' >&2
  exit 1
fi
# The kawoosh and trains: one at the entry signal is destroyed, one held beyond the zone goes through;
# then a closed far iris holds an automatic train and destroys one driven by hand.
"$RUN" run 6000 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-kawoosh-test" | tee "$TEST_ROOT/kawoosh.log"
if ! grep -q 'STARGATE_KAWOOSH_TEST_PASS: the kawoosh destroys a train at the entry signal and spares one held beyond it' "$TEST_ROOT/kawoosh.log"; then
  printf 'Stargate Network kawoosh test did not emit its pass marker\n' >&2
  exit 1
fi
# The iris: built at its fitting site, it blocks the kawoosh, holds sending, closes by circuit, kills arrivals, and outlasts its gate as a filled site.
"$RUN" run 8000 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-iris-test" | tee "$TEST_ROOT/iris.log"
if ! grep -q 'STARGATE_IRIS_TEST_PASS: building, closing, the kawoosh blocked, sending held, the circuit, IDC, arrivals, and kept sites' "$TEST_ROOT/iris.log"; then
  printf 'Stargate Network iris test did not emit its pass marker\n' >&2
  exit 1
fi
# Belts through the gate: slots set up from belts, linked while open, and the kawoosh, iris, and rails.
"$RUN" run 3000 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-belt-test" | tee "$TEST_ROOT/belt.log"
if ! grep -q 'STARGATE_BELT_TEST_PASS: slots from belts, tiers, backing up, linking, the kawoosh, the iris, mining, rails, and frost' "$TEST_ROOT/belt.log"; then
  printf 'Stargate Network belt test did not emit its pass marker\n' >&2
  exit 1
fi
# The gate run by circuits alone (PLAN.md, "Automation"): a timeout, robots kept out of the kawoosh,
# and an iris that destroys nothing.
"$RUN" run 36000 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-automation-test" | tee "$TEST_ROOT/automation.log"
if ! grep -q 'STARGATE_AUTOMATION_TEST_PASS: a circuit timeout, robots kept out of the kawoosh, an iris that destroys nothing, the primary gate by circuit, the radio, and one master' "$TEST_ROOT/automation.log"; then
  printf 'Stargate Network automation test did not emit its pass marker\n' >&2
  exit 1
fi
# Lightning: strikes near a gate go to its hidden attractor and charge its bank.
"$RUN" run 600 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-lightning-test" | tee "$TEST_ROOT/lightning.log"
if ! grep -q 'STARGATE_LIGHTNING_TEST_PASS: strikes caught beside and on the gate, no damage, the bank charged, a full bank, and removal' "$TEST_ROOT/lightning.log"; then
  printf 'Stargate Network lightning test did not emit its pass marker\n' >&2
  exit 1
fi
# The velarium chain: Velarium Processing's unlocks, unstable velarium spoiling (longer at legendary
# quality), and every recipe in its machine, the crusher on a space platform. Space Age loads Quality,
# so the marker must say the legendary checks ran.
"$RUN" run 1600 "$PACKAGE" "$ROOT_DIR/tests/mods/bte-stargate-network-velarium-test" | tee "$TEST_ROOT/velarium.log"
if ! grep -q 'STARGATE_VELARIUM_TEST_PASS: unlocks, spoiling (legendary spoiling checked), and every recipe in its machine' "$TEST_ROOT/velarium.log"; then
  printf 'Stargate Network velarium test did not emit its pass marker\n' >&2
  exit 1
fi
printf 'STARGATE_TEST_PASS: all runtime tests\n'
