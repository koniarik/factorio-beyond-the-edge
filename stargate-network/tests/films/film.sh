#!/usr/bin/env bash
# Films one scene of stargate-network/tests/films in a game window and joins its frames into a GIF
# (stargate-network/docs/testing.md, "Filming the manual's GIFs"; film-all.sh makes every GIF):
#
#   stargate-network/tests/films/film.sh SCENE TICKS OUT.gif WIDTH FPS LOSSY "left label" ["right label"]
#
# Each scene saves n-NNNN.png frames (the Nauvis gate), and v-NNNN.png (Vulcanus) when it films both;
# with a right label the two are put side by side. Run from the repository root, outside any sandbox
# that keeps the game window from starting (docs/dev/testing-and-probes.md).
set -euo pipefail
source "$(dirname "$0")/lib.sh"
SCENE="${1:?scene}"; TICKS="${2:?ticks}"; OUT="${3:?output gif}"; WIDTH="${4:?width}"; FPS="${5:?fps}"
LOSSY="${6:?lossy}"; LEFT="${7:?left label}"; RIGHT="${8:-}"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/bte-sgn-film.XXXXXX")"
trap 'rm -rf "${WORK:?}"' EXIT
PACKAGE="$(film_package "$WORK")"
FRAMES="$(film_scene "$WORK" "$PACKAGE" "$SCENE" "$TICKS")"
film_gif "$FRAMES" "$OUT" "$WIDTH" "$FPS" "$LOSSY" 1 "$LEFT" "$RIGHT"
