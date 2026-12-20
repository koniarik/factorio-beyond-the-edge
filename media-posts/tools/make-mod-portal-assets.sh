#!/usr/bin/env bash
# Mod Portal assets: the gallery screenshots in media-posts/<mod>/mod-portal/gallery/, cut from the demo-video recordings and in-game
# screenshots in media-posts/video-demo-output/ (see ../video-workflow.md).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$HERE/../.."; SRC="$HERE/../video-demo-output"
FF=/opt/homebrew/opt/ffmpeg-full/bin/ffmpeg
SG_VIDEO="$SRC/stargate/stage1/journey.mov" # the Stargate edit before captions

# The 144x144 mod thumbnails are made by mod-thumbnails.py.

# Gallery: 1920x1080 JPEGs, named in display order.
shot() { # video-or-image seconds output
  local d="$HERE/../$3"; mkdir -p "$(dirname "$d")"
  if [[ "$2" == - ]]; then "$FF" -loglevel error -y -i "$1" -vf scale=1920:1080:flags=lanczos -q:v 2 "$d"
  else "$FF" -loglevel error -y -ss "$2" -i "$1" -frames:v 1 -vf scale=1920:1080:flags=lanczos -q:v 2 "$d"; fi
}
shot "$SG_VIDEO" 7 stargate/mod-portal/gallery/1-trains-between-planets.jpg
shot "$SG_VIDEO" 84 stargate/mod-portal/gallery/2-gleba-gate.jpg
shot "$SG_VIDEO" 115 stargate/mod-portal/gallery/3-fulgora-at-night.jpg
echo done
