#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODS_DIR="${FACTORIO_MODS_DIR:-$HOME/Library/Application Support/factorio/mods}"
# Installed when no mod is named. Stargate Network (stargate-network) is declared incompatible with
# Stargate, so it is only built when named: ./make.sh stargate-network
ALL_MODS=(spacelab warp-drive stargate)
KNOWN_MODS=("${ALL_MODS[@]}" stargate-network)

if [[ $# -eq 0 ]]; then
  set -- "${ALL_MODS[@]}"
fi

# Stargate and Stargate Network refuse to load together, so never install both in one call.
requested=" $* "
if [[ "$requested" == *" stargate "* && "$requested" == *" stargate-network "* ]]; then
  printf 'stargate and stargate-network are incompatible; build them in separate mods folders\n' >&2
  exit 1
fi

for mod in "$@"; do
  if [[ ! -f "$ROOT_DIR/$mod/info.json" ]]; then
    printf 'Unknown mod: %s (expected one of: %s)\n' "$mod" "${KNOWN_MODS[*]}" >&2
    exit 1
  fi
done

# A folder already holding the other mod would stop Factorio at startup until one is disabled.
if [[ "$requested" == *" stargate-network "* ]] && compgen -G "$MODS_DIR/bte-stargate_*.zip" >/dev/null; then
  printf 'Warning: %s also holds bte-stargate, which is incompatible with bte-stargate-network; disable or remove one\n' "$MODS_DIR" >&2
fi
if [[ "$requested" == *" stargate "* ]] && compgen -G "$MODS_DIR/bte-stargate-network_*.zip" >/dev/null; then
  printf 'Warning: %s also holds bte-stargate-network, which is incompatible with bte-stargate; disable or remove one\n' "$MODS_DIR" >&2
fi

python3 - "$MODS_DIR" "${@/#/$ROOT_DIR/}" <<'PY'
import json
import shutil
import sys
import tempfile
import zipfile
from pathlib import Path

mods_dir = Path(sys.argv[1]).expanduser()
# VISION.md and PLAN.md are repository planning documents (stargate/), not part of a mod.
# __pycache__ holds compiled generator scripts, which embed absolute paths.
excluded_names = {".git", ".claude", ".DS_Store", "__pycache__", "tests", "docs", "VISION.md", "PLAN.md"}
# The Mod Portal rejects archives containing executables, such as the audio generator script.
excluded_suffixes = (".zip", ".exe", ".bat", ".ps1", ".sh", ".py", ".pyc")


def ignore(_directory, names):
    return {name for name in names if name in excluded_names or name.endswith(excluded_suffixes)}


mods_dir.mkdir(parents=True, exist_ok=True)

for mod_root in map(Path, sys.argv[2:]):
    info = json.loads((mod_root / "info.json").read_text())
    mod_dir_name = f"{info['name']}_{info['version']}"
    zip_path = mods_dir / f"{mod_dir_name}.zip"

    with tempfile.TemporaryDirectory() as temp_dir:
        temp_root = Path(temp_dir)
        staged_mod = temp_root / mod_dir_name
        shutil.copytree(mod_root, staged_mod, ignore=ignore)
        if zip_path.exists():
            zip_path.unlink()

        with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as archive:
            for path in sorted(staged_mod.rglob("*")):
                if path.is_file():
                    archive.write(path, path.relative_to(temp_root))

    print(f"Installed {zip_path}")
PY
