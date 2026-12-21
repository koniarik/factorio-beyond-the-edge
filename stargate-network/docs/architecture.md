# Stargate: Architecture and grid geometry

Technical reference for the **Beyond the Edge: Stargate** entity lifecycle, `2×2` rail-grid alignment, ground and elevated render layers, collision barriers, Aquilo frost, and 3D sprite geometry. Gameplay, recipes, and power figures are in the [Stargate manual](../README.md).

## Appearance in game

What players see, kept out of the manual because the game shows it. The sections below explain how each part is drawn.

- **Building:** A recessed concrete basin. A steel and tungsten ring stands two tiles south of the center, between two support towers. Capacitor racks line the east and west walls.
- **Assembly:** Six visible stages over 60 s. The ring, support towers, machinery housings, and side capacitor banks rise inside hazard tape.
- **Finished ring:** sunk into the deck, so its opening meets the deck on one straight line and its two bottom chevrons lie below it. Seven amber chevrons show. Two steel cables run from the side pylons to sockets between the upper chevrons. The capacitor banks and console show cyan or red power lights.
- **Charging:** No effect beyond the red lamps. The gate strikes no electric arcs at any time.
- **Dialing (8 GJ over 17.5 s):** The seven chevrons light orange one by one, clockwise from the top, skipping the two bottom ones. A call-out floats above the ring at each. The receiving gate lights its chevrons in step ([Chevron lights and call-outs](#chevron-lights-and-call-outs)).
- **Veil forming:** The chevrons stay lit.
- **Night:** Each lit chevron casts a small orange light. The forming veil casts cyan light. It brightens as the ring fills, then dims slightly to the steady glow of an open gate.
- **Open gate:** A blue veil grows inward from the rim. Once it fills the ring, aqua ripples cross it for as long as the gate stays open.
- **Jump on foot:** A vortex flash at the origin gate for about 2 s. The camera then moves to the destination and plays a 1 s shimmer (see [portal-transit.md](portal-transit.md)).
- **Frozen gate:** Snow lies on the deck in drifts and caps the ring, the towers, and the machinery. A crust with icicles hangs from their upper edges and under the arch. The status lights and track markers go dark.
- **Unpowered gate:** A closed gate that no power reaches shows grey lamps and unlit chevrons.
- **Status lamps:** Cyan when ready or open, red while charging or short of power, and yellow from the start of activation until the veil settles.

## Rail-grid alignment and `(1, 1)` center offset

All three Stargate buildings (`bte-sgn-construction-site`, `bte-sgn-assembling`, and `bte-sgn-gate`) have a `14×14` footprint with `build_grid_size = 2`, the same `2×2` grid that rails use.

On a `2×2` grid, an even-width entity snaps its origin (`entity.position`) to **even** tile coordinates. Straight rails snap their centerlines to **odd** coordinates. A `14`-tile building centered on `(0, 0)` would sit half a rail cell out of alignment.

The cross-section is `4` tiles side apron, `2`-tile rail, `2`-tile center median, `2`-tile rail, and `4` tiles side apron. To put the outer edges on rail cell boundaries and both rail beds on odd coordinates, all boxes and sprite shifts are offset **one tile southeast** of `entity.position`:

- **Collision box:** `{{-5.9, -5.9}, {7.9, 7.9}}`
- **Selection box:** `{{-6.0, -6.0}, {8.0, 8.0}}`
- **True geometric center (`CENTER`):** `entity.position + (1, 1)`
- **Sprite shift:** Every exported layer shift adds `{1, 1}` (checked in `stargate-network/tests/prototypes.py`).

## Three-stage construction lifecycle

Each stage replaces the previous entity at the same position. Force, quality, and health fraction carry over (`scripts/construction.lua`, `prototypes/construction.lua`, `data-final-fixes.lua`).

1. **Construction Site (`bte-sgn-construction-site`):** A `container`. `data-final-fixes.lua` computes its slot count and item filters from resolved stack sizes and publishes them in the `bte-sgn-construction` `mod-data` prototype.
   - `11` slots: `5` Tungsten Plate, `3` Holmium Plate, `1` Superconductor, and `2` Supercapacitor.
   - `quality_affects_inventory_size = false`.
   - Containers have no partial-stack insertion limit. Exact stack multiples prevent inserter or robot overfill without slot-swapping scripts.
   - If another mod changes stack sizes unevenly, completion consumes the bill and spills any surplus beside the pad.
2. **Assembling Stargate (`bte-sgn-assembling`):** A `30`-tick check detects a complete bill and replaces the site with a non-minable `simple-entity-with-owner`.
   - It cycles `graphics_variation` `1` through `6` across `build_ticks` (`3,600` ticks, `60 s`).
   - Stage `1` reuses the Construction Site sprite, so the swap is invisible.
   - Two `LuaRendering` rectangles draw a progress bar on `entity-info-icon-above`, clear of the tall ring.
3. **Finished Stargate (`bte-sgn-gate`):** A permanent `assembling-machine` (`20,000` health, `gravity >= 0.1`, non-minable, non-deconstructable).
   - It is locked to a hidden zero-ingredient `bte-sgn-portal` recipe on a `void` energy source.
   - The machine type gives native circuit `Engage when` control (`LuaGenericOnOffControlBehavior`) and native Aquilo freezing (`heating_energy = "1MW"`).

## Ground artwork and elevated arch

The six-tile passage between the side barriers keeps ground travellers in the middle of the ring. The deck, machinery, inner walls, and ramp form one ground picture, and travellers always draw over it. Only the upper arch and the front veil draw above travellers. Every layout keeps this order during opening and shutdown.

| Companion or layer | Render layer | Anchor position | Visual role |
| --- | --- | --- | --- |
| `bte-sgn-gate` (`shadow.png`) | Ground shadow | Gate origin | External cast shadow only. The base already contains self-shadow. |
| `bte-sgn-body` | `floor-mechanics-under-corpse` | Ring plane (`CENTER + (0, 2)`) | One base per layout (plain, single, double). Double layouts share a base and add direction arrows. Three variations each: cyan, red, or frozen. Variations 13 to 16 are the unlit base of each layout, with no light layers. Variations 17 to 20 are yellow lamps while starting up. |
| `bte-sgn-top` | `elevated-object` | Ring plane (`CENTER + (0, 2)`) | Upper arc and high lamps (`glow-lights-high`), drawn above `under-elevated` Spidertron bodies, as Space Age elevated rails are. |
| `bte-sgn-veil` and `-veil-top` | `lower-object-above-shadow` and `elevated-higher-object` | Ring plane (`CENTER + (0, 2)`) | Back part of the veil under every entity, front part over all of them, each whole. Each holds its cover and its `48`-frame (`192`-tick) light, plus a steady `rendering.draw_light` while open. `15`-frame opening (plus a `1`-frame hold) and closing animations (the same frames reversed), split the same way, bridge transitions (see [The veil](#the-veil)). |
| `render_mode = "chart"` sprite | Map chart | `CENTER` | Shows `bte-sgn-map` (closed) or `bte-sgn-map-open` (active) in map view, where hidden companions are not drawn. |

- The base sheets show dark, matte lenses.
- Neutral status masks take the cyan or red power tint.
- The seven visible amber chevrons have separate `glow-locks` sheets and keep their colour during an alarm.
- Each lower mask stays clear of its layout's ramp.
- Clipping planes stop lights from appearing in both `body` and `top`.
- Frozen gates omit both sets of lights.
- Starting gates (variations 17 to 20, and `top` variation 5) tint the same lamp sheets yellow from the first discharge tick until the veil settles (`Gate.starting`).
- Unlit gates (variations 13 to 16, and `top` variation 4) reuse the base sheets without any light layer, so no extra sprites are rendered. `scripts/gate.lua` shows them while a closed, unstarted gate's capacitor is on no electric network, or while a charging gate received nothing on its last bank tick (`received == 0`; `nil` before its first tick is not judged).

## Collision barriers and portal trigger zone

Characters walk freely across the concrete basin but cannot pass through the side hardware:

- `bte-sgn-gate` omits `player` and `is_object` from its `collision_mask`. It keeps `object`, so external buildings and player rails still collide with the footprint.
- `scripts/gate.lua` places hidden, indestructible barriers that collide only on a custom `bte-sgn-barrier` layer:
  - `bte-sgn-side-block` along the east and west capacitor and tower strips beyond `|x| = 3`.
  - `bte-sgn-cabinet-block` and `bte-sgn-rack-block` on the front corners.
- `data-final-fixes.lua` adds `bte-sgn-barrier` to every ground `character`, `car`, `spider-leg`, and `unit` that already collides with `player`. Flying modded entities are not blocked.
- The **portal zone** spans `|dx| <= 3.0`, wall to wall between the side barriers, so a vehicle hugging a tower cannot slip past.
- It reaches from `1.0` tile north to `1.5` tiles south of the ring plane. The `2.5`-tile depth exceeds the distance a fast car on refined concrete covers between `3`-tick checks.
- Arrivals appear `1.9` tiles south of the ring: `dx = 0` on foot and double-track gates, and `dx = -2.5` beside the center rail on single-track gates.

## Power bank and Aquilo frost

- **Capacitor companion (`bte-sgn-capacitor`):** A footprint-wide, zero-collision `electric-energy-interface` (`secondary-input`, up to `1.25 GW` input, `0 W` output).
  - `scripts/power_bank.lua` drives it with parameters from `bte-sgn-power`: `10 GJ` capacity, `1 GW` upkeep, `1 GW` charge rate, and `200 MW` running refill. See [Power bank mechanics](../../docs/power.md).
  - A full, settled gate enters C++ direct-draw mode after `5 s` and leaves `storage.active_gates`.
  - A disengaged gate without `keep_charged` zeroes its interface and computes exponential decay analytically from `decay_from`.
- **Aquilo freezing (`heating_energy = "1MW"`):** An unheated finished gate on Aquilo freezes natively (`entity.frozen`).
  - Charging stops and the portal stays closed.
  - The gate shows one shared frosted base and a frosted upper arch, both without status lamps.
  - Station layouts add only their cropped ramp over this base. The track takes no frost at all, since vanilla rails never freeze and a frozen gate still receives trains. Its marker studs are dimmed to 30% of their light. Neither the whole frozen building nor a floor-frost companion is duplicated for tracks.
  - The finished gate's frost is Stargate Network's own (`tools/sprites/lib/sgn-frost.js`). The construction site and the five assembly stages are frosted by the same module (`sgnStage()`), so a frozen gate under construction shows the finished gate's snow, crust, and icicles. A stage hangs only the icicles of the arch it has.
  - Factorio never freezes `container` or `simple-entity-with-owner` prototypes. Construction Sites and Assembling Stargates therefore carry the finished gate's heat store over their footprint from the start (`storage.cold`, `Gate.heat_store`), on every planet: the same hidden reactor, ports, and 5 MW draw. Where entities need heating, a store below 30 °C drives the frost overlays (`bte-sgn-site-frost` and assembling variations `7–12`). Sites still accept deliveries and finish assembly.
  - The finished gate takes over the store with its heat (`Gate.adopt_heat_store`), so heat piped in during construction stays in it. `replace()` destroys a site or an assembling gate before its successor stands, so the footprint is held (`storage.cold_hold`) through each swap, or the store would go with it. Footprints saved with a thermometer drop it on their next look.

## 3D model notes

**Remnants:** three wrecks (`bte-sgn-remnants-pit`, `bte-sgn-remnants-half`, and `bte-sgn-remnants`). The plan (`prototypes/construction.lua`, `remnants`, copied into the `bte-sgn-construction` mod-data) names the wreck of each of the six pictures. The construction site's corpse is the pit. The assembling gate has no corpse of its own, since a prototype has one corpse and cannot follow its graphics variation: on `on_entity_died`, `Construction.died` places the wreck of the stage it shows (frozen pictures follow their stage). The pit and half-ring wrecks are each stage's own model wrecked by `tools/sprites/lib/sgn-wreck.js` (`models/sgn-ruin-pit.js` from the site, `sgn-ruin-half.js` from stage 3).

The construction site and stages (`construction-site`, `assembling-1..5`) are built by Stargate's `tools/sprites/lib/stargate-parts.js` with Stargate Network's own options (`models/sgn-site.js`, `sgn-stage1.js` to `sgn-stage5.js`): where the finished deck will lie, the pit is bare earth with clods and stones (`build({pit})`, `PIT`), its sides decked over from stage 3 (`assembling-3` and `assembling-4`, behind a steel edge), and the last stage has the whole deck laid and the ring sunk, as the finished gate, with its single hose and heat port boxes. Their frozen pictures have Stargate Network's frost. The construction kit's icon is Stargate's, copied unchanged. Stargate Network's finished gate comes from `models/sgn-gate.js`, Stargate's model built with the ring sunk (`build({sunk: true})`) and with its own frost in the frozen pictures (`lib/sgn-frost.js`). Its remnants (`sgn-ruin.js`), gate icon (`sgn-gate-icon.js`), map markers (`sgn-map.js`, `sgn-map-open.js`), and technology icon (`sgn-gate-technology.js`) are sunk too.  Commands are in [`docs/dev/generated-assets.md`](../../docs/dev/generated-assets.md). The Stargate emulator, [`tools/html-emulator/stargate/`](../../tools/html-emulator/stargate/index.html), previews layers and audio.

- Vertical structures lean slightly inward (`lean()`) above `y = 0`, so side faces stay readable in orthographic projection.
- Concrete basin tiles sample vanilla `refined-concrete.png` via `FACTORIO_DATA`.

### Blender final renders

- The rear concrete apron descends from the north rim to the low bed under the ring over 7.75 tiles. The grade eases to level at both ends and blends into the side decks outside the rail lanes.
- It replaced a vertical rear wall, which read as a dark stripe through the portal.
- The rail tops follow their own ramp profile. Only the supports reach down to the sloping concrete.

Blender Cycles renders the building, floor, upper arc, track, station bodies, frozen pictures, and shadows (`node render.mjs ... --blender`, `tools/sprites/blender.js` and `blender.py`). The glow layers (lamps, veil, opening, closing, passage, splash) stay WebGL.

- Both renderers use the same models, camera, and canvas, so every sheet keeps its WebGL size, crop, and shift. WebGL remains the quick draft view.
- The page records each lit pass as a scene snapshot. Blender renders the snapshots, cached in `out/<model>.blender/` until the scene or `blender.py` changes. The page then renders the model again with Blender's images in place.

The port must keep these fixes. Each one was found as an artifact in the sheets:

- Parts wholly cut by the `top` and `low` clipping planes are left out. Drawn transparent, their stacks at the capacitors exhausted Cycles' transparent bounces, which renders opaque black.
- Each part is lifted by a different fraction of a pixel, so overlapping coplanar faces (the floor curbs at its corners) do not shadow each other black.
- Transparent parts (decals, the veil) cast no shadow and emit no light, as in WebGL. Otherwise the remnants' scorch marks darken the floor twice.
- The west capacitor bank casts a short shadow from its plinth, feet, and lower ribs. Parts more than 0.9 tile above the rim, including the terminal busbars and overhead leads, stay visible but carry `noCastShadow` in both renderers. This keeps the cable silhouette off the rear slope.
- The shadow catcher leaves faint noise over the whole ground plane. Anything under 2% opacity is cleared so the shadow sheet crops.
- Output passes through three.js's ACES curve so Blender pictures match the WebGL glow layers.
- `lib/sgn-frost.js` (the finished gate, the construction site, and the stages) is rebuilt as shader nodes, node for node, from the numbers the model sends with each material. Its height map arrives as a texture read without filtering. See [Frost From a Height Map](../../docs/dev/generated-assets.md#frost-from-a-height-map).

Blender's sky dome, camera fill, and their strengths are set at the top of `blender.py`. On Stargate's gate, the inside of the ring's lower arc renders darker than in WebGL (Stargate Network's lies under the deck), because Blender shadows the ambient light that WebGL's environment adds everywhere.

## Dialing and connections

Design: [PLAN.md](../PLAN.md#dialing) and [PLAN.md](../PLAN.md#one-active-gate-per-planet). Player rules: [README.md](../README.md#dialing-and-travel). Code: `scripts/gate.lua`.

- **Settings:** the `bte-sgn-dialing` mod-data holds `chevrons` (7), `computer_chevron_ticks` (150), `dhd_chevron_ticks` (45), and `computer_cost` (0.1, how much more the computer costs than a DHD).
- **Record fields:** `target` is the planet chosen in the window. A dial in progress holds `dial_planet` and the absolute ticks `dial_start`, `dial_tick`, and `dial_until`, so a save mid-dial resumes. A connection sets `partner` on the dialing gate and `incoming` on the receiving gate, plus `connected_tick` on both. `dial_failure = {reason, planet, tick}` keeps the last failure for the window's status line.
- **Phases (`advance_activation`):** idle, dialing, forming (`veil_from`), open.
  - A gate starts a dial when it is ready (switched on, circuit condition true, not frozen), full, has a dial target (`Gate.dial_target`), the target is another planet with an address, and no gate on its own planet holds a connection.
  - While dialing, it debits `PowerBank.ACTIVATION_SHARE` (80 %) of its store evenly over the dial, by elapsed ticks. The store does not charge meanwhile (`max_draw = 0`), so it also leaks: about 15 % is left at the lock. A DHD dial draws `ACTIVATION_SHARE / (1 + computer_cost)`. Losing readiness or charge cancels the dial silently; a changed target or a connection on its own planet cancels it with a reason. `Gate.chevron` derives the chevron from the elapsed share.
  - A connected gate stays open while it is ready, charged, its target unchanged, and the receiving gate valid. Otherwise `Gate.disconnect` ends both sides at once, a train passing through or not (the cut, PLAN.md "Wormhole Rules"). `Railway.update` finds each transfer whose dialing gate's `partner` is no longer its receiving gate and calls `cut`. The arrived part is still driven out as usual. The carriage crossing the horizon (`transfer.car`, its front past the ring plane) dies with its rider. The carriages behind get their schedule back and stop (`restore_sender`). A carriage whose front has not reached the ring is not crossing, so nothing is lost then. The old closing state, which held a connection until the train was through, is gone.
  - A receiving gate only forms and shows its veil (`receiving`). It pays no upkeep, and is never red or dark.
- **Locking (`lock`):** `Gate.update` collects every gate whose dial is complete and locks them in unit number order, so the older gate wins same-tick races. A lock reaches `Gate.primary(planet)`: the lowest unit number among the planet's gates whose circuit input carries `bte-sgn-primary` above 0, else among those with a linked, unfrozen DHD, else among all its gates (any force; `rank`). It fails with `no-gate`, `busy` (a gate on the target planet holds a connection), or `home-busy`. `Gate.connect` then sets both veils forming and cancels every other dial in progress on the target planet (`incoming`).
- **Planets:** `LuaSurface.planet` names a gate's planet. Surfaces that are not planets cannot be dialed, and a gate there cannot dial (it has no address of its own).
- **The 38-minute limit:** `limit_ticks` and `warning_ticks` in `bte-sgn-dialing` (136,800 and 126,000). `advance_activation` measures a connected dialing gate's hold from `connected_tick`. Past `warning_ticks` it adds a custom alert for its force's players every 300 ticks (`LuaPlayer.add_custom_alert`). Past `limit_ticks` it sets `record.overload` (cleared by `Gate.disconnect`), and `Gate.update`, for a gate still connected, (outside `apply`, since `die()` raises events) launches `bte-sgn-overload` a tile from the gate's centre and kills the gate. `Gate.removed` then ends the connection. `bte-sgn-overload` (`prototypes/overload.lua`) is the atomic rocket with every `radius` in its action times 1.5 and every `repeat_count` above one doubled; its waves take about 40 ticks to reach 20 tiles.
- **Circuit outputs:** a hidden `bte-sgn-output` constant combinator on each gate, joined by script wires (`defines.wire_origin.script`) on both colours to the gate's **Status** post alone (see [Circuit posts and radio](#circuit-posts-and-radio)), so the outputs never mix with the gate's input. `write_outputs` sets slot 1, `bte-sgn-open-ticks`, to the ticks since `connected_tick` on both gates of a connection, and slots 2 to 7 to the state signals: `bte-sgn-kawoosh-ticks` (ticks left of the kawoosh), `bte-sgn-chevrons` (the lit chevrons), `bte-sgn-dialing`, `bte-sgn-connected`, `bte-sgn-receiving`, and `bte-sgn-train-passing` (slot 7, from `Gate.in_rail_transfer`; a gate is polled while one passes). It writes only slots whose value changed (`shown_outputs`), at the end of every `apply`, and `Gate.disconnect` and `release_shown` write too, since a gate going idle is not polled afterwards. `Gate.rebuild` clears `shown_outputs`, so every slot is rewritten. A combinator's new values reach the circuit network a tick later. The script wire puts every gate on a red network, so `Gate.wired` counts only connections whose origin is not `script`. The gate also reads its own output on its input; `Gate.dial_target` ignores the signal. The output is a gate companion (`COMPANIONS` in `control.lua`), so a cloned copy is destroyed and the clone makes its own.
- **Circuit dialing (`Gate.dial_target`):** `LuaEntity.get_signals` reads both wires. The strongest positive `space-location` signal of a planet with an address wins, ties by name. Otherwise glyph signals valued 1 to 6 are matched against the address table (`Addresses.from_coordinates`).
- **Travel (`entering`):** the scan reaches `SIDE_MARGIN` (4) tiles beyond the portal on both sides. `record.sides` remembers, per traveller, which side of the ring plane it was last seen on (true for the front). A traveller in the portal counts as entering from the front only if it last stood in front, or, seen for the first time inside the portal, if it stands in front of the plane. So one coming through the back passes through without travelling, even a traveller fast enough to cross the portal's back half between scans. A dialing gate hands entrants to `scripts/transfer.lua`. A receiving gate destroys them (`destroy_entering`), except travellers it delivered within `ARRIVAL_GUARD_TICKS` (180): `scripts/transfer.lua` calls `Gate.protect` as each traveller comes out, so one placed in the portal by a crowded apron, or a Spidertron whose body settles back into the ring, survives.
- **Display:** the veil, light, map icon, and opening and closing animations follow `open or receiving`. `apply` remembers what it last showed (`visible_shown`), because `Gate.connect` sets `veil_from` before the gates are refreshed and the opening must still play.
- **Test links:** the runtime tests' remote `pair(a, b)` sets `test_partner`. The gate then dials that gate directly (`Gate.TEST_LINK`), skipping the planet rules, and its connection cancels no other dials. Only the test interface sets it.

## Dial Home Device

Code: `scripts/dhd.lua` (links, the keypad window, and the heat store), `scripts/console_lights.lua` (lights and heat glow), `prototypes/dhd.lua`. The player-facing name is the dialing console; the code keeps `dhd`. Player rules: [README.md](../README.md#dialing-console).

- **Prototype:** a 2x2 `assembling-machine` on a void energy source with a hidden no-op recipe (`bte-sgn-dhd-idle`), kept `disabled_by_script`, because only machine types freeze on Aquilo. `heating_energy` is 50 kW. Its art is the drum (`tools/sprites/models/sgn-dhd-drum.js`), with a frozen picture as `frozen_patch`. Its icon (`graphics/icons/dialing-console.png`, `models/sgn-dhd-icon.js`) is the drum with its lenses lit; the console, its item, its idle recipe, its heat store, and its remnants use it. Destroyed, it leaves `bte-sgn-dhd-remnants` (`models/sgn-dhd-ruin.js`), a corpse of 2 by 2 tiles on the remnants layer, with vanilla `accumulator-remnants`' lifetime fields.
- **Heat store:** `bte-sgn-dhd-heat-store`, a hidden reactor over the footprint (`entry.heat_store`, placed by `Dhd.register` and for older saves by `Dhd.update`, removed with the console), with a port in each side, 16 MJ a degree, and `heating_radius` 1. A heat source inside a building heats it (docs/dev/factorio-prototypes.md), so the store keeps the console's own 50 kW of heating supplied while warm, and the game freezes the console when it is not. Nothing scripts the freezing, so any other heat source beside the console warms it too: a warm gate's store (its own `heating_radius` 1) or a heat pipe off its ports. A console touching its warm gate never freezes (accepted on 2026-12-21).
- **Lights (`scripts/console_lights.lua`):** one glow sprite per key (`bte-sgn-dhd-key-n`, glyph n's key), per rim lens (`bte-sgn-dhd-chevron-k`, in the gate's chevron order), the centre lens, and the lamps. Gate's `show_chevrons` calls `ConsoleLights.show(record, lit)` on every update of the chevrons, so a console that freezes, thaws, or is built or relinked mid-connection catches up; it draws only what changed. The keys and centre lens are drawn while the gate has a dial target (`record.dial_planet`). `clear_chevrons` and `remove_companions` clear them (`record.console_lights`, the drawings), so a removed gate leaves none on its console. A frozen console stays dark. The heat glow (`bte-sgn-dhd-heat` and `bte-sgn-dhd-heat-glyphs`) follows the store's temperature from 350 °C, as the gate's does, every `Dhd.update` (`entry.glow_fx`).
- **Links:** `storage.dhds[DHD unit number] = {entity, gate}`, and `record.dhd` on the gate. A DHD links on build to the nearest gate of its force on its surface within 6 tiles of the gate's 14x14 footprint that has no DHD, ties by unit number. A removed DHD frees its gate, and the nearest unlinked DHD then takes it (`relink_near`). A removed gate sends its DHD looking for another gate, skipping the dying one. `Dhd.rebuild` (init and configuration change) adopts DHDs and drops stale links. `LuaEntity.custom_status` shows the link, or that the DHD is frozen. Every 30 ticks `Dhd.update` drops DHDs removed without an event, links unlinked ones (a gate freed, built, or changed force), and refreshes every status (renamed gates, freezing). A cloned DHD registers as new (`on_entity_cloned`). The window closes on a surface change or controller change (cutscenes clear `player.opened` without `on_gui_closed`), and when its DHD is gone; its `layout_version` tag rebuilds a window saved open.
- **Gate side (`scripts/gate.lua`):** the gate reads the link from `storage.dhds` itself (`dhd_of`), since `scripts/dhd.lua` requires the gate module. `Gate.primary` prefers the oldest gate with a linked, unfrozen DHD. A gate with a linked, unfrozen DHD (`dials_with_dhd`) checks the target's primary gate and busy state before starting, failing with `dhd-no-gate` or `dhd-busy` at no cost. It then dials at `dhd_chevron_ticks` and draws `ACTIVATION_SHARE / (1 + computer_cost)`. `record.dial_dhd` remembers which kind of dial is running.
- **Window:** `bte_sgn_dhd_window`, in the game's usual layout. A frozen console's keypad dials nothing: `Dhd.press_dome` returns `keypad-frozen` (silently), and `Dhd.on_click` refuses glyph keys, the address book, and Disengage (Close and Clear still work). The top line shows the freezing before any call-out. A subheader holds the top line: the call-out while one floats (`Dhd.callout_text`), otherwise the gate's status and lamp from `Gui.status`. Below are the linked gate, the planet's address (`Addresses.rich_text`, with the gate window's tooltip), and the destination. Six slots show the entered glyphs (`storage.dhd_entered[player index]`), then the point of origin. The 32 glyph keys sit beside the address book. Each book entry is a `list_box_item` button holding the planet's `space-location` sprite, its name, and the address that dials it from here, in children that each ignore the mouse, so the button takes the click. The DHD's own planet comes first, with its own address, disabled. The planet comes from the DHD's surface, so an unlinked DHD shows it too. The footer is a `dialog_buttons_horizontal_flow` with Clear and Disengage on the left and the Dial button (the dome) on the right. The window's tags hold its `layout_version`, its gate (0 for none), and how many planets the force knows. A change in any rebuilds it, keeping the entered glyphs and the window's position. `Dhd.press_dome` turns the entered coordinates into a planet (`Addresses.from_coordinates`) and sets the gate's destination.

## Addresses

Design: [PLAN.md](../PLAN.md#addresses). Player rules: [README.md](../README.md#addresses).

- **Glyphs (`prototypes/glyphs.lua`):** generated by `graphics/glyphs/generate.py lua` from the script specification (`stargate-network/docs/fulgoran-language.md`). It holds the 32 coordinate glyphs in script order, the five hand-picked Space Age addresses and points of origin, and the pool of 20 origin glyphs for other planets. The pool leaves out characters that read as Latin or Greek letters, digits, or punctuation, characters that look like one of the coordinate glyphs, and U+2D63 (the emblem of the Amazigh flag). Removing a pool entry changes the origins of mod planets, so the pool should stay fixed once published.
- **Signals (`prototypes/signals.lua`):** `bte-sgn-glyph-01` to `bte-sgn-glyph-32` in the `bte-sgn-glyphs` subgroup. `data-final-fixes.lua` adds `bte-sgn-origin-<planet>` for every planet in the `bte-sgn-origins` subgroup, once every mod's planets exist.
- **Address table (`prototypes/addresses.lua`):** built in `data-final-fixes.lua` from `data.raw.planet` and published as the `bte-sgn-addresses` mod-data: `planets[name] = {coordinates, origin, origin_signal}`.
  - Space Age planets take the fixed entries. Their addresses stay reserved even if a planet is missing.
  - Other planets go in name order, compared byte by byte (Lua's `<` on strings may follow the C library's collation).
  - A planet added after this mod's `data-final-fixes.lua` runs (by a mod whose final fixes load later) gets no address and no origin signal. Its gates show "None". Six different coordinates come from xorshift32 draws seeded with FNV-1a of `"<name>#<attempt>"`; a taken address is drawn again with the next attempt.
  - The origin is FNV-1a of `"<name>#origin"` modulo the pool, moving on to the next free glyph. Past the pool's size, later planets share origins.
  - Factorio's Lua numbers are doubles, so the FNV multiply is split into `bit32.lshift(h, 24) + h * 403`, which stays exact below 2^53.
  - `tests/prototypes.py` repeats the hash in Python and compares every planet, including three from `tests/mods/bte-stargate-network-planet-test`.
- **Runtime (`scripts/addresses.lua`):** reads the table through `prototypes.mod_data`. `LuaSurface.planet` maps a surface to its planet, so platforms and other surfaces have none. `storage.address_book[force index][planet] = true` is filled from `LuaPlayer.physical_surface` on `on_player_created`, `on_player_changed_surface`, `on_player_changed_force`, and `on_player_controller_changed`, and on gate builds. `LuaPlayer.surface` follows remote view, so it would add planets only looked at on the map. On init and configuration change the books are rebuilt from players, gates, and planets whose landing chunk the force has charted (the visited rule of Stargate 0.1's random jumps), and planets whose mod was removed are dropped. `on_forces_merging` merges the books.
- **Window:** the address row shows the glyphs as `[virtual-signal=...]` rich text, with each glyph's keyword in the tooltip. `LAYOUT_VERSION` is 4 (3 added the address row, 4 the destination), so open windows are rebuilt.

## The veil

Stargate's original portal sheets sat six sprite pixels (6/64 tile) too far north against the remodeled emitter, and were drawn that much lower (`VEIL_DY`). Stargate Network renders its veil sheets and effects with the body from one model, so `VEIL_DY` is 0; only the iris keeps the six pixels (`IRIS_DY`), since its painter was fitted to the ring as drawn with them. The sunk veil is cut straight along the deck (`disc()` in the model). The physical portal plane and rails do not move.

The open portal is a cover (a deep teal disc with normal blending) under its additive light. Both sit at the front of the ring's core, just behind the lamp circle on its front face (`VEIL_Z`, `veil()`, and `veilDepth()` in `tools/sprites/lib/stargate-parts.js`). In the ring's middle plane, the 50° camera showed the veil a third of a tile above the lamps.

The game draws the veil twice, each time whole:

- **Back part** (`cover-veil-back`, `glow-veil-back`): a companion under every entity but over the track and floor. Its cover is at 50 %.
- **Front part** (`-front`): a companion over every entity. Its cover is clear over the bottom 10 % of the disc and opaque from 90 % of the way up (`veilFront()`). On the sunk gate the disc is cut at the deck, 13 % of the way up, so the front cover starts at the deck line.
- The light is split between the parts in the same proportion. Where nothing stands between them, they add up to one veil.

The camera makes this work without sorting:

- From 50°, a point at height `h` above the deck on the veil lies on the line of sight to the ground `h / tan 50°` tiles behind it.
- Anything behind the ring, track included, shows higher up the veil and fades into the portal under the front part.
- Anything in front of the ring overlaps only the thin bottom of the gradient. A carriage roof at the ring is veiled a little, a Spidertron body there more.
- An earlier design split the veil at the ring's centre into a lower half sorted with entities and an upper half over Spidertrons. That was harmless for light only. With a cover, it cut trains in front of the veil in two, swallowed a wagon once its centre passed the ring, and left a seam where the halves met.
- The splash and passage draw on `explosion`, over the front part, which would otherwise dim them.
- The base is always below the back veil, so its inner walls show through without a separate inner-wall sprite.
- Closing fades the veil over the same base. Restoring a whole wall above the collapse on its first tick used to cause a flash.

**The light** (`glow-veil`) is additive: fine ripples from every direction, lit from a core in the middle.

- 28 wave trains with directions spread by the golden angle, so none dominates. A few broad trains always read as a grid.
- A slow drifting warp, and six surges. Each surge is a slightly bigger swell that rises in a new place and fades before revealing where it began.
- Every term repeats a whole number of times per loop.
- The glints face the core, so they form loose rings around it, brightest and densest in the middle. No extra glow is added.

The opening (`bte-sgn-opening`) has 15 half-resolution baked cover and glow frames over 120 ticks, plus a 1-frame hold. It gathers the veil in from the rim behind one soft, uneven wave front that sweeps round as the surface turns, closes over the middle with a pulse, and settles. The closing (`bte-sgn-closing`, 72 ticks) plays the same 15 frames in reverse via `frame_sequence`.

`scripts/gate.lua` runs startup from two saved deadlines:

1. A full capacitor dials for seven chevrons ([Dialing and connections](#dialing-and-connections)). A switch, circuit, or freeze can cancel startup.
2. The last debit tick prevents a GUI refresh or save reload from spending the same energy twice.
3. The veil forms for 120 ticks.
4. Only the handoff to the stable veil sets `record.open`, releases the departure signal when the exit is clear, and starts scanning for travellers.

The gate strikes no electric arcs. Stargate's `charge_arcs.lua` (charging strikes, the dial triangles, and the forming star), its beam `bte-sgn-charge-arc`, and its zap sound are removed. The chevron tips it projected live on in `scripts/chevron_tips.lua`.

The veil owns a separate cyan light. Its intensity rises smoothly to 0.70 at tick 96 of formation and returns to the steady 0.55 at tick 120. The settled gate keeps that light.

## Turning ring

Design: [PLAN.md](../PLAN.md#dial-sequence-sound-and-call-outs). Code: `scripts/ring.lua`, `prototypes/track.lua`, and the art in `tools/sprites/lib/sgn-track.js` and `models/sgn-gate.js`.

- **Track:** the ring's recessed channel is a track of 33 tiles: glyph `k` on tile `k - 1`, and Nauvis's point of origin on the last, on every planet's gate (one per planet was more detail than wanted). It has 66 frames a turn, two a tile, anticlockwise as the frame rises; frame 0 is the gate's rest, the origin's tile at the top. The gate's own pictures leave it out, except the frozen ones (at rest, frosted). The construction stages show it at rest.
- **Pictures:** `bte-sgn-track` and `bte-sgn-track-top`, split at the ring's centre line as the body and its top companion are, drawn on `lower-object` (above the body, on `floor-mechanics-under-corpse`, below travellers) and `elevated-higher-object` (above the top companion). On the companions' own layers they were covered, since those layers sort by position. Whatever stands in front (the chevrons, the hoses) is cut out of them. The band fills 8 % of each frame, so each is exported in 32-pixel pieces (`tools/sprites/render.js` `pieceSheet`): a sheet and an animation layer a rectangle. That cut the four whole-frame layers from about 183 MB to 76 MB.
- **Turning:** `Ring.update` runs in the gate's display update (`apply`), and every tick while a gate dials (`Gate.turn_rings`): at a 3-tick update a DHD chevron's move jumped up to 9 frames. For chevron `k` the track turns its glyph to the top over the first 80 % of that chevron's time (smoothstep), then holds while the chevron locks. Odd chevrons turn anticlockwise and even ones clockwise; a move under 6 frames goes a whole turn further. A dial that locks leaves the track at rest; one cancelled leaves it where it stopped. A frozen gate draws none of it and returns the track to rest. Frames are set with `animation_offset` on animations drawn at `animation_speed = 0`, as the iris is stepped.
- **Glow:** `bte-sgn-track-heat` (the glyphs alone, untinted, with a light copy) at the heat glow's strength (`Ring.glow`, called from `show_glow`), on `elevated-higher-object`.

## Chevron lights and call-outs

`show_chevrons` in `scripts/gate.lua` runs at the end of every gate update (`apply`):

- **Order:** `CHEVRON_TIPS = {0, 8, 7, 6, 3, 2, 1}` maps chevrons 1 to 7 to the tips of `scripts/chevron_tips.lua`, which run counterclockwise from the top. Clockwise from the top is therefore 0, 8, 7, and so on, skipping tips 4 and 5. Double track hides those two, and chevrons 8 and 9 are reserved for them.
- **How many are lit:** `chevrons_shown` gives the count from the dial's elapsed share, `floor(elapsed * 7 / dial_ticks)`, so the count is the number of chevrons already encoded. A connected gate (`partner` or `incoming`) shows all seven; any other gate shows none.
- **Lights:** `record.chevron_lights` holds one `{sprite, light}` pair per lit chevron: the additive `bte-sgn-chevron-glow` sprite (`draw_as_glow`, so it shows by day) and a small orange `draw_light`. A count below the stored one clears them all and starts over. `remove_companions` destroys them with the gate.
- **Call-outs:** each newly lit chevron of the gate's own dial calls `callout`. The lock (`lock`) adds "Chevron seven locked"; a failed lock shows "Chevron seven will not lock". `callout` keeps one `rendering.draw_text` per gate (`record.callout`, 100 ticks), replacing the last. The texts live in the `bte-sgn-callout` locale section. `Gate.callout_text` reads the live text back off that object (nil once its `time_to_live` ends or it is destroyed), so no copy is kept in `storage`. The DHD window shows it on its top line (`Dhd.callout_text`), refreshed every 30 ticks with the window: a DHD chevron lasts 45 ticks and its call-out 100, so every one shows, up to 29 ticks late.
- **Receiving gate:** at dial start the dialing gate looks up the gate it would reach (`Gate.primary`, or the test partner), and if that gate is free it sets `shown.incoming_dial` and its own `dial_target_id`. The shown gate is then polled (`Gate.update` includes `incoming_dial`) and mirrors the dial's count, floating "Incoming wormhole" at its first chevron. The link is display only: `lock` picks the primary gate afresh. `cancel_dial` and `Gate.connect` clear it, and `chevrons_shown` drops a link whose dial ended or now points elsewhere.

`graphics/chevrons/generate.py` draws the glow (64 px, standard library only).

Two rules keep the handoff to the open veil smooth:

- The opening's surface runs at the loop's pace and ends one frame before the loop's first frame.
- Entity animations run on the game tick, so each veil companion has one variation per frame, each starting the loop at a different frame. `show_veil` picks the variation for its first frame on the tick it places the companion and stops the opening there, so the two never draw together.

The Stargate emulator (`tools/html-emulator/stargate/`, `?out=blender` for the Blender renders) plays the open veil, opening, and closing as the game does. It shows Stargate's gate, with the open trench, and its audio.

## Dial sounds

`resources/audio/generate.py` makes every dial sound from noise, oscillators, and filters, and the voice with Piper's John voice ([generated assets](../../docs/dev/generated-assets.md)). `play` in `scripts/gate.lua` plays them at the centre of the ring; `chevron_effects` decides which:

| Moment | Dialing gate | Gate being dialed |
| --- | --- | --- |
| Dial start | `dial-spin-short` (DHD) or `dial-spin-long` (dialing computer) | |
| Chevrons 1 to 6 | `dial-chevron`, `voice-encoded-N` (dialing computer only), and the spin again | `dial-chevron` |
| Chevron 1 | | `dial-incoming` and `voice-incoming` |
| Chevrons 4 to 6 | One part of the rumble each: `dial-rumble-short-N` or `dial-rumble-long-N`, N 1 to 3 | |
| Lock (`Gate.chevron_locked`) | `dial-lock` and `voice-locked-7` | `dial-lock`, when its seventh lights with the connection |
| Failed lock | `dial-fail` and `voice-will-not-lock` | |

- **Ring spin:** a heavy ratchet, the ring's steel teeth knocking past a pawl up to 22 times a second. Each knock rings the lower bending modes of a 6 m steel ring (181 to 920 Hz, `RING_MODES`), with nothing above 1 kHz. It was picked by ear from six metallic candidates, after three noise grinds (a geared grind, a smooth grind over a motor hum, and a stone grind with roller thuds) all sounded wrong.
- **Lengths:** a spin lasts most of one shipped chevron (0.6 s of 0.75 s with a DHD, 2.2 s of 2.5 s with the computer), and each of the rumble's three parts one chevron (a rise of 2.3 s in all, or 7.6 s). The rumble comes in parts because a sound already playing cannot be stopped: a cancelled dial falls quiet within a chevron. They are fixed files, so a test or tuning change to the chevron ticks in mod data leaves them as they are.
- **Voice delay:** each line starts after 0.3 s of silence, clear of the chevron's clunk. The longest chevron line then lasts about 2.1 s, under the computer's 2.5 s chevron.
- **Voice on a DHD dial:** the lines take 1.5 to 2.0 s, longer than a DHD chevron, so a DHD dial does not speak its chevrons, only "Chevron seven locked". The shows call out only from the dialing computer. The far gate's "Incoming wormhole" is spoken on both kinds of dial.
- **One step only:** effects play only when a gate lights exactly one more chevron than before. A gate whose lights are rebuilt, or that jumps to seven on connecting without a display link, stays quiet.
- **Seventh on the far side:** `chevrons_shown` caps a gate being dialed at six, so its seventh lights, and locks, only with the connection. A failed lock never sounds there.
- **Reach:** the voice has `audible_distance_modifier` 0.6, so only players near the gate hear it; the machinery has 1, the most a sound prototype allows. The spins, the chevron clunk, and the rumble's first part have `aggregation = {max_count = 2, remove = true}`, so a circuit that flickers a dial on and off cannot pile them up. The DHD's `dhd-key` and `dhd-dome` play at the DHD (`scripts/dhd.lua`).

## Kawoosh

The kawoosh is the unstable vortex at the lock (PLAN.md, "Wormhole Rules"). Its reach and length are in the `bte-sgn-dialing` mod data: `kawoosh_reach` (12 tiles) and `kawoosh_ticks` (90).

- **When:** `Gate.connect` sets `kawoosh_from` and `kawoosh_until` on both gates (the lock tick plus `kawoosh_ticks`, at most `VEIL_FORM_TICKS - 1`), unless the reach is 0. `Gate.update` polls a gate with `kawoosh_until` set and calls `kawoosh` until that tick. Both gates strike in the same update, or the far gate at the next. `Gate.disconnect` stops both at once (`stop_kawoosh`, picture included). The kawoosh always ends before the veils form, so it can never meet a traveller; `tests/prototypes.py` checks `kawoosh_ticks` below 120. Striking from the loop, not from `Gate.connect`, keeps the death events it raises out of a half-made connection.
- **Where:** `kawoosh_area` spans the portal's width (`cx` plus or minus `PORTAL_HALF_WIDTH`) from the ring plane (`cy + RING_Z`) south. Its length is `kawoosh_reach` times `kawoosh_extent`, the jet's length as the animation draws it: out in the first 0.4 of the time (eased, `1 - (1 - x) ^ 1.7`), held to 0.62, then drawn back. The zone is a box search, so a vehicle partly in the strip counts.
- **What:** `KAWOOSH_VICTIMS` are characters, cars, Spidertrons, units, spider units, segmented units, rolling stock, items on the ground, and robots, and `kawoosh` adds the buildings `doomed_building` picks: those placed from an item, landmines (not buildings to the engine), and rocks, ruins, nests, and worms (`WILD_BUILDINGS`) that the map generator places, having an `autoplace_specification`. Other mods' hidden parts have no item and no autoplace, and are spared, as are entities that are not destructible. Moving things die first and buildings second, so no carriage is left behind by its rail. Ghosts, corpses (a dead engineer's inventory), ore, trees, and cliffs are left. With Construction Robotics, `die()` leaves ghosts. `kill_one` kills a vehicle's seated characters first, since a dying vehicle would only throw them out (`get_driver` raises on anything but a vehicle, hence `KAWOOSH_SEATS`). A `LuaPlayer` driving by remote is left alone. `kawoosh_kill` takes a carriage's whole train, so no wrecked half blocks the lane. A demolisher's head (`segmented-unit`) takes the whole animal; its body segments are not searched. It then calls `die()`, or `destroy()` for an item on the ground. The hidden `bte-sgn-*` entities, such as the tug, are skipped.
- **Trains:** the built-in entry signal stands 6.5 tiles south of the centre, inside the zone, so a train waiting there dies at the lock, and the player's rails in the zone are destroyed. The entry signal turns green only once the veil has formed (120 ticks, after the 90-tick kawoosh), so a train held by a chain signal past the zone goes through once its rails are rebuilt, recovering from `no_path` by itself (`tests/mods/bte-stargate-network-kawoosh-test`). The receiving gate's exit rails die in its kawoosh too, so `exit_track` in `scripts/railway.lua` keeps the dialing gate's entry signal red until the track out of the receiving gate is whole: walking the rails south from its own arrival rail (`LuaRailEnd.move_natural`), unbroken to `kawoosh_reach - 4` tiles past `EDGE` (or for 12 rails, if it turns aside first). `Railway.check` keeps the result on the dialing gate as `exit_missing`, for its status line (`status-open-no-exit`). Without it, a train sent into missing track would be wrecked.
- **Picture:** `show_kawoosh` draws the `bte-sgn-kawoosh` animation (36 frames, additive, `explosion` layer, at `36 / kawoosh_ticks` frames a tick, so 2.5 ticks a frame) over each gate, and a cyan light over its zone for the same ticks. `tools/sprites/models/sgn-kawoosh.js` paints the sheet on the CPU ([generated assets](../../docs/dev/generated-assets.md)); its jet reaches about 11.9 tiles south of the ring plane, matching the zone. It takes 0.6 s to reach full length (0.3 s looked too sudden in game), hangs, and collapses back by 1.5 s, as the opening sound's slurp back does.
- **Sound:** the gate's opening sound, `stargate-open`, is the kawoosh: water hammer on the ring, a jet, a pulsing cavity and bubbles, then a slurp back and the puddle. It replaces Stargate's film-derived opening, and was picked by ear from six candidates designed from scratch.
- **Tests:** the main runtime suite sets `kawoosh_reach` to 0, since it stands travellers and trains in front of gates while they lock to test transit.

## Belts

Belts through the gate (PLAN.md, "Belts Through the Gate") live in `scripts/belts.lua`, with their prototypes in `prototypes/belts.lua` (required from `data-final-fixes.lua`).

- **Prototypes:** for every visible `transport-belt`, `bte-sgn-belt-run-<belt>` (a hidden copy) and `bte-sgn-belt-link-<belt>` (a hidden `linked-belt` with the belt's speed and animation and empty structure sprites). Both keep the belt's collision mask, which the game requires (`docs/dev/factorio-prototypes.md`, "Hidden Belt Copies"), and are placed inside the gate's footprint by script.
- **Slots:** six, at `Belts.SLOTS` (tiles east of the gate's centre), on the tile row just outside the front edge (`OUTSIDE_Y`, 7.5 south of the centre). A station mode's rails take some (`BLOCKED`).
- **Setting up:** control.lua sends every built or rotated `transport-belt`, `underground-belt`, and `lane-splitter` to `Belts.built`, which finds the gate whose slot tile it stands on and reads its direction. North sends, south receives. `lay` puts the run from the edge (6.5) to the link under the veil's lower edge (3.5), each part indestructible. The link's `type` is given at creation: set afterwards, `output` turns it round (`docs/dev/factorio-runtime.md`, "Linked Belts Across Surfaces"). The tier is the belt's own, or for other belt types the transport belt of the nearest speed.
- **Picture:** the gate's floor (`bte-sgn-body`) draws on `floor-mechanics-under-corpse`, above the `transport-belt` layer, so the hidden runs never show. Their items draw on `item`, above any floor. So each slot in use draws its belt itself, on `floor-mechanics`, between the two: the gate conveyor, the same for every tier (`tools/sprites/models/sgn-belt.js`, dark steel slats with a cyan chevron every tile). It is four `rendering.draw_animation`s of `bte-sgn-belt-conveyor`, one a tile, and four of its light, `bte-sgn-belt-conveyor-light`. Its 32 frames move it exactly one tile, and its pattern repeats every tile, so the tiles join without a seam; it plays at `belt_speed * 32` frames a tick (the mod-data `bte-sgn-belt-conveyor` gives the frame count), so the slats move as fast as the items. It is drawn `animation_offset` frames ahead for the slot's tier (mod-data `offsets`), counted like a belt's from game tick 0, so its chevrons continue the feeding belt's arrows at the gate's edge (`docs/dev/factorio-runtime.md`, "Drawing a Belt in Step With the Game's Belts"). A receiving slot draws it at `orientation` 0.5: turned half round, it runs south with its chevrons pointing south. `draw_edges` draws the studded edge strips (`bte-sgn-belt-edge`, `tools/sprites/models/sgn-belt-edge.js`) and their studs' light on every tile of both edges of every slot in use, so slots side by side share a strip (`record.belt_edges`), and redraws them whenever a slot is laid or cleared. Without any of this, items floated over the floor with no belt under them.
- **Frost:** over each tile, `bte-sgn-belt-frozen-<north or south>`, the fast transport belt's frozen patch from Space Age (`belt_animation_set.frozen_patch`, its cell for the direction), one for every tier as the conveyor is, shown only while the gate is frozen. The conveyor's light and the studs' light are out meanwhile. The hidden runs carry no `heating_energy`, so they never freeze themselves. `Belts.maintain` switches these when `record.frozen` changes.
- **Drawn length:** the ring's opening meets the deck at `DECK_LINE`, 2.85 tiles south of the centre on screen. The conveyor and its edge strips are drawn one tile further in than that (`DRAWN_FROM`, `DRAWN_LINE`), into the ring's opening as the station track runs on into the ring, so five tiles from 1.85 to the gate's edge, the top one stretched (`y_scale` 1.15) to reach 1.85. The linked belt sits one tile further in (`LINK_Y` 2.5), so items vanish and appear at its centre, just behind the veil's edge.
- **State:** `record.belts[slot] = {send, tier, run, link, fx, frost, lights, frozen, belt, direction}`, where `fx` holds every drawing of the slot, `frost` and `lights` its frost and light (also in `fx`), and `frozen` whether the frost shows, and `belt` is the player's belt that set the slot up and `direction` its direction then; `storage.belt_gates` lists the gates with a slot.
- **Clearing:** a belt mined, or destroyed by a script with `raise_destroy`, clears its slot at once. `Belts.maintain`, every 30 ticks, re-reads each slot whose player's belt is gone or faces another way, which no event reports for a flip, a script, or an underground pair. A slot whose belt waits as a ghost (the kawoosh) is kept for the robots; one with neither belt nor ghost is cleared. It also lays again a slot whose run or picture another script destroyed. A cleared slot spills what was on its run beside the gate's front corner, clear of the kawoosh's zone, as whole stacks. A gate removed spills and destroys all its runs (`Belts.gate_removed`, from control.lua's `gate_removed`).
- **Linking:** `Belts.sync`, every `Gate.TRANSFER_TICKS` (3), walks `storage.belt_gates`. A dialing gate that is open, with both irises fully open, links each sending slot's link to the partner's receiving link in the mirrored slot (`#Belts.SLOTS + 1 - slot`), as someone walking through sees it; a linked belt keeps each lane relative to its direction, so the lanes swap with it (`connect_linked_belts`, across surfaces), and every other case unlinks it. A station mode change re-reads the gate's slots through `Railway.on_mode_changed`, which control.lua sets to `Belts.refresh`.
- **Rebuild:** after a configuration change, `Belts.rebuild` re-reads every gate's slots, so a removed belt tier takes its runs with it.

## Heat

Every finished gate has a heat store, on every planet. Where entities need heating (`entities_require_heating`), the gate freezes by that store, not by itself (`prototypes/entities.lua`; `heat_store`, `Gate.frozen_now`, and `Gate.update_glow` in `scripts/gate.lua`):

- **The store:** `bte-sgn-heat-store`, a hidden `reactor` over the footprint with a `void` energy source (no fuel; it adds 1 W) and twelve `heat_buffer.connections`: four along each side, and one near each end of the back and front, clear of the belt slots. Its connection patches are the vanilla reactor's middle patch for each port's side, cut from the reactor's sheets (the heated ones are two layers, the glow and its light). Each runs into the gate's machinery, as a reactor's patches run into its junction boxes. Where the machinery leaves room, the gate's art has a heat port box there (`tools/sprites/lib/sgn-port-boxes.js`), drawn on every planet. The two back ports draw no patch: the gate's tall back machinery leans up the screen over their tiles, and a patch drawn above it ran across it. Their pipes stop at the gate's edge, where the machinery begins. A port with no pipe draws no patch at all: the reactor's capped patch has no frozen picture, and stood out on the frozen gate. At the front-left port, the box is a low plinth reaching out to the end of the shorter front stub, below the console's vent grille. The front-right stub runs into the capacitor bank's raised base. The store holds up to 1,000 °C at 1.4 GJ a degree; its ports glow from 30 °C.
- **Warm:** `heat_store` places the store on first use, on any planet, and takes the gate's 5 MW draw from it every look (`HEAT_DRAW`, from the ticks since the last), down to 15 °C. `Gate.update_glow` looks every 30 ticks, so every gate gets its store within half a second of being finished. `Gate.frozen_now` returns, only where entities need heating, whether the store is below 30 °C (`HEAT_WARM`), where any Aquilo building is warm. `apply` stores it as `record.frozen`, which the window, the pictures, charging, and the poll read.
- **Capacity:** one nuclear reactor (40 MW) beside the gate brings the store from 15 °C to 30 °C in 10 minutes, net of the draw: 21 GJ over 15 degrees. Measured with a fuelled reactor through one port: warm at 610 s.
- **Beside it:** the store's `heating_radius` of 1 heats what stands next to the gate whenever it is warmer than its surroundings, the belts at the slots included. Heat flows both ways through the ports, as through a reactor's, so a hot gate gives heat back to cooler pipes.
- **Glow:** `bte-sgn-gate-heat`, a sprite of two layers rendered from the gate's model (`tools/sprites/models/sgn-gate.js`, the `heat` layer): the hoses, conduits, feed cables, and vents as hot metal in the heated pipe's colours. The glyphs glow with the turning track ([Turning ring](#turning-ring)), at the same strength. It is drawn as base's `apply_heat_pipe_glow` draws a heated pipe, tinted `{0.6, 0.52, 0.25, 0.6}` rather than the pipe's `{0.5, 0.4, 0.3, 0.5}` (half see-through, the pipe's tint over the gate's blue-grey steel read pink; this one matches a heated pipe beside the gate, sampled by day and night), with a copy as light. The glyphs' glow is drawn untinted with its own light, since their thin strokes glowed too little at the pipe tint alone. `Gate.update_glow` draws it on `elevated-higher-object`, above the top picture (`bte-sgn-top`, `elevated-object`), so the arch glows too, at a strength rising from 0 at 350 °C to 1 at 1,000 °C (`record.glow_fx`). A critical gate's glow is drawn by `heat` instead.
- The gate's own prototype has no `heating_energy`. Construction sites and stages carry the gate's heat store from the start (`scripts/construction.lua`), and the gate built on them takes it over with its heat.

## Lightning

`prototypes/lightning.lua` and `Gate.update_lightning` in `scripts/gate.lua`. Every finished gate has a hidden `lightning-attractor`, `bte-sgn-lightning`, copied from Space Age's lightning collector:

- **Catching:** it keeps all of each strike (`efficiency` 1, no `drain`) in a 10,000 MJ buffer, ten strikes of Space Age's lightning, so strikes between two reads are not lost. Its `output_flow_limit` is 0: a pole's supply area may cover it, and a network would otherwise take the strike within a tick, before the script reads it. It collides with nothing, makes no sound, and is not destructible. The gate's own resistances include 100 % electric, so a strike that reaches the gate anyway does it no harm.
- **Where the bolt lands:** the engine draws a strike to `lightning_strike_offset` from the attractor, and draws the strike's ground sparks around the attractor's own position. The attractor therefore stands 12 tiles behind the gate's centre (`LIGHTNING_BACK`), so the sparks fall on the ground behind the gate, and its offset of 7.3 tiles forward draws the bolt to the vertical middle of the top chevron. The arch (`bte-sgn-top`) is drawn above lightning, so the bolt's end is hidden behind the chevron's face. Both were set from graphics screenshots on Fulgora at night.
- **Charging:** `Gate.update_lightning`, every 30 ticks, places the attractor if the gate has none (so gates from older versions get one) and moves its energy into the bank, up to the capacity. A bank in direct mode is full and takes nothing, and a frozen gate takes nothing either, as it takes nothing from the grid. An idle gate outside `storage.active_gates` keeps decaying analytically: `bank()` brings its charge up to date first, and `decay_from` restarts at the update. `remove_companions` destroys the attractor with the gate.
- **Planets:** the attractor is placed on every planet, so it works on any surface with lightning, planets from other mods included, and costs nothing where none falls.

## Circuit posts and radio

`scripts/radio.lua`, `prototypes/radio.lua`, and the units' art in `tools/sprites/lib/sgn-radio.js`. Every finished gate has two circuit units, one on each side's edge column, each with a red post at its back end and a green post at its front end. Each post is a constant combinator copy with no picture, a selection box over the post as drawn (up to a tile above the entity's position), a higher selection priority than the gate, and its window disabled (`operable` off). `Radio.maintain` (every 30 ticks) places them, and `remove_companions` destroys them with the gate.

- **Control** (`bte-sgn-gate-control`, west, red): script wires on both colours join it to the gate's own connectors, so a player's wire to it is a wire to the gate's input. The gate's `circuit_wire_max_distance` is 0, so no player wire reaches the gate itself (`can_wire_reach` is false from beside it), while the script wires, made without a reach check, still connect. `Gate.wired` counts a player's wire on it.
- **Status** (`bte-sgn-gate-status`, west, green): the gate's output combinator is wired to it alone (`Radio.wire_output`). A circuit that drives the gate from its outputs, such as Engage when on its open time, joins Status to Control with a wire of its own.
- **Transmit** and **Receive** (`bte-sgn-radio-transmit`, `bte-sgn-radio-receive`, east): `Radio.update`, every tick, writes what reaches each connected gate's Transmit into the other gate's Receive, slot by slot, and only when it changes (`radio.shown`). It reads on the far side one tick later. A closed iris does not stop it. Receive clears when the connection ends.

## The critical phase

The 38-minute limit (`scripts/gate.lua`, `Gate.go_critical`, `heat`, `overload`):

- At `limit_ticks` held, `advance_activation` calls `Gate.go_critical`: `record.critical` is the tick it explodes (`critical_ticks` later, 2 minutes), `record.critical_from` the tick it began. Both outlive the connection, so the blast comes even if the far gate is lost. The gate is made indestructible (`destructible`) and unminable (`minable_flag`; `minable` is read only), and its force gets an alert.
- `apply` keeps the connection open while critical, whatever the switch, circuit, destination, or charge say. `record.critical` keeps the gate polled.
- `heat`, every update: a held `bte-sgn-heat-glow` sprite (`graphics/overload/generate.py`, additive, on `wires-above`) tinted from dull red to yellow-white, pulsing from once every 2 s to four times a second, and `smoke-building` puffs on the ring in the last third.
- `heat` also draws the gate's heat glow (`bte-sgn-gate-heat`, see [Heat](#heat)) on every planet, from a temperature the script tracks itself: from the store's (or 15 °C) to `CRITICAL_HEAT`, 9,000 °C, by the blast, rising as the critical time's fraction to the power 1.5. Lore only: the store keeps its 1,000 °C cap and outputs no more. Past 1,000 °C the glow is at full strength and pulses with the ring (0.7 to 1).
- At `record.critical`, `overload` makes the gate destructible again, removes both glows, fires `bte-sgn-overload`, and kills the gate.
- Outputs: slot 9, `bte-sgn-critical-ticks`, the ticks left. The window's status line counts down in seconds.

## Iris

The iris (PLAN.md, "Iris and IDC") lives on the gate record, in `scripts/gate.lua`.

- **Building:** `Gate.start_iris_site` places a `bte-sgn-iris-site` chest behind the gate's back edge (`record.iris_site`), with one filtered slot per stack of the `bte-sgn-iris` mod data's bill (sized in `data-final-fixes.lua`). The site cannot be destroyed, and a site already standing there (left by a lost gate) is taken over. `build_iris`, run from `update_iris` at each update, waits until the site holds the whole bill. Then it spills the surplus beside the site, lowest quality used first, uses the site up, and starts the build (`record.iris_build`, the tick it is done, `build_ticks` 3,600 later), then calls `Gate.fit_iris`. A gate with a site or a build is polled.
- **State:** `record.iris = {closed, progress, tick, frame}`. `closed` is the window's switch; the iris also closes while the gate's circuit input carries `bte-sgn-iris` above 0 (`iris_wanted`). `progress` runs from 0 (open) to 1 (closed) over `IRIS_TICKS` (90). A fitted gate is always polled.
- **Picture:** a held frame of `bte-sgn-iris`, picked from `progress` (`animation_speed` 0, `animation_offset` the frame, rewritten only when it changes), on `wires-above`, over the veil's front. The first frame, fully open, shows only the bezel, so a fitted iris is always seen.
- **Rules:**
  - `Gate.iris_closed` (fully closed) keeps the gate's kawoosh behind the iris in `Gate.connect`: nothing is drawn or destroyed, but `kawoosh_held_until` keeps its end. Until then `iris_wanted` holds the iris shut, and `write_outputs` counts the kawoosh down from it.
  - `Gate.iris_open` (fully open, or none) gates sending, never `record.open`, which keeps the veil, the hum, and the upkeep. It is checked in `Gate.is_open`, `Gate.destination`, the portal scan in `Gate.update`, and `Railway.check`. So a dialing gate behind its own iris stays connected, pays its upkeep, and sends nothing.
  - The far iris: `Railway.check` keeps the entry signal red, holds an automatic train at the edge, and lets `hand_over` jam rather than take a chained automatic train. A train driven by hand is started.
  - Arrivals: `scripts/transfer.lua` kills a traveller set down through a receiving iris that is not fully open. `send` in `scripts/railway.lua` destroys each carriage that reaches one (`Gate.kill_one`, on the sending side behind the veil), with no room check first, so nothing is wrecked through. `transfer.iris_hit` then dooms the rest of that train.
  - The window's status line reads the partner's iris directly (`scripts/gui.lua`).
  - A fitted iris keeps its gate polled every 3 ticks, to read the circuit's Iris signal.
- **Outputs:** slot 8, `bte-sgn-iris-closed`, reads 1 while the iris is not fully open. The critical countdown follows in slot 9. IDC, a code the dialing gate sent across, was removed on 2026-12-21 (a v2 idea); it sat in slot 9, so `write_outputs` clears slot 10 on gates from before (`OLD_SLOTS`).

