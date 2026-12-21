# Testing, Probes, and Local References

Workflows for running Factorio headlessly, taking automated screenshots, replaying player saves, and inspecting local Factorio installations.

## `tests/factorio.sh`

`tests/factorio.sh` is the single entry point used by test runners and ad-hoc probes to start Factorio. Its command lines stay fixed so the Steam build asks to allow them only once.

- Mods are copied into a fixed cache directory (`~/Library/Caches/bte-factorio`) with its own config and write-data directory. Run one invocation at a time.
- Runtime runs (`./tests/factorio.sh run TICKS MOD...`) load a base save created once, so test mods run `on_init` instead of creating a new map every time. A generated helper mod stops each run after the tick limit (`"non-recoverable error ... Run stop"` at the end of the log is the normal stop).
- Prototype dumps use `./tests/factorio.sh dump ...`.
- `BTE_VANILLA=1` runs without the built-in Space Age, Quality, and Elevated Rails mods. It writes a `mod-list.json` that switches them off, and loads a base save of its own (`base-vanilla.zip`), made without them.
- `BTE_NO_QUALITY=1` keeps Space Age and Elevated Rails but switches Quality off. It only changes `mod-list.json`; `run` and `graphics` still load the Space Age base save, so use it for `dump`.
- Graphics runs (`./tests/factorio.sh graphics TICKS MOD...`) launch the base save (or a player save copied over it) in a game window so a probe mod can take screenshots with nobody at the keyboard ([`stargate/docs/testing.md`](../../stargate/docs/testing.md#seeing-what-is-drawn)).
- Every argument after the tick count is treated as a mod. A stray ZIP (such as a backup of `base.zip`) fails to load as a mod, and any mod directory must be named after its `info.json` name.

## Screenshots and Steam Build Behaviour

- `game.take_screenshot` from `on_tick` captures that tick's rendered frame. Headless runs cannot take screenshots.
- **Screenshots with the GUI:** `game.take_screenshot{show_gui = true}` lays the GUI out for the screenshot's own resolution but places a window where it sits on the real screen. A 1600 by 1000 shot of a window centred on a 3840 by 2160 game window showed only its top left corner, at the bottom right. Pass `resolution = player.display_resolution` (and pick `position` and `zoom` for the world behind it), then crop. Found photographing Stargate Network's DHD window (December 2026).
- **No faster than normal speed when filming:** a screenshot is drawn on the next frame the game renders, not on the tick that asked for it. Found speeding up Stargate Network's GIFs (December 2026). With `game.speed = 10`, 37 of the lightning scene's 76 screenshots were identical to the one before. At `game.speed = 3` one game alone gave all 76, but three games filming at once (CPU at 900 %) lost frames again: the lightning GIF had 51 of 76, the iris 92 of 111. At `game.speed = 1` all three at once gave every frame, the same counts as one game alone. Established by counting unique screenshot files (`md5`) and the GIFs' frames (`ffprobe -count_frames`). To film faster, run several games at once, each in its own `BTE_FACTORIO_HOME` (their `.lock` files would collide): `stargate-network/tests/films/film-all.sh` films its 13 GIFs three at a time in 5 minutes 11 seconds, against about 12 minutes one after another.
- When started outside Steam with a window, the Steam build asks Steam to restart it and exits, leaving a second copy running on its own, unless the working directory contains a `steam_appid.txt`. `tests/factorio.sh graphics` writes `steam_appid.txt` automatically.
- Closing the game window manually ends the run with `"Closed during loading"`.
- **Agent sandboxes:** found while taking Stargate Network's chevron screenshots (December 2026). In a sandboxed agent shell (macOS Seatbelt), a `graphics` run cannot open its window: the log shows `Connection Invalid error for service com.apple.hiservices-xpcservice`, and the game hangs instead of exiting. A `timeout` around the script stops the script but not the game. The hung game keeps `write-data/.lock`, so every later run logs `Couldn't acquire exclusive lock ... Is another instance already running?` and hangs too. Run `graphics` outside the sandbox, stop any leftover game by its process id first, and pass `BTE_FACTORIO_HOME` as an absolute path, since `$TMPDIR` differs outside the sandbox. Screenshots go to `$BTE_FACTORIO_HOME/write-data/script-output`.
- **Freeplay intro in window runs:** found while filming Stargate Network's dial (December 2026). The base save from `tests/factorio.sh` is a fresh freeplay game, so a `graphics` run plays the Space Age intro cutscene (the player's `controller_type` is `cutscene`, its position wandering), while headless `run` does not. About 750 ticks in, the cutscene ends and freeplay's intro message pauses the game: no more `on_tick`, while the window keeps rendering until its benchmark budget runs out and it quits (`automatic-quit`). A probe that needs more than about 12 s of game time calls `remote.call("freeplay", "set_skip_intro", true)` and `player.exit_cutscene()` on its first tick. Established by logging `game.tick`, `game.tick_paused`, and the controller every second.
- **Headless runs never load images or sounds:** a prototype naming a file that does not exist (say, `glyph-9.png` for `glyph-09.png`) loads in `run` and `--dump-data`, and fails only when a `graphics` run opens a window (`AtlasBuilder.cpp: File ... not found`). Found filming Stargate Network's iris (December 2026); `stargate-network/tests/prototypes.py` (`check_files`) now checks every file its prototypes name.
- **Probes on a fresh save:** a gate's shipped capacitor takes minutes to charge. A probe that films a dial should fill it through the test interface (`set_charge`) rather than wait, as `stargate-network/tests/mods/bte-stargate-network-screenshot-test` does.
- **Crop cache (`crop-cache.dat`):** Factorio's crop cache in the write-data directory keeps a sprite file's old bounds when the file changes under the same mod version. A re-rendered sheet that grew is drawn cut off at its old size, making the change look missing in game (Stargate station track, screenshots). Delete `crop-cache.dat` with the game closed after re-exporting sprites without a version bump. `tests/factorio.sh graphics` deletes it automatically before each run.

## Laying Tiles for Screenshot Scenes

- **Refined concrete turns frozen on Aquilo:** `LuaSurface.set_tiles` with `refined-concrete` on Aquilo places `frozen-refined-concrete` (logged with `get_tile`), which looks like snowy ground. Pictures meant to show Aquilo's own ground must stand outside any area a scene floored.
- **Water by name, not by layer:** `count_tiles_filtered` with `collision_mask = "water_tile"` counted no water on Aquilo's ammonia ocean (`ammoniacal-ocean`, whose mask does have `water_tile`). Filter by tile names instead, keeping only names `prototypes.tile` knows. A search for dry land along a few rays from a start point missed Aquilo's small islands; scanning `find_tiles_filtered` with `invert = true` over the area found them, and found none within 300 tiles of Aquilo's start outside the floored area.
- **Clearing a spot destroys the pictures beside it:** a scene that clears entities round a spot it found must keep that spot clear of its other cases, and skip the picture rather than fall back to a fixed position, or it destroys another case's gate.

## Space Platform and Belt Scenes for Screenshots

Found while photographing the velarium asteroid chunk options and the velarium icons (December 2026), in `graphics` runs of a probe mod, on its screenshots and its log:

- **A platform by script:** `game.forces.player.create_space_platform{name = ..., planet = "nauvis", starter_pack = "space-platform-starter-pack"}` and then `platform.apply_starter_pack()` give a surface with the hub at `{0, 0}` on the same tick. `set_tiles` with `space-platform-foundation` extends the deck. The probe's decks were joined to the hub's tiles; loose decks were not tried.
- **Chunks by script:** `platform.create_asteroid_chunks{{name = ..., position = ..., movement = {0, 0}}}` places chunks that stay where they are. The game picks each one's variation and angle. `game.take_screenshot{surface = platform.surface, ...}` draws them with no player on the platform.
- **A collector that catches:** an `asteroid-collector` facing north needs deck under its two southern rows and four rows of empty space north of it (its `tile_buildability_rules`). An `electric-energy-interface` and a substation on the deck power it. Chunks created 4 to 7 tiles in front of it were in its arms 30 ticks later.
- **A legendary collector reaches far:** it has six arms. In the first run their first trip went to rows of chunks 8 to 15 tiles away, which had been there since the first tick, and brought back 25 chunks. It then took no more, and nine chunks placed 4 to 7 tiles from it stayed. Keep other chunks well away from a collector scene (the probe moved it 50 tiles from the rows).
- **Custom chunks are caught:** a collector took chunks of new `asteroid-chunk` prototypes, both where `minable.result` was an item named as the chunk and where it was an item of another name (read from its `asteroid_collector_output` inventory).
- **`scale_with_zoom`:** `rendering.draw_text` with `scale_with_zoom = true` keeps the text the same size on the screen at every zoom, so a label is tiny in a close-up (about 15 px tall at zoom 4 with `scale = 1.2`). With `false` the text is sized in the world and grows with the zoom. Seen in screenshots at zoom 1, 2, and 4.
- **Items on a belt:** `belt.get_transport_line(1).insert_at(0.25, {name = ..., count = 1})` and line 2 at 0.75, on the tick of the screenshot, put items at chosen places on the two lanes. An item with `pictures` showed different pictures among four pieces on the same belt.
- **Icons in the world:** `rendering.draw_sprite{sprite = "item/<name>", x_scale = 0.75, y_scale = 0.75}` draws an item's 64 px icon 1.5 tiles wide. Drawn from the same list as the belt's items, a row of icons keeps the belt's order.

## Filming the Game

Found while filming the Stargate demo (`media-posts/stargate/video/`), checked frame by frame in the recordings:

- **Deterministic takes:** loading the same save with the same director mod plays out tick for tick the same, including other mods (LTN) and trains through Stargate gates. Headless `--benchmark` runs and windowed `--load-game` runs logged the same event ticks, so a headless run can plan a recording.
- **Debug FPS counter:** `show-fps` under `[debug]` in `config.ini` (`both`, `always`, `debug`, `never`) draws the counter in recordings. A second `[debug]` section makes Factorio reject the whole file ("Bad file format; ignoring").
- **GUI left in the picture:** `game_view_settings` hides the game's own GUI, but not mod buttons in `player.gui.top` and `player.gui.left` or chat messages. Set the children invisible and call `player.clear_console()` every tick.
- **Fluid wagons:** `LuaTrain.cargo_wagons` is empty for a train of fluid wagons, and emptying its cargo does nothing. Use `fluid_wagons` with `clear_fluid_inside()` and `insert_fluid()`.
- **Event ticks:** `defines.events.on_tick` `event.tick` counts from the start of the save's game, not from loading it. Count ticks in `storage` to time a script from load.
- **`require` only at load:** calling `require` inside an event handler stops the game ("Require can't be used outside of control.lua parsing"). Require every module at the top of the file.
- **One handler per event:** a second `script.on_event(defines.events.on_tick, ...)` in the same mod replaces the first without any warning. Only the last one runs.
- **Remote view frame:** a `remote` controller draws a "Remote view" title bar and border around the picture, and an opened container shows "Ghost cursor selection" in place of the character's inventory. `show_controller_gui = false` removes the bar. The camera can follow a point with `player.teleport(position)` while it stays in remote view, and opened windows stay open. Building from the cursor in remote view places only ghosts, so a director places entities with `create_entity{..., raise_built = true}`. A script-built electric pole still connects its copper wires by itself.
- **Entity tooltip panel:** the panel for the entity under the mouse came back in a recording after a Stargate cutscene, even with `show_entity_tooltip` off at the start. Set `show_entity_tooltip` and `update_entity_selection` to `false` and call `clear_selected_entity()` on every tick.
- **Overlays in GUI space:** a mod's screen element (a frame with a custom `graphical_set`) placed over another mod's window reported a valid location and `visible = true`, but never showed in a recording. Draw highlights in the video edit instead.
- **Getting out of a car:** after `car.set_driver(nil)`, the character can be left overlapping the car, and `walking_state` then does not move it. Teleport it to `find_non_colliding_position("character", ...)` beside the car first.
- **Saves for the next scene:** `game.auto_save(name)` in a windowed single-player run writes `_autosave-<name>.zip` to the user's saves folder on that tick. One take can therefore leave the starting save for the next scene. The save still holds the director's `storage`, so a director clears `storage` when it finds another clip's name there.
- **Remote view without radar:** remote view, including the locomotive window following a train, draws the map instead of the game in chunks no radar sees. `LuaForce.is_chunk_visible` finds them in a headless run. A powered radar placed by script made them visible within 15 s. On Fulgora, lightning destroys it unless `destructible = false`.
- **Cutting screen recordings:** macOS screen recordings have a variable frame rate, so a frame's number does not give its time. Cutting by frame number made a 6.5-minute edit 14 s too long, and rounding cut times to a 59.94 fps grid moved a cut one frame past a gate's surface switch. Cut by the measured timestamps (scene detection gives them), with `-ss` before `-i` and `-t`, and let the `fps` filter make the output constant. A gate jump's surface switch is a hard change inside the take (scene score above 0.1), and two takes of the same jump match from that frame on.
- **Two ffmpegs:** Homebrew's `ffmpeg-full` (`/opt/homebrew/opt/ffmpeg-full/bin/ffmpeg`, keg-only) has `drawtext`. On 2026-12-20 the plain `ffmpeg` on the `PATH` stopped starting (`dyld: Library not loaded: .../libx265.217.dylib`, abort trap 6), so scripts should prefer `ffmpeg-full` (as `stargate-network/tests/films/lib.sh` does).
- **Text in video:** the plain ffmpeg on this Mac has no `drawtext` or `subtitles` filter ("No such filter: 'drawtext'"; `ffmpeg -filters` lists neither). Burn text in as transparent PNGs drawn with Pillow and placed with `overlay=eval=frame`, whose `x` and `y` expressions animate per frame. A looped PNG input (`-loop 1 -t <s>`) shifted with `setpts=PTS-STARTPTS+<start>/TB` and faded with `fade=...:alpha=1` gives timed captions. Factorio's own fonts are in `data/core/fonts` (Titillium Web).
- **Hardware encoding on Apple Silicon:** `prores_videotoolbox` failed on this Mac ("Cannot create compression session: -12908"); `h264_videotoolbox -b:v 80M` works and is fast enough for an intermediate. `atempo` speeds up sound without changing its pitch.
- **Walking in a straight line:** steering a character each tick towards a point on a slant switches between two of the eight walking directions, and the character and camera visibly shake. Walk fixed legs in one direction each, then teleport the last fraction of a tile.
- **Sounds from other mods:** `player.mute_alert` silences alerts, but a mod's `player.print` still plays the print sound, even when `clear_console()` removes the text. Another mod's settings cannot be changed by script ("Settings can only be changed by the owning player or the mod that made the setting"); switch them off in the save.
- **Holding a train at a red signal:** a cargo wagon created on the far gate's arrival track keeps a Stargate entry signal red, so an automatic train waits there as it normally would. Destroying the wagon turns the signal green.

Found while filming the Warp Drive demo (the former Warp Drive's `video`), checked in graphics probes (`record.sh probe` screenshots) and the takes:

- **Surface list in remote view:** with every `game_view_settings` field left on, remote view shows the "Surfaces" list (planets and platforms) on the left. Hiding `show_controller_gui` removes it, with the whole remote view frame. Hiding the minimap, research info, side menu, alerts, quickbar, shortcut bar, toolbar, hotkey hints, entity tooltip, pins, map view options, and crafting queue leaves just the list, the "Remote view" bar, and the platform panel at the top right.
- **Space map:** no API opens it, and M or Tab in a platform's remote view returns to the player's own map. The list's first row, "Space map", opens it (scroll the list to the top first). It opens centred on Nauvis each time, and its view is not kept between openings. Mouse wheel zoom keeps the point under the pointer fixed, and a left-button drag pans. In the space map the list ends with "+ Add space platform", and a click there opens a dialog that then catches keyboard input. Calling `set_controller{type = remote, ...}` leaves the space map.
- **Real input:** the game takes mouse and keyboard events posted with `CGEvent` (`media-posts/tools/input.swift`) like a player's. That needs the Accessibility permission. Hover tooltips stay up until the pointer moves away. `screencapture -C` draws the pointer in the recording.
- **`player.opened` and screenshots:** setting `player.opened = entity` works for a constant combinator and for Warp Drive's own window. Its window reflects a script change to its signals (`set_slot`) while it is open. A screenshot taken from a log line lands a few frames late, so a probe that closes a window in the same step photographs it closed.
- **Clicking entities in remote view:** with `game_view_settings.update_entity_selection` off, a real click on an entity opens nothing. Turn it on, move the pointer over the entity, click, then turn it off and call `player.clear_selected_entity()`, or the selection brackets stay on the last entity. Real input can lag the game by a second, so check `player.opened` afterwards and open the window by script if the click missed.
- **Wheel over the surface list:** when the list has no scroll bar, a wheel step over it zooms the space map behind it instead.
- **Removing platforms for good:** `LuaSpacePlatform.destroy()` leaves an Undo button in the surface list. `platform.hub.die()` removes the platform with no Undo.
- **Holding a speed:** `LuaSpacePlatform.speed` is writable (tiles per tick). The demo save's thrust circuit overshoots a 55 km/s limit by over 100 km/s, so the director clamps the speed each tick. Clamping during a warp jump stopped the jump, so release it at Engage.
- **Game time against wall time:** while filming at 1920x1080 with `screencapture`, the game ran about 2% slower than real time, so marks in game seconds drifted about 6 s behind the recording over 5 minutes. The log's wall-clock prefix on each `log()` line keeps marks in step with the recording.
- **Text fields:** a click in a signal value field puts the cursor at the click, so backspaces do not clear it, and Cmd+A did not select it. Set such values by script.

### Video With Sound, 1:1 With the Game

The dial videos of December 2026 (`markup/dial-*-with-sound.mp4`, the user's requirement: 1:1 with what a player sees and hears) were filmed and mixed so:

- **Every tick at 60 fps:** a screenshot every tick at 800 by 640 and zoom 1 (32 px a tile, the game's normal zoom) kept 60 UPS; every frame differed from the one before, and two takes were byte-identical. Mux at `-framerate 60`.
- **Sounds by tick:** the mod's test remote logs each sound a gate or console plays (`record_sounds`, then `sounds`, from `storage.sound_log`). The log uses `game.tick`, which in the film was one less than the scene's own counter: convert with `s.tick - game.tick + t`, or every sound lands a frame early.
- **Set the zero tick ahead:** a scene that sets its zero on the tick of the action cannot film the frames before it.
- **Working sounds are not logged:** the gate's looping hum is an engine working sound. Log the gate's `entity.status`; it turned `working` 121 ticks after the open sound.
- **The track:** delay each sound with `adelay=delays=<tick × 800>S:all=1` (800 samples a tick at 48 kHz), mix with `amix=normalize=0`, then `apad,atrim=end_sample=<frames × 800>`. AAC onsets in the MP4 measured within about 1 to 5 ms of their ticks. Model a sound prototype's `aggregation` (at most 2 at once, the oldest cut) if sounds overlap. The track is mono, at each sound's volume, without the engine's distance falloff or panning, and the summed track clipped briefly at the lock (peak 1.12 to 1.24), which the game's mixer may not.
- **Mod state can read a tick late:** what the mod updates on its 3-tick poll showed in the scene's `on_tick` one tick after its sound; the screenshot of that tick already shows it.

## Without `/Applications/factorio.app` (Steam-Only macOS)

When only the Steam build is installed, export:

```sh
export FACTORIO_BIN="$HOME/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio"
export FACTORIO_DATA="$HOME/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data"
```

Use `FACTORIO_BIN` for every test runner and `FACTORIO_DATA` for `node render.mjs` and `tools/readme-icons.py`. `tools/readme-icons.py` rewrites some unchanged icons with different bytes; restore those with `git checkout` rather than committing them.

## Replaying a Player Save

1. Copy `~/Library/Caches/bte-factorio/base.zip` to a backup path outside the mod arguments.
2. Copy the player's save over `~/Library/Caches/bte-factorio/base.zip`.
3. Run `./tests/factorio.sh run TICKS` (or `graphics TICKS`) with the player's mod ZIPs, `mod-settings.dat`, and a probe mod directory (named after its `info.json` name) that logs or screenshots what is needed.
4. Restore the original `base.zip` afterwards, or every later test run will start from the player's save.

## Local Factorio and Mod References

- **Factorio data:** `/Applications/factorio.app/Contents/data`, or the Steam app under `~/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data`.
- **Factorio API docs:** `/Applications/factorio.app/Contents/doc-html`, matching the installed version. `doc-html/runtime-api.json` and `doc-html/prototype-api.json` provide the same documentation in searchable JSON form. Online: <https://lua-api.factorio.com/latest/>.
- **Vanilla prototype source:** `/Applications/factorio.app/Contents/data` locally, or <https://github.com/wube/factorio-data>. GUI styles live in `data/core/prototypes/style.lua` and utility sprites in `utility-sprites.lua`.
- **Space Exploration (design reference only):** Never add it as a runtime dependency. Local source root: `~/work/other/factorio-space-exploration`. The SE Growth Facility prototype is `space-exploration_0.7.57/prototypes/phase-1/entity/growth-facility.lua`, with related graphics under `space-exploration-graphics-3_0.7.3/graphics/entity/growth-facility/` and `space-exploration-graphics_0.7.6/graphics/icons/` and `graphics/technology/`.
- **Mature mods as design evidence:** Use them as evidence, not templates. Krastorio 2 supports a small composition root and paired feature and GUI modules. Space Exploration's custom dispatcher, globals, and migration framework are not justified at these mods' scale.
