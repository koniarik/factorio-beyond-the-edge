#!/usr/bin/env bash
# Regenerates every GIF in stargate-network/README.md in one run (about 10 minutes of game windows):
#
#   stargate-network/tests/films/film-all.sh [GIF...]
#
# With names (such as `dial iris belts`), only those. The dial and kawoosh come from the screenshot
# test (tests/mods/bte-stargate-network-screenshot-test), the iris from a copy of it with USE_IRIS
# set, and the rest from the scenes in this folder. Run from the repository root, outside any sandbox
# that keeps the game window from starting (docs/dev/testing-and-probes.md); needs what lib.sh says.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
DOCS="$ROOT/stargate-network/docs"
SHOT="$ROOT/stargate-network/tests/mods/bte-stargate-network-screenshot-test"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/bte-sgn-film-all.XXXXXX")"
trap 'rm -rf "${WORK:?}"' EXIT

# name, scene ticks, width, frames a second, lossiness, keep every nth frame, labels.
SCENES=(
  "belts|1700|250|20|100|1|Nauvis sends|Vulcanus receives"
  "train|2100|200|20|100|1|Nauvis sends|Vulcanus receives"
  "station|2100|200|20|100|1|Nauvis sends a train and 4 belts|Vulcanus receives"
  "dhd|800|480|20|80|1|Dialing Vulcanus with a DHD|"
  "travel|1900|250|20|90|1|Nauvis|Vulcanus"
  "overload|2000|480|20|80|1|Critical past the limit (10 s, then 6 s, in this test)|"
  "build|4000|360|25|80|1|Building a gate (timelapse)|"
  "freeze|5000|400|20|80|1|Aquilo - a frozen gate warmed through its ports|"
  "heat|900|400|20|80|1|Nauvis at night - a gate heated from cold to 1,000 °C|"
  "lightning|260|360|30|80|1|Fulgora at night - lightning charges a gate|"
)
WANTED=("$@")
# Whether GIF $1 is to be made: every one when no names were given.
wanted() { [ "${#WANTED[@]}" -eq 0 ] || [[ " ${WANTED[*]} " == *" $1 "* ]]; }

PACKAGE="$(film_package "$WORK")"

# The dial and its kawoosh: one run of the screenshot test.
if wanted dial || wanted kawoosh; then
  film_run "$PACKAGE" "$SHOT" 1700 "$WORK/shot"
  wanted dial && film_gif "$WORK/shot/film" "$DOCS/dial.gif" 240 10 100 2 "Nauvis dials" "Vulcanus receives"
  wanted kawoosh && film_gif "$WORK/shot/kawoosh" "$DOCS/kawoosh.gif" 288 30 60 1 "Nauvis dials" "Vulcanus receives"
fi
# The iris: the same test with the Nauvis gate's iris closing before the lock.
if wanted iris; then
  IRIS="$WORK/bte-stargate-network-screenshot-test"
  cp -R "$SHOT" "$IRIS"
  sed -i '' 's/^local USE_IRIS = false$/local USE_IRIS = true/' "$IRIS/control.lua"
  grep -q '^local USE_IRIS = true$' "$IRIS/control.lua" || { echo "could not set USE_IRIS" >&2; exit 1; }
  film_run "$PACKAGE" "$IRIS" 1700 "$WORK/iris"
  film_gif "$WORK/iris/kawoosh" "$DOCS/iris.gif" 288 30 60 1 "Nauvis, iris closed" "Vulcanus, no iris"
fi
for entry in "${SCENES[@]}"; do
  IFS='|' read -r name ticks width fps lossy every left right <<< "$entry"
  wanted "$name" || continue
  frames="$(film_scene "$WORK" "$PACKAGE" "$name" "$ticks")"
  film_gif "$frames" "$DOCS/$name.gif" "$width" "$fps" "$lossy" "$every" "$left" "$right"
done
