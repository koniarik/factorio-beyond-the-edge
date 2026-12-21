# Factorio 2.1 Runtime Behaviour and Engine Quirks

Runtime facts found the hard way in this repository. Most are absent from the Factorio API documentation. Each item notes how it was established.

## Tick Order and Rendering

- **`on_tick` runs before entity updates:** `on_tick` executes at the start of a tick, before entity updates, and the frame is drawn afterwards. Anything the engine spawns during a tick is drawn for that frame before a script can remove it. A 10-tick handler leaves it on screen for up to ten frames (Warp Drive asteroid clearing).
- **Off-screen smoke culling:** `LuaSurface.create_trivial_smoke` creates nothing when no player can see the target position at that moment. Smoke started off screen never appears even after it would expand into view (Warp Drive activation rings, seen in game). Effects that must appear wherever the player looks use `LuaRendering` objects updated by script instead (the former Warp Drive's `shockwaves.lua`). Particles may be culled the same way, though that is untested.
- **`LuaRendering` persistence, scaling, and blending:** `LuaRendering` objects can be stored directly in `storage`. `x_scale` and `y_scale` multiply the animation prototype's own `scale`. Colours are premultiplied by alpha, and any colour channel above `1` is read as `0` to `255`. Both `animation` and `render_layer` are writable in place on an existing `LuaRenderObject`, so a drifting sprite can change prototype and layer without recreating the object (verified against `doc-html/runtime-api.json` and Warp Drive runtime tests). Sprites with `blend_mode = "additive"` cannot occlude entities beneath them regardless of `render_layer`; veiling an entity requires `blend_mode = "normal"` on a higher layer (for example `"explosion"`, which draws above `object` and `higher-object-above` while staying below `"projectile"` and `"smoke"`).

## Positional sound

Factorio's local runtime API reference limits `PlaySoundSpecification.volume_modifier` to 0 through 1. To play a louder version of an entity sound, copy its sound definition into a named sound prototype, raise the prototype volume, and play it at the desired position.

## Space Platforms and Surfaces

- **Platform asteroid spawning and clearing cost:** There is no runtime API or `defines.events` event for space platform asteroid spawning (verified against `doc-html/runtime-api.json`). During travel, asteroids spawn on a line about 72 tiles ahead of the foundation's leading edge (`platform_top - 72`, spanning roughly `platform_left - 46` to `platform_right + 47`; headless profiler on an 80×80 platform). Unfiltered `surface.count_entities_filtered({type = "asteroid", limit = 1})` and `find_entities_filtered({type = "asteroid"})` scan every chunk of the platform (about `0.08 ms/tick`), whereas restricting `find_entities_filtered` to the empty north spawn strip is about 10× faster (`0.008 ms/tick`); `platform.destroy_asteroid_chunks({})` costs about `0.5 µs/tick` unfiltered (measured with `helpers.create_profiler()`). The space background also draws faint decorative asteroids that are not entities and cannot be removed by script; do not mistake them for survivors in screenshots.
- **Lightning on space platforms:** `LuaSurface.execute_lightning` rejects space platform surfaces. Create the lightning entity directly instead (the former Warp Drive's `warp.lua`).
- **Lightning needs a generator:** `LuaSurface.execute_lightning` also fails on a surface made with `game.create_surface`, which has no planet: "does not have a lightning generator". Only a planet's surface with `lightning_properties` has one. A test that wants only its own strikes can keep Fulgora's generator and stop its storms in data, with `data.raw.planet.fulgora.lightning_properties.lightnings_per_chunk_per_tick = 0`. Established in Stargate Network's lightning test (`stargate-network/tests/mods/bte-stargate-network-lightning-test`).
- **Catching lightning by script:** there is no lightning event. A hidden `lightning-attractor` (a copy of `lightning-collector`) on no electric network still takes strikes, and its buffer holds the strike's energy times `efficiency` (`LuaEntity.energy`, 1e9 with `efficiency` 1) until the script reads and empties it. Keep it off networks with `energy_source.output_flow_limit = "0W"`: placed inside a substation's supply area with a consumer on that network, the copied collector (a `primary-output` source) gave the strike away within a tick, and the script found 0.0001 GJ left 50 ticks later. With the attractor's `resistances` copied (100 % electric), the strike harms nothing: a small electric pole (100 health) next to the struck spot stood, and was destroyed with the attractor removed. Headless probe and test.
- **Where a strike is drawn:** the bolt ends at the attractor's position plus `lightning_strike_offset`, but the strike's ground sparks (`ground_streamers`) are drawn around the attractor's own position, and are part of the `lightning` prototype, not of what it hits. To keep the sparks off a building, place the attractor beside it and point the offset at the building. The bolt is drawn below `elevated-object` sprites, so an end placed behind such a sprite is hidden by it. Established from graphics screenshots of Stargate Network's gate on Fulgora at night.
- **Telling surface kinds apart:** `surface.platform` is set only on space platforms, and `surface.planet` only on surfaces made from a planet prototype. Surfaces made with `game.create_surface` (other mods' worlds, building interiors) have neither, and the engine has no "visited" flag for any surface. Stargate counts a surface as visited when the force has charted its spawn chunk or has a gate on it (`stargate/scripts/destinations.lua`).
- **Bounded surfaces:** a surface with `map_gen_settings` width and height set (0 means unlimited) is centred on 0,0. Chunks past its edge are never charted, yet `is_chunk_generated` reports them as generated after `request_to_generate_chunks` around the area, and `find_non_colliding_position` finds nothing there. A search for uncharted chunks must clip to the map size itself (headless runtime test on a 64x64 surface).
- **No charting in headless runs:** `force.chart` on a new surface left `is_chunk_charted` false 20 ticks later in a headless runtime test. Tests that need charted chunks pass their own "charted" check instead.
- **A platform's speed is in km a tick:** `LuaSpacePlatform.speed` set to `100 / 60` each tick moved a platform along the 15,000 km Nauvis to Vulcanus route in 9,000 ticks (150 s), so 100 km/s is `100 / 60`. Headless probe, December 2026, tuning Stargate Network's velarium chunk share.
- **Flying a platform without thrusters:** with a schedule and no thrusters, a platform waits at its planet (`waiting_for_departure`) for good. Writing `space_connection` (which puts the platform at distance 0.5), then `distance` and `speed`, sends it on: the engine moves it towards the schedule's current stop, and it arrives in orbit as usual (`space_location` set, `completed_trips` counted). A `distance` of exactly 0 or 1 at speed 0 put it straight back at that end's planet; 0.001 and 0.999 work. Holding `speed` each tick keeps it steady. Headless probe, December 2026.
- **Asteroid collectors and filters:** a collector filtered to one chunk (`set_filter(1, name)`) catches only that chunk. The catch grows a little slower than the chunk's spawn chance: for Stargate Network's velarium chunk, 10 round trips gave 449 chunks on average at a share of 0.32 and 552 at 0.40. Headless probe, December 2026.
- **The velarium share (balance, Stargate Network):** the velarium chunk spawns at 0.11 times the chance of all vanilla chunks at each spawn point of the three routes from Nauvis, on top of them (the user's "around 10%", 2026-12-21). Measured with the yardstick ship of PLAN.md: a deck of 25 by 21 tiles with the hub and 4 normal asteroid collectors along its front edge, filtered to velarium chunks, held at 100 km/s by script, with larger asteroids removed as turrets would and the collectors emptied every 10 ticks. In 10 round trips it caught 153 chunks between Nauvis and Vulcanus, 169 to Gleba, and 160 to Fulgora (161 on average, 16 a round trip). At 2.57 stable velarium a chunk caught (1 chunk to 9 ore, 30% back, 4 ore to 1 crude, 10 crude to 8 stable), one gate's 477 plates take about 186 chunks, or 11.5 round trips. The probe is a scratch mod, not kept in the repository; rebuild it from this description to retune.

- **Cargo bays of a mod's own size join the hub:** an 8×8 copy of the vanilla cargo bay, built against a platform hub, joined it and added its `inventory_size_bonus` to the hub's storage (59 slots to 159 with a vanilla bay and two probe bays of 40). A 14×14 copy joined too, though placed by `create_entity`, which skips the overlap check, it may have overlapped the hub. A bay names its hub in `LuaEntity.cargo_bay_connection_owner`; one standing alone reports nil and has no inventory of its own. A platform for a headless probe comes from `force.create_space_platform({planet, starter_pack})` and `platform.apply_starter_pack()`. Established by a headless probe, December 2026, for Stargate Network's ship gate.
- **A platform rebuilds a ghost in about a second, and a held ghost waits:** with the hub stocked, a platform rebuilt a destroyed assembling machine from its ghost 64 ticks after its death. `on_post_entity_died` hands over that ghost (`event.ghost`). Cloned at once to another surface (`ghost.clone({position, surface, force})`) and the original destroyed, the platform rebuilt nothing; cloned back 90 ticks later, it was rebuilt 64 ticks after that, with its recipe and its module request (insert plan). In both cases the modules came after the building. Established by a headless probe, December 2026, for Stargate Network's kawoosh on ships.
- **`on_post_entity_died` runs inside `die()`:** a script that calls `entity.die()` gets the event, ghost included, before `die()` returns (a flag set just before the call read true in the handler, and the log line after the call came last). So a mod can tell its own kills from every other death exactly, by a mark held only for the call (headless probe, December 2026).
- **A cargo bay removed from a full hub spills:** with a hub, a vanilla bay, and an 8×8 bay chained beyond it, all 119 slots full, destroying the middle bay (`destroy({raise_destroy = true})`) cut off the far bay as well (its owner became nil) and shrank the hub to 59 slots at once. The 60 stacks that no longer fit were spilled onto the platform as item entities; the hub's trash inventory stayed empty. A player or robot mining the bay was not tried and may differ (headless probe, December 2026).

## Entities, Inventories, and Trains

- **`LuaEntity.minable` reads `true` by default:** `LuaEntity.minable` is a script-level toggle that reads `true` even for a prototype with no `minable` table. Check `entity.prototype.mineable_properties.minable` to learn whether an entity can actually be mined.
- **`LuaInventory.set_filter` on occupied slots:** Setting a filter on a slot that already holds a different item leaves the existing stack in place and makes inserters stop adding to that slot (headless test with a burner inserter).
- **Entity `tags` in script build events:** `LuaSurface.create_entity` has no `tags` parameter, and `script_raised_built` carries no `tags` field. Blueprint tags only arrive through player/robot/platform build events and `script_raised_revive` (established via `doc-html/runtime-api.json` and `graphics` probe, Warp Drive).
- **Hidden train stops still show map labels:** A train stop with `hidden = true` still receives the game's own station name on the map, so a script-drawn label beside it doubles up (seen in game, Stargate). Verify a label is missing on the entity that should carry it before drawing one.
- **Curved-approach train carriage removal shift:** When a moving train loses a carriage and Factorio makes the far end of the remaining consist its new `front_stock`, the train is drawn shifted along the track from that tick onward by up to two tiles, while `LuaEntity.position` moves smoothly. A train with a locomotive keeps one as its front; a wagon-only remainder gets the far end after a left U-turn (turning east from south), and keeps the near end after a west turn or on straight track. Speed, manual or automatic mode, uncoupling first, and cloning make no difference, and plain vanilla reproduces it (graphics-mode screenshots, Stargate; see [`stargate/docs/railway.md`](../../stargate/docs/railway.md#curved-approach-rendering-quirk)).
- **A locomotive keeps a train's front:** Uncoupling the only locomotive from moving wagons on a left-hand curve made the rear wagon `front_stock` and flipped `speed` from `0.161` to `-0.160`; on a straight track it did not flip. With a locomotive coupled at the rear (even an invisible one with `connection_distance = 0`, `joint_distance = 0.1`, and a zero-width collision box), the sign held, also when it was coupled on the same tick as the split. Headless probe, Stargate tug work.
- **Coupling changes a train's id:** LTN and Cybersyn 2 track deliveries by train id. Coupling extra stock to a train mid-delivery, before a script has handed the delivery on, made both lose it (Stargate dispatcher test suites).
- **Rolling stock created next to a train couples by itself:** `create_entity` of a locomotive one coupling length from a train's end, even on a curve (placed along the line from the end carriage's neighbour), lands on the nearest rail and joins the train without `connect_rolling_stock` (headless probe).
- **`vertical_selection_shift` is required on locomotives:** A locomotive prototype built from scratch fails to load without it, even when it is not selectable (seen at load).
- **Fluid boxes live on `LuaEntity` in 2.1:** `entity.fluidbox` errors ("LuaEntity doesn't contain key fluidbox"). Use `fluids_count`, `get_fluid(i)`, `get_fluid_filter(i)`, `get_fluid_box_pipe_connections(i)`, and `get_fluid_box_prototype(i)`. On a Cryogenic Plant, `get_fluid_box_prototype(i).production_type` did not read `"input"` for its input boxes; the connection's `flow_direction` (`"input"`, `"output"`, `"input-output"`) is reliable. A box may list several connections (Space Lab video director, headless `--benchmark` probe).
- **Inserter direction points at the pickup side:** An inserter created with `direction = west` picks up from the west and drops east (logged `drop_position` in a headless probe).
- **Pausing an inserter cleanly:** `disabled_by_script = true` stops an inserter without an alt-mode icon. A whitelist with no filters also stops it, but alt mode draws a red "no" sign on it (graphics-mode recording, Space Lab video).

## Mod Lifecycle, Isolation, and Math

- **Same-version reinstalls skip `on_configuration_changed`:** Reinstalling a mod with the same version does not fire `on_configuration_changed`. State upgrades that must reach existing saves during development run from a periodic check instead (`stargate/scripts/railway.lua`, `Railway.maintain`).
- **Cross-mod isolation and event order:** Each mod has its own `storage`, so another mod reads a mod's state only through its remote interface. Event handlers of a mod that depends on another run after the dependency's handlers for the same event.
- **Fixed-increment floating-point ratios:** Ratios built from fixed increments can land just below a step edge (`0.45 * 20 = 8.999...`). Add a small epsilon before `math.floor` when picking a step from them.

## Custom Entity Status

Found while adding Stargate Network's Dial Home Device (December 2026), from the 2.1.25 API docs (`runtime-api.json`); not yet checked in a game window:

- `LuaEntity.custom_status = {diode = defines.entity_status_diode.<green|red|yellow>, label = LocalisedString}` shows a mod's own status line in the entity's tooltip and window. The DHD sets it to show which gate it is linked to, or that it is frozen. Whether it replaces the engine's own "Frozen" status is unverified, so the DHD's label says frozen itself.
- The label is set once and does not follow later changes (a renamed gate), so the DHD refreshes it every 30 ticks.

## Scripted Atomic Blasts

Found while adding Stargate Network's 38-minute overload (December 2026), in headless runs (`tests/mods/bte-stargate-network-overload-test`):

- `surface.create_entity({name = "atomic-rocket", position = p, target = q, speed = 1})` with `p` a tile from `q` detonates on the next tick. A copy of its prototype with scaled `radius` fields works the same.
- The damage comes from the blast's wave projectiles, which spread over tens of ticks: a wooden chest 20 tiles away was still at full health 20 ticks after the detonation, and destroyed within 240. Check blast damage a few seconds later, not on the tick.

## Script-Wired Hidden Outputs

Found while adding Stargate Network's circuit output (December 2026), in headless runs (`tests/mods/bte-stargate-network-overload-test`):

- A hidden constant combinator joined to an entity by a script wire (`connect_to(target, false, defines.wire_origin.script)`) puts that entity on a circuit network: `get_circuit_network` is no longer nil, and `get_signal` on the entity reads the combinator's output with no player wire attached. Code that treats "has a network" as "a player wired it" must look at `LuaWireConnector.connections` and skip `origin == defines.wire_origin.script`.
- A constant combinator emits on every colour it is connected to, and a circuit condition sums red and green, so an output wired to both colours reads double. Wire it to one colour.

## Killing What Stands in an Area

Found while adding Stargate Network's kawoosh (December 2026), in headless runs (`tests/mods/bte-stargate-network-dialing-test`, `bte-stargate-network-kawoosh-test`):

- `LuaEntity.get_driver()` and `get_passenger()` raise "Entity is not vehicle" on anything but a vehicle; they do not return nil. Check the entity type first (cars and Spidertrons have both seats, rolling stock only a driver).
- A vehicle's `die()` throws its driver and passenger out alive. To kill the riders, kill their characters first. `get_driver()` gives a character entity for someone seated in person, but a `LuaPlayer` for someone driving by remote control: that player's `character` (if any) stands elsewhere, so leave a `LuaPlayer` rider alone. Found by a Fable review against `scripts/transfer.lua`'s crew handling, not yet probed in game.
- `LuaEntity.active` is read-only in 2.1. A test that freezes a unit's AI sets `disabled_by_script = true` instead.
- **A corpse that follows a graphics variation:** a prototype has one `corpse`, whatever variation it shows. Stargate Network's assembling gate shows its six stages as graphics variations, so its prototype has no corpse, and its `on_entity_died` handler places the stage's own corpse at `entity.position` while the entity is still valid. `create_entity` gives a new entity the `enemy` force when none is named (`doc-html/runtime-api.json`), so the corpse is made with `force = "neutral"`. The engine places no corpse of its own for a prototype without one, so each death leaves exactly one (checked in `tests/mods/bte-stargate-network-runtime-test`, December 2026).
- Killing entities raises `on_entity_died` and the mod's own removal handlers at once. Doing it from a periodic loop rather than from the middle of a state change (such as setting up a connection) keeps those handlers away from half-made state.
- **What counts as a building:** `LuaEntityPrototype.is_building` (2.1.25 runtime docs, `doc-html/runtime-api.json`) covers rails (elevated rails, supports, and ramps too), belts, pipes and pumps, poles, and also `simple-entity` (rocks, Fulgoran ruins and vaults, Vulcanus chimneys), enemy spawners and worms, markets, and the `simple-entity-with-owner` and `-with-force` types. It leaves out landmines, ghosts, tile ghosts, cliffs, trees, plants, ore, corpses, spider legs, and demolisher body segments. It goes by type alone, so other mods' hidden helper parts (energy interfaces, combinators, lamps) count too; `prototype.items_to_place_this` being empty tells them apart from a player's buildings. Found by a Fable review of the docs; the landmine, rock, and item rule are checked in `tests/mods/bte-stargate-network-dialing-test`.
- **Ghosts on death** come only with the force's `create_ghost_on_entity_death`, which the Construction Robotics technology turns on (`base/prototypes/technology.lua`). A test that expects ghosts researches it first.
- **A ghost revived while the killing still runs is killed again.** Revive or rebuild only once the area is safe.
- **Rail ghosts and signals:** a rail signal whose track ahead has been destroyed still reads open, since it guards nothing. Checking for the track itself is needed before sending a train into it.

## Constant Combinator Outputs Lag a Tick

Found while adding Stargate Network's state signals (December 2026), in a headless run: values set on a constant combinator's section reach the circuit network on the next tick. `get_signal` on the wired entity in the same tick still reads the old value, so a test reads outputs a tick after setting them.

## Held Animation Frames

Found while drawing Stargate Network's iris (December 2026), from the 2.1.25 runtime docs and the screenshot test's film:

- `rendering.draw_animation` shows frame `(tick * animation_speed + animation_offset) % frame_count`, counted from game tick 0. With `animation_speed = 0` it holds `animation_offset` as the 0-based frame whatever the tick, so a script can pick frames by state (the iris's progress) by writing `animation_offset`.
- `render_layer = "wires-above"` sorts above `elevated-higher-object` (where the gate's front veil and transitions draw) and below `explosion` (the kawoosh), so the iris covers the veil while the kawoosh would cover the iris.

## Linked Belts Across Surfaces

Probed headless in 2.1.25 (December 2026), for Stargate Network's belts through the gate:

- `LuaEntity.connect_linked_belts` links two `linked-belt` entities on different surfaces, and items flow from the input to the output across them. No error is raised, and `linked_belt_neighbour` reports the other surface's belt.
- Setting `linked_belt_type = "output"` after creating the entity flips its `direction`: one created facing north then faces south and passes nothing on to a north-facing belt beyond it. Pass the type at creation instead (`create_entity{..., type = "output"}`), which keeps the given direction. An input keeps its direction either way.
- An input facing north takes items from a north-facing belt behind it; an output facing north hands them to a north-facing belt ahead. A pair facing the wrong way leaves the feeding belt backed up, with nothing reported.
- The vanilla `linked-belt` moves at `belt_speed` 0.03125, the yellow belt's 15 items a second; a faster pair needs its own prototype.

## Items on Belts Under a Building's Floor

Seen in a graphics run of Stargate Network's belt slots (December 2026, 2.1.25):

- A belt's picture draws on `transport-belt`, but the items on it draw on `item`, well above it. A building's floor sprite on a layer between them (`floor-mechanics`, for example) hides the belt and not its items, which then seem to float over the floor.
- `floor-mechanics-under-corpse` and `floor-mechanics` are adjacent layers just below `item` (`RenderLayer` in the API docs). With the floor on the first, a script can draw the belt itself on the second (`rendering.draw_animation`), under the items.
- A belt's animation can be drawn that way from an `animation` prototype cut from its `belt_animation_set.animation_set` sheet: one row of `frame_count` frames per direction (or `frame_count / line_length` rows), in the order of the set's direction indices (north 3, south 4 by default, counted from 1). It matches the real belt at `belt_speed * animation_speed_coefficient` frames a tick.

## Making an Entity Unstoppable

Found while giving Stargate Network's gate its critical phase (December 2026, 2.1.25 runtime docs and a headless test):

- `LuaEntity.minable` is read only in 2.1: assigning it raises "LuaEntity::minable is read only". The writable flag is `minable_flag`; `minable` reports the result, together with the prototype and entity conditions.
- `destructible = false` makes `damage()` do nothing (a test struck the gate for 10^9 and it stood). The gate sets `destructible` back to true before its own `die()`; whether `die()` works on an indestructible entity was not tested.

## Heating Without a Heat Network

Probed headless on an Aquilo surface in 2.1.25 (December 2026), for Stargate Network's gate warming its belts:

- A `heat-pipe` copy with `heat_buffer.connections = {}` connects to no other heat entity, yet still heats what stands next to it. A transport belt beside it, and one diagonal to it, never froze while a script held the pipe at 60 °C. A belt with no pipe froze within 300 ticks.
- Heat does not flow from such a pipe into a normal heat pipe beside it: the normal pipe stayed at 15 °C for 1,800 ticks. So a script-held heat source of this kind cannot feed a player's heat network.
- `LuaEntity.temperature` is writable on heat pipes; setting it every tick held the pipe at its value against the belts' 10 kW draw.

## Drawing a Heated Pipe's Glow From a Script

Found while giving Stargate Network's gate its heat glow (December 2026, 2.1.25, graphics screenshots on Nauvis by day and at night, beside real heat pipes at 675 °C and 1,000 °C):

- **How the game draws it:** a heat pipe's heated picture is `apply_heat_pipe_glow` in `base/prototypes/entity/entities.lua`: the sprite tinted `heated_pipes_tint` `{0.5, 0.4, 0.3, 0.5}`, plus a copy with `draw_as_light = true` tinted `heat_glow_tint` `{1, 1, 1, 1}`. The heated sprites themselves are a pale peach (#f1b797) where the pipe faces the camera, tan orange (#d7936c) through it, and red brown (#b55034) at its edges, and only about 20 % opaque.
- **The same from a script:** a `sprite` prototype with those two layers, drawn with `rendering.draw_sprite`, gives the same look by day and the same light at night. The call's `tint` multiplies every layer's tint, so `{L, L, L, L}` fades it by heat; later, set the object's `color`.
- **`draw_sprite` takes `tint`, not `color`:** an unknown key is ignored without an error, so a sprite drawn with `color = ...` came up at full strength until a later update set the object's `color` (seen as a flash in a filmed GIF). `draw_light` does take `color`.
- **Opaque art takes the full tint:** an opaque sheet at a quarter of the tint was invisible against the pipes beside it. At the full tint it matched them. Thin details such as glyph strokes still glowed too little, and needed a second layer of their own at the full colour `{1, 1, 1, 1}`, with its own light.
- **What lies under the glow shows through:** the heated tint is half transparent, so the pipe's own copper is part of its colour. Over a building's blue-grey steel the same tint read pink beside a real pipe, by day and more at night, where the light layer lights the blend. Measured on graphics screenshots against a vanilla heat pipe at 1,000 °C beside Stargate Network's gate: `{0.5, 0.4, 0.3, 0.5}` gave 181, 136, 118 by day (the pipe 190, 133, 97) and 160, 87, 80 by night (164, 98, 70). `{0.6, 0.52, 0.25, 0.6}` gave 183, 132, 93 and 160, 84, 65. Raising only the alpha darkened it; tinting the light layer changed nothing at night.
- **Above a building's top picture:** a glow meant to cover a whole building must sit above the building's highest layer. Stargate Network draws it on `elevated-higher-object`, above its top companion on `elevated-object`.

## Drawing a Belt in Step With the Game's Belts

Found while giving Stargate Network's belt slots a conveyor of their own (December 2026, 2.1.25, the game's belt sheets and prototypes, a browser mock-up of both, and graphics screenshots of both side by side):

- **Every tier moves 32 frames a tile:** a vanilla belt advances `speed * animation_speed_coefficient` frames a tick, and every vanilla and Space Age tier has a coefficient of 32. The transport belt's 16 frames move it half a tile, the fast and express belts' 32 a tile, and turbo's 64 two tiles. An animation whose `frame_count` frames move its surface exactly one tile, drawn with `animation_speed = belt_speed * frame_count`, keeps pace with the items on any tier.
- **A belt cell is two tiles across:** a belt sheet's cells are 128 px at scale 0.5, the belt in the middle and room for curves round it. The frozen patch's cells are laid out the same way. Drawn as one tile, a belt came out at half its size beside a building's art.
- **Frames from game tick 0:** `rendering.draw_animation`'s frame is `game.tick * animation_speed + animation_offset`, counted from tick 0 (its documentation), as the game counts a belt's. A fixed `animation_offset` therefore keeps a drawn pattern in phase with the belts for good, whenever it is drawn.
- **Where the arrows are:** each tier's arrows sit at a different place in its tile, and the transport belt has one every half tile. Measured in frame 0 of each sheet's north and south rows, in pixels down the tile at 64 a tile, the arrow tips are at 30, -2, -1, and 47 going north (transport, fast, express, turbo), and 33, 65, 64, and 16 going south. A pattern lines up with one tier's arrows only, so Stargate Network draws its conveyor with a per-tier `animation_offset` (its mod-data `bte-sgn-belt-conveyor`).
- **The other way round:** `orientation = 0.5` turns a north-running belt animation half round, so it runs south with its arrows pointing south. One sheet serves both directions.

## Keeping Robots Out of an Area by Circuit

Found while proving that Stargate Network's gate can be run by circuits (December 2026, 2.1.25, headless runs of `stargate-network/tests/mods/bte-stargate-network-automation-test`):

- **A power switch does not stop robots:** with its roboport's power cut, a construction robot still set out for a new ghost. An unpowered roboport keeps sending robots out on its stored energy.
- **Keeping the materials away does:** robots set out only for ghosts whose item the network holds. A network whose storage chest is emptied by a circuit-run inserter sends nobody, and rebuilds once it is refilled.
- **An unpowered decider combinator outputs nothing.** An inserter enabled on its signal being 0 then runs all the time.
- **An inserter picks up from the side it faces:** facing west, it takes from the west and drops to the east.
- **Bulk inserters move one item a swing** until their capacity is researched. A script can set `LuaForce.bulk_inserter_capacity_bonus`.
