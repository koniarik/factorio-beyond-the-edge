#!/usr/bin/env bash
# Shared by film.sh and film-all.sh: packaging the mod, filming a helper mod in a game window, and
# joining frames into a GIF. Sourced, not run. Needs FACTORIO_BIN and BTE_FACTORIO_HOME as for
# tests/factorio.sh, ffmpeg built with drawtext (FFMPEG; by default Homebrew's ffmpeg-full when it is
# installed, else ffmpeg), and gifsicle.
FULL_FFMPEG=/opt/homebrew/opt/ffmpeg-full/bin/ffmpeg
if [[ -z "${FFMPEG:-}" ]]; then
  if [[ -x "$FULL_FFMPEG" ]]; then FFMPEG="$FULL_FFMPEG"; else FFMPEG=ffmpeg; fi
fi
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
FILMS="$ROOT/stargate-network/tests/films"
FONT="${FILM_FONT:-/System/Library/Fonts/Supplemental/Arial Bold.ttf}"

# film_package WORK: builds the mod into WORK/mods and prints the ZIP's path.
film_package() {
  mkdir -p "$1/mods"
  FACTORIO_MODS_DIR="$1/mods" "$ROOT/make.sh" stargate-network > /dev/null
  ls "$1"/mods/bte-stargate-network_*.zip
}

# film_run PACKAGE MOD TICKS FRAMES: runs MOD for TICKS ticks in a game window and copies everything it
# wrote to script-output/sgn/ into FRAMES. Fails unless the log shows the scene finished (a line with
# SCENE_DONE, or the screenshot test's last PROBE shot).
film_run() {
  local package="$1" mod="$2" ticks="$3" frames="$4"
  local output="${BTE_FACTORIO_HOME:?}/write-data/script-output/sgn"
  rm -rf "${output:?}"
  "$ROOT/tests/factorio.sh" graphics "$ticks" "$package" "$mod" > "$frames.log" 2>&1 || true
  if ! grep -qE 'SCENE_DONE|PROBE 7-connected-dialing-day' "$frames.log"; then
    echo "$(basename "$mod") did not finish; log: $frames.log" >&2
    return 1
  fi
  mkdir -p "$frames"
  cp -R "$output/." "$frames/"
}

# film_gif DIR OUT WIDTH FPS LOSSY EVERY "left label" ["right label"]: joins DIR/n-NNNN.png (and
# DIR/v-NNNN.png beside them, with a right label) into OUT, keeping every EVERYth frame.
film_gif() {
  local dir="$1" out="$2" width="$3" fps="$4" lossy="$5" every="$6" left="$7" right="${8:-}"
  local first raw="$dir/raw.gif" file
  # The first frame's number: a scene's numbering can start above 0. A glob, not ls | grep -m1,
  # which pipefail would fail when grep stops reading early.
  for file in "$dir"/n-[0-9][0-9][0-9][0-9].png; do
    first="$(basename "$file" .png)"
    first="$((10#${first#n-}))"
    break
  done
  label() {
    echo "select='not(mod(n\\,$every))',setpts=N/$fps/TB,scale=$width:-1:flags=lanczos,drawtext=fontfile='$FONT':text='$1':x=8:y=8:fontsize=15:fontcolor=white:borderw=2"
  }
  local palette="split[x][y];[x]palettegen=max_colors=144:stats_mode=diff[p];[y][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle"
  local input=(-framerate "$fps" -start_number "$first" -i "$dir/n-%04d.png")
  if [ -n "$right" ]; then
    input+=(-framerate "$fps" -start_number "$first" -i "$dir/v-%04d.png")
    "$FFMPEG" -y -hide_banner -loglevel error "${input[@]}" \
      -filter_complex "[0]$(label "$left")[a];[1]$(label "$right")[b];[a][b]hstack,$palette" "$raw"
  else
    "$FFMPEG" -y -hide_banner -loglevel error "${input[@]}" -filter_complex "[0]$(label "$left"),$palette" "$raw"
  fi
  gifsicle -O3 --lossy="$lossy" "$raw" -o "$out"
  echo "$(du -h "$out" | cut -f1) $out"
}

# film_scene WORK PACKAGE SCENE TICKS: films one scene of tests/films and prints its frames folder.
film_scene() {
  local work="$1" package="$2" scene="$3" ticks="$4"
  local mod="$work/bte-stargate-network-film-$scene"
  rm -rf "${mod:?}"
  cp -R "$FILMS/$scene" "$mod"
  cp "$FILMS/base.lua" "$mod/base.lua"
  film_run "$package" "$mod" "$ticks" "$work/frames-$scene" || return 1
  echo "$work/frames-$scene/scene"
}
