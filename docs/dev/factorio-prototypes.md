# Factorio 2.1 Prototypes and Data Stage

Cross-mod rules and engine traps for Factorio 2.1 `data.lua` and `data-final-fixes.lua` files. Each quirk records how it was established.

## Recipe and Item Rules

- **Recipe categories:** Recipes use `categories = {"..."}`, not the older `category` field.
- **Probabilistic products:** Use `independent_probability`, not the older `probability` field.
- **Productivity:** Set `allow_productivity = true` explicitly on production recipes intended to support productivity modules.
- **Multi-output recipe icons:** Multi-output recipes need an explicit `icon`, `icons`, or `main_product`. Keep explicit layered `icons` for multi-output recipes and use `main_product` for ordinary single-output recipes.
- **Signal panel visibility (`hide_from_signal_gui`):** When `hide_from_signal_gui` is unset, Factorio defaults it to `true` whenever a recipe's icon (or the first layer of `icons`) matches an existing item, fluid, or virtual signal. Process recipes that should appear in circuit signal pickers must set `hide_from_signal_gui = false` explicitly (established via `--dump-data` and in-game circuit signal panel verification on Space Lab).
- **Item-like prototype types:** `type = "item"` ingredients and results may refer to item-like prototype types. Yumako, Jellynut, and Bioflux are `capsule` prototypes, so prototype guards must not check only `data.raw.item`.
- **Science packs:** Science packs are `item` prototypes on this installation. Helper code checks `data.raw.item` before `data.raw.tool`.
- **Sound definitions:** Use explicit sound definitions rather than undefined globals such as `sounds.machine_open` or `sounds.machine_close`.
- **Runtime tinting:** Tinting is multiplicative. Strongly colored source sprites may not tint to the requested hue. Prefer neutral source art for colorized icons and glow masks.

## Locale, Alerts, and Freezing

- **Recycling recipe locale keys:** An auto-generated recycling recipe names its item through `entity-name.<item name>`. An item whose `place_result` has a different name still needs that key, or the recycling recipe displays "Unknown key" (found as a prototype-locale test failure).
- **Localised string parameter limit:** A localised string takes at most 20 parameters. A tooltip listing many lines must nest each line in its own sub-list (`stargate/data-final-fixes.lua`).
- **Without Space Age:** `surface_conditions` fail to load unless `feature_flags["space_travel"]` is set ("Surface conditions require space-travel"), and `heating_energy` fails unless `feature_flags["freezing"]` is set ("Freezing is disabled"). Guard them with the feature flags rather than `mods["space-age"]`. Found by `--dump-data` with Space Age switched off (`BTE_VANILLA=1`).
- **Space Age without Quality:** Space Age only recommends Quality (`"+ quality >= 2.1.0"` in its `info.json`), so players can switch Quality off and keep Space Age. `mods["space-age"]` then does not imply quality modules or their technologies; referencing them stops the game from loading ("technology with name 'quality-module-3' does not exist"). Guard them with `mods["quality"]`. Found from a player bug report and reproduced by `--dump-data` with `BTE_NO_QUALITY=1`.
- **Base game beams:** the Tesla turret beams are Space Age only. The Destroyer's `electric-beam` is the nearest base game beam, but it has `target_offset = {0, -0.5}` (it aims at a target's body), so chained segments drawn with it meet half a tile apart unless the offset is cleared (seen in game, `stargate/prototypes/entities.lua`).
- **Frozen alerts and entity types:** The frozen icon is an alert icon placed by `alert_icon_shift` and hidden by `alert_icon_scale = 0`. `icon_draw_specification` moves only alt-mode icons. Only machine types freeze: chests, accumulators, electric energy interfaces, and simple entities never freeze, even when `heating_energy` is set (headless probe on Aquilo).
- **Overridden entity flags (`no-copy-paste` and `not-selectable-in-game`):** Putting `"no-copy-paste"` or `"not-selectable-in-game"` in `flags` does nothing in the data stage because Factorio's C++ prototype loader overwrites both from `allow_copy_paste` (default `true`) and `selectable_in_game` (default `true`), even though `--dump-data` still lists the raw `flags` strings. Always set `allow_copy_paste = false` and `selectable_in_game = false` directly on the prototype (established via `prototype-api.json` and runtime `LuaEntityPrototype.has_flag` check on Stargate).

## Prototype Organization and Validation

- Keep prototype code in feature-sized files. Duplicate constants across data and runtime stages when sharing them would couple incompatible Factorio load phases.
- Validate resolved `data.raw`. Source inspection alone does not catch prototype normalization or changes from other installed mods.

### Manual `--dump-data` Inspection

For fields that `./tests/run-prototype-tests.sh` does not cover, or to check interaction with other installed mods, dump with the standalone Factorio installation:

```sh
"/Applications/factorio.app/Contents/MacOS/factorio" \
  --mod-directory "$HOME/Library/Application Support/factorio/mods" \
  --dump-data
```

Fall back to the Steam binary when needed:

```sh
"$HOME/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio" \
  --mod-directory "$HOME/Library/Application Support/factorio/mods" \
  --dump-data
```

The dump is written to `~/Library/Application Support/factorio/script-output/data-raw-dump.json`. When inspecting manually:

1. Build the changed mods with `./make.sh`.
2. Confirm the log loads each changed mod's `data.lua` (and `data-final-fixes.lua` when present) at its current version and exits without error.
3. Assert the exact resolved fields changed by the task that automated prototype tests do not cover, such as icons, module effects, productivity, fluid box details, sounds, and graphics.
4. Note any unrelated user mods loaded from the shared mod directory because they can alter resolved prototypes.

## Mod-Specific Prototype Constraints

- **Stargate:** The construction bills (Space Age and base game) are written only in `stargate/prototypes/construction.lua` (mirrored by `stargate/README.md` and `stargate/tests/prototypes.py`). `data.lua` publishes the chosen bill as the `bte-stargate-construction-bill` mod-data so other mods can replace it, and `data-final-fixes.lua` rounds every amount up to whole stacks so a delivery cannot overshoot. The gate's 14x14 footprint is offset so its centre is its position plus `(1, 1)` (`CENTER`), and every sprite shift follows the boxes. The complete body and ramp draw under the back veil and travellers; only the upper arch and front veil draw above travellers. Each lamp belongs to one neutral glow mask tinted cyan or red. Power figures live in the `bte-stargate-power` mod-data ([`stargate/docs/architecture.md`](../../stargate/docs/architecture.md), [`docs/power.md`](../power.md)).

## Sound Prototypes

Found while adding Stargate Network's dial sounds (December 2026), from the 2.1.25 prototype docs (`doc-html/prototype-api.json`):

- A `sound` prototype's `audible_distance_modifier` must lie between 0 and 1. An entity's working sound (the `Sound` type) takes any value from 0 up. Stargate 0.1 gives its `sound` prototypes 1.5, and they load without an error, but whether a value above 1 carries any further is unverified. Keep `sound` prototypes within 0 to 1.
- `LuaSurface.play_sound` cannot be stopped once started. A long sound tied to a state that can be cancelled (such as a rumble over a dial) is better cut into parts played one by one, so a cancel falls quiet within one part.
- `aggregation = {max_count = 2, remove = true, count_already_playing = true}` on a `sound` prototype caps how many copies play at once, so a sound triggered by a flickering circuit cannot pile up.

## Hidden Belt Copies

Found while adding Stargate Network's belt slots (December 2026, 2.1.25, prototype load):

- Every belt type (`transport-belt`, `underground-belt`, `splitter`, `linked-belt`, and the rest) must collide with the others. A `linked-belt` copy given an empty `collision_mask` fails to load: "collision_mask must collide with entity prototype transport-belt". Keep the copied belt's mask, and place the copy by script (`create_entity` does not check collisions) where a building would otherwise block it.
- A `linked-belt` copy can take a transport belt's `speed` and `belt_animation_set`, so it runs and looks like that tier. Its `structure` sprites accept `__core__/graphics/empty.png` (size 1) for each direction, which leaves only the belt drawn.
- Space Age gives every transport belt `heating_energy` (10 kW), and a deep copy keeps it. On Aquilo a copy placed where no heat pipe reaches, such as inside a building's footprint, freezes and stops its items. Set `heating_energy = nil` on such copies (seen in the prototype data; `space-age/base-data-updates.lua`).
- With no `heating_energy`, a copy never shows frost either. Space Age's frost for a belt is `belt_animation_set.frozen_patch` (`space-age/prototypes/entity/base-frozen-graphics.lua`): a sheet of 128 px cells, scale 0.5, `line_length` 1 and `direction_count` 20, one row per direction in the animation set's direction order (`north_index` and the rest, rows counted from 0 at `index - 1`). Its first cell in a direction's row draws as a sprite (`x = 0`, `y = (index - 1) * 128`) over the belt to show it frozen, as Stargate Network's frozen gate does over its belt slots. Drawn on the same render layer and target as the belt's animation, the one created later draws on top: the frost created after each tile's animation covered it (graphics screenshots on Aquilo).

## Wire Shadows on a Building's Posts

Found while placing Stargate Network's circuit posts (December 2026, 2.1.25, base's `combinator-pictures.lua` and graphics screenshots with wires attached):

- **Where a wire's shadow starts:** each `circuit_wire_connection_points` entry gives the wire's point and its shadow's point. The vanilla constant combinator's red terminal stands 17.5 pixels up (`util.by_pixel(-8.5, -17.5)`) and its shadow starts 15.5 pixels east and 11.5 south of it (`util.by_pixel(7, -6)`): 0.886 and 0.657 of the point's height. A shadow point put on the ground under a tall post made the wire's shadow look detached from the post; set it from the point's height in the same ratio.

## A Hidden Reactor as a Heat Store

Found while giving Stargate Network's gate heat ports (December 2026, 2.1.25, headless probes on Aquilo):

- A `reactor` prototype takes `energy_source = {type = "void"}`: it burns nothing, and adds only its `consumption` (set to 1 W) as heat. Its `heat_buffer.connections` can sit anywhere on its edge, and heat pipes connect only there, as to a nuclear reactor.
- Its `heating_radius` heats entities beside it on a planet that needs heating, as any heat source does. It also heated a building whose footprint it lay inside, so a heat source placed inside a building keeps that building warm.
- The building's `heating_energy` is drawn from that heat source's own buffer: Stargate Network's dialing console (50 kW) on a hidden reactor of 16 MJ a degree, alone, lost 0.03125 °C in 600 ticks, which is 50.0 kW. It froze with the store at 29 °C and was warm at 31 °C. The source also heats and pays for any building beside it: with an assembling machine 2 next to the console, the store lost 150 kW in all (headless probes on Aquilo, December 2026).
- So a building with a heat source of its own is not frozen by that source alone: any other heat source within reach warms it too. The console touching a warm gate, whose store has `heating_radius` 1, stayed warm with its own store at 15 °C, and so did one beside a heat pipe that was not on a port (headless probe).
- `LuaSurface.clone_area` clones hidden companions such as such a reactor, and raises `on_entity_cloned` for each. A building that places its own companion when cloned ends with two, and the cloned one is left behind when the building goes: destroy the cloned companion in the clone handler (Stargate Network's console test caught it).
- The vanilla reactor's `connection_patches_*` are a `sheet` of 12 variations, three a side in the order north, east, south, west. `heat_connection_patches_*` are a sheet with two `layers` (the glow, and its light), so cutting one variation out means cutting each layer.
- Each patch is a one-tile sprite (64 px at scale 0.5) centred on its port tile, with no shift: the pipe stub fills the tile's outer half. On a building whose own sprites sit on a floor layer, the patches draw above all of it, so art drawn as a patch cannot hide behind the building's machinery (seen in graphics screenshots of the gate). Keep patches to the vanilla ones, and build anything the pipe should meet into the building's own art. Sprites lean tall parts up the screen, so on the north edge a building's machinery can reach over the port tile, and a patch there runs across it; on the south edge the machinery stands back, leaving a gap. Stargate Network's gate gives its north ports `util.empty_sprite()` and brings its art out to the south stubs. A reactor never freezes, so its capped patch has no frozen picture. On a building that freezes, a capped patch stays dark on the frost, so the gate draws none.
- With a fuelled nuclear reactor joined to such a store by one heat pipe, the reactor and pipe warmed with it (10 MJ and 1 MJ a degree), so a warm-up time measured at the store includes them.

## Wire Points on a Building's Picture

Found while giving Stargate Network's gate its circuit posts (December 2026, 2.1.25, graphics screenshots with selection boxes drawn by `rendering.draw_rectangle` from `LuaEntity.selection_box`):

- **A wire goes to the entity under the cursor:** the one whose selection box holds the cursor, the highest `selection_priority` winning where boxes overlap. It is drawn to that entity's wire point (`circuit_wire_connection_points` for a constant combinator).
- **Posts drawn on a building need their boxes raised:** a hidden constant combinator standing for a post on top of a building has its position at the floor, while the post is drawn up to a tile higher. With the default box at the position, a click on the post's picture missed it. A selection box of `{{-0.3, -1.2}, {0.3, -0.4}}` covers the post as drawn. Give it a `selection_priority` above the building's, so a click on the post does not select the building.
- **A constant combinator outputs only onto a wire attached to it:** with no wire of a colour on it, it has no network of that colour, and `get_signal` on it reads 0 there even though its section holds the value (headless runs). A test reading such a post must wire something to it, as a player would.
- **A building can carry hidden connection points of its own:** constant combinator copies with blank `sprites`, an empty `collision_mask`, and `operable` set off by script take player wires, and script wires (`defines.wire_origin.script`) join them to the building's own connectors or to each other.
- **A building no player can wire, that script wires still reach:** set its `circuit_wire_max_distance` to 0 and keep its `circuit_connector`. In a headless probe of Stargate Network's gate, `LuaWireConnector.can_wire_reach` was false both ways from a small electric pole 1.5 tiles off its edge, and `connect_to(target, true, defines.wire_origin.player)` returned false. `connect_to(target, false, defines.wire_origin.script)` from a post still connected, and the building's control behaviour (its circuit condition) kept working through that wire. There is no event for a wire being made, so this is the way to refuse one.

## Asteroid Chunks

Found with a probe mod that copied `metallic-asteroid-chunk` three times for the velarium chunk's options (December 2026, `graphics` runs):

- **The graphics set:** an `asteroid-chunk`'s `graphics_set` holds the lights and the shading figures, and `variations` of three sprites each (`color_texture`, `normal_map`, and `roughness_map`, the last two with `premul_alpha = false`). Space Age's chunks use 50 px maps at `scale = 0.5`, `shadow_shift = {0.25, 0.25}`, and `rotation_speed = 0.0015`. How the game reads the maps is in [`generated-assets.md`](generated-assets.md#asteroid-chunk-maps-the-velarium-chunk).
- **Back lights are set after the loop:** `space-age/prototypes/entity/asteroid.lua` builds every size from one table per kind, then overrides `lights[2]` of the metallic and the oxide chunk at its end. A copy of the table's figures alone misses the chunk's own back light; copy `data.raw` instead.
- **A copy keeps the metallic debris:** `minable.mining_particle` (`metallic-asteroid-chunk-particle-medium`) and `dying_trigger_effect` come with the copy. Grey and red debris then flies off a blue chunk when a collector's arm takes it (seen in the probe's screenshots).
- **The item's name is free:** a collector caught chunks whose `minable.result` was an item of another name than the chunk, as well as one of the same name.
- **Its name is in its own locale section:** an `asteroid-chunk` reads its name from `[asteroid-chunk-name]`, not `[entity-name]`, as Space Age's locale does (`metallic-asteroid-chunk` under `[asteroid-chunk-name]`). Under `[entity-name]` alone, the velarium chunk failed the prototype locale check (`--dump-prototype-locale`). Space Age gives its chunks a description through `localised_description` instead of a section.
- **A route's chunks are spawn definitions:** each `space-connection` lists `asteroid_spawn_definitions`, one per asteroid, with `type = "asteroid-chunk"` for chunks and `spawn_points` of `distance` (0 to 1 along the route), `probability`, `speed`, and `angle_when_stopped`. Space Age's chunks of one route share their spawn distances, so a new chunk can take, at each distance, a share of the sum of their probabilities (Stargate Network's `prototypes/velarium.lua`). Read from `space-age/prototypes/planet/asteroid-spawn-definitions.lua` and `--dump-data`.

## Chemical Plant Tints and Crushers

Found while adding Stargate Network's velarium recipes (December 2026):

- **A chemical plant draws its recipe, not its fluids:** the liquid in its window and its smoke come from the recipe's `crafting_machine_tint`, not from the fluids it holds. In the vanilla plant, `primary` is the liquid, `secondary` the foam, and `tertiary` and `quaternary` the smoke (`base/prototypes/entity/entities.lua`, `apply_recipe_tint`). A plant's smoke drifts north over the building behind it. Seen in graphics screenshots of working plants beside pipes and storage tanks, whose windows do show the fluid's `base_color` and `flow_color`.
- **The crusher works in space only:** Space Age's crusher (entity `crusher`) has surface conditions, so a test crushes on a space platform. Its output holds one returned chunk at a time, since chunks stack to one, and it stops until that chunk is taken. Found in Stargate Network's velarium test, where it made 3 of 5 crafts until the test took the returned chunks each tick.
- **A recipe named apart from its product needs its own name:** with `main_product` set, the crystallization recipe (`bte-sgn-velarium-crystallization`, product `bte-sgn-velarium-crystal`) did not resolve in `--dump-prototype-locale` without a `[recipe-name]` entry, while recipes named as their products did. Found by the prototype locale check.
