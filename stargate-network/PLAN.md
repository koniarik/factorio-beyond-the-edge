# Beyond the Edge: Stargate Network — Plan

This is the planning document for `bte-stargate-network`. Everything here is a proposal until it ships. Shipped behaviour lives in [README.md](README.md) and [`docs/`](docs/).

The mod started as a copy of `bte-stargate` 0.1.2 ([`../stargate/`](../stargate/)). Until a feature below ships, the copied code still behaves like `bte-stargate`. Player requests collected for `bte-stargate` are in [its plan](../stargate/PLAN.md).

## Before the First Release

- **A performance audit (asked on 2026-12-21, held until just before v1):** the user worries that the mod could slow the game. An Opus subagent at high effort audits everything that runs every tick or every update: the ring turning while a gate dials, the chevron and console lights, `Dhd.update`, the heat glows, and the kawoosh's area scans. It profiles a large save with many gates rather than judging by reading the code alone, and its fixes come with the save's numbers before and after.

- **Cleanup, a leftover from Stargate's two-way gates (found on 2026-12-21):** scripts/transfer.lua holds an arriving Spidertron for 60 ticks from re-entering the gate it came out of (`ARRIVED_TICKS`, `Transfer.can_enter`). Travel is one way, so that gate is a receiving gate and never sends; the hold matters only if the same gate dials out within that second. What protects an arriving traveller is the receiving gate sparing one that has just come out of it (`destroy_entering`). Remove the hold, and reword docs/testing.md's Spidertron bullet to the one-way rule.

- **IDC removed (done on 2026-12-21):** the IDC signal, its circuit input and output, its tests, and its manual text are out of the mod. The critical countdown moved from output slot 10 to slot 9, and an old gate's slot 10 is cleared (tested in the iris suite).

## v2 Candidates

Collected on 2026-12-21; each is described where it was decided.

- **What stands behind a ship gate:** a bulkhead or the gate's power gear (Gates on Space Platforms, B).
- **Transporter rings,** wanted for several reasons, among them a traveller crossing from a ship gate into the ship (Gates on Space Platforms).
- **Gates that already stand on planets,** so a ship need not fly there first (Gates on Space Platforms).
- **IDC** (Iris and IDC).
- **Gate-styled station signals** (Postponed to v2: Gate-Styled Station Signals).
- **An iris that opens early,** before the kawoosh is over (the iris decisions).
- **Unstable velarium's hazard:** a building holding it exploding when destroyed (Velarium).
- **A faster or shorter kawoosh with quality** (decision 11).

## Agreed Design

Agreed on 2026-12-19. Implementation is in progress: a section marked **Shipped** is in the mod, and the rest is not yet. The design follows the rules of the Stargate shows: addresses, dialing, a DHD, chevrons, the kawoosh, one-way travel, and the 38-minute limit.

### A New Mod

- **Name:** `bte-stargate-network`, titled **Beyond the Edge: Stargate Network**. It is a separate mod with its own Mod Portal page.
- **Folder:** a new mod folder, started as a copy of `stargate/`. The `stargate/` folder stays as the frozen `bte-stargate` 0.1 line for bug fixes. `make.sh`, the test runners, the root `README.md`, and `AGENTS.md` list both mods.
- **Names:** prototypes, settings, and locale sections use the `bte-sgn-` prefix, such as `bte-sgn-dhd`, `bte-sgn-iris`, and `bte-sgn-control-crystal`. GUI elements use `bte_sgn_`. Asset paths use `__bte-stargate-network__/`. No name repeats one from `bte-stargate`.
- **Saves:** there is no migration from `bte-stargate`. The two mods are declared incompatible (`! bte-stargate`), so they never run in one save.
- **Space Age is a hard dependency.** The new mod has no base game mode, no `BTE_VANILLA=1` runs, and no base game recipe fallbacks. `AGENTS.md` records that it has no base game mode, unlike Stargate.
- **No LTN or Cybersyn 2 support.** The new mod drops `ltn.lua`, `cybersyn.lua`, `prototypes/cybersyn.lua`, the route graph in `routes.lua`, and their test suites. Both dispatchers still work within each planet.
- **Plain Factorio trains keep working.** Gate stops in schedules and the transfer of whole trains through a gate stay as they are.
- **The rules are always on.** There are no lore map settings.
- **Planets added by other mods work like Space Age planets.** Tests include a helper mod that adds a planet.

### Addresses

**Shipped** in 0.1.0: the address table, glyph and origin signals, the address book, and the address in the gate window ([README](README.md#addresses), [architecture](docs/architecture.md#addresses)). The Space Age points of origin are ⴶ (Nauvis), ⵞ (Vulcanus), ⵄ (Gleba), 𐋇 (Fulgora), and ⵥ (Aquilo).

- **Glyphs:** the 32 glyphs of the [Fulgoran script](docs/fulgoran-language.md) are the shared coordinate glyphs.
- **An address names a planet, not a gate.** Six coordinate glyphs fix the planet. The seventh glyph is the point of origin of the dialing gate's planet. No glyph repeats within an address.
- **Addresses are the same in every save.** The Space Age planets have hand-picked addresses that describe them in the Fulgoran script. Each starts with the planet's Fulgoran name. No other planet can take them.

  | Planet | Address | Glyph meanings |
  | --- | --- | --- |
  | Nauvis | ⵔ ⵤ ⵛ 𐊬 ⴲ ⵏ | world, grow, within, lineage, core, self |
  | Vulcanus | ⵔ ⵉ ⴲ ⴹ ⵛ ⴽ | world, flow, core, radiate, within, strike |
  | Gleba | ⵔ ⵤ ⵘ ⵛ ⵐ ⵡ | world, grow, swarm, within, invert, gather |
  | Fulgora | ⵔ ⵢ ⴽ ⴰ ⵂ 𐋂 | world, surge, strike, void, sequence, signal |
  | Aquilo | ⵔ ⵉ ⵐ ⴹ ⵛ 𐊺 | world, flow, invert, radiate, within, limit |

- **Planets added by mods** get six coordinates derived from the planet prototype name with a fixed hash. If two planets collide, the name later in alphabetical order takes the next free address.
- **Point-of-origin glyphs:** each planet has one glyph of its own, taken from the Unicode Tifinagh and Carian blocks among the characters the script does not use. Each Space Age planet has a fixed one. A mod planet gets one of the remaining characters, chosen by a hash of its name.
- Surfaces that are not planets, such as factory interiors from other mods, have no address.
- **Address book:** a planet joins the force's address book when the force visits it. Building a gate on a planet shows that planet's address in the gate window and adds the planet to the address book.
- **Eight and nine chevrons are reserved.** They are drawn but unused. Every dial is seven chevrons, including dials to mod planets.

### One Active Gate per Planet

**Shipped** in 0.1.0 ([README](README.md#rules-of-the-network), [architecture](docs/architecture.md#dialing-and-connections)): one active gate per planet, the primary gate (the oldest gate with an unfrozen DHD, else the oldest), the four dial-race rules, and trains waiting for a receiving gate without station rails.

- Only one gate per planet can hold a connection at a time, as in "Watergate". A planet may have several gates.
- **The network is shared by all forces, as in canon.** The one-connection limit and the primary gate apply across forces. A gate of one force can dial the primary gate of another force's planet. The iris and IDC are the defence.
- A dial reaches the planet's **primary gate:**
  1. A gate with a linked DHD. If several have one, the oldest of them.
  2. Otherwise the oldest gate. "Oldest" means built first.
- **Dial races** never depend on chance:
  1. Any gate can dial out if no gate on its planet holds a connection.
  2. The first dial to lock its last chevron wins. A losing dial fails with "Chevron seven will not lock". With a DHD it fails earlier, because the DHD sees that the target is busy.
  3. A locked incoming connection cancels any dial in progress on that planet.
  4. If two dials lock on the same tick, the older dialing gate wins.
- **Trains:** a train never enters a connection whose receiving gate has no station rails. The DHD safety check refuses the dial. The train waits at the red entry signal, and the gate's status line names the cause.

### Dialing

**Partly shipped** in 0.1.0: the dialing computer (7 chevrons of 2.5 s drawing 80 % of the store; the computer costs 10 % more than a DHD, energy drawn chevron by chevron, a failed lock losing it), the destination in the window, circuit dialing by planet signal or glyph signals, and closing by switch, circuit, destination change, or charge. The time-open output and the IDC output shipped.

- **DHD (`bte-sgn-dhd`):** an optional building. **Shipped** in 0.1.0. Its art is the drum (`tools/sprites/models/sgn-dhd-drum.js`, picked on 2026-12-21), with a frozen picture, lights as its gate dials, a heat store, its own icon (`models/sgn-dhd-icon.js`), and its own remnants (`models/sgn-dhd-ruin.js`). A frozen DHD works like none, its keypad included.
  - It links on build to the nearest gate of its force within 6 tiles of the gate's footprint. A gate accepts one DHD. A second DHD near the same gate stays unlinked and shows a warning. Mining or destroying the DHD ends the link.
  - It makes its gate the planet's primary gate and dials faster (7 chevrons of 0.75 s, drawing 80 % / 1.1 of the store, about 73 %). It checks the target before any energy is spent, and the gate uses about 10% less power than with the dialing computer.
  - Its window has glyph keys and a centre dial button, as in the show. An address book lists known planets. Clicking a planet presses its glyphs.
  - It has no circuit connection. To freeze on Aquilo, it must be a machine type entity ([`docs/dev/factorio-prototypes.md`](../docs/dev/factorio-prototypes.md)).
- **Dialing computer:** built into every gate's window, for gates without a DHD. It is slower and uses 10% more power. It finds a busy or unreachable target only at the last chevron.
- **Dial times:** a seven-chevron dial takes about 5 s with a DHD (about 0.75 s per chevron). It takes about 18 s with the dialing computer (about 2.5 s per chevron). The times are tuned by feel in the browser emulator (`tools/html-emulator/`) and in the game. They live in mod data, so tests and tuning can change them.
- **Energy:** activation energy is drawn chevron by chevron during the dial. A computer dial that fails at the last chevron loses the energy drawn so far. A cancelled dial keeps the energy it has not yet drawn.
- With a DHD linked, every dial from that gate uses the DHD's speed, cost, and checks. This covers the DHD itself, the gate window, and the circuit input.
- There is no manual dialing (turning the ring by hand) for now.
- **Circuit control on the gate:**
  - The dial input takes a planet signal (the `space-location` signal type) as a shortcut, or glyph signals for a full address.
  - Outputs: the time the connection has been open, in ticks (the IDC received from the dialing side was removed on 2026-12-21).
  - The gate's Engage condition and its window close a connection. Only the dialing gate can close it.
  - Only Factorio's own circuit signals are used. Circuits cannot read a train's next stop, so players dial from holding stops per destination, from cargo, or from train ID tables. A gate output for the next stop was considered and rejected.

### Dial Sequence, Sound, and Call-Outs

**Partly shipped** in 0.1.0: the chevron order and lights, the removal of every electric arc, the receiving gate lighting in step, and the floating call-out text ([README](README.md#dialing-and-travel), [architecture](docs/architecture.md#chevron-lights-and-call-outs)). The sounds and the voice shipped too. The DHD window's call-out line shipped too, and so did the glyph ring (design A of two mockups, the ring's channel as the track, its glyphs engraved, marked on 2026-12-20). Every gate's track carries the same point of origin, Nauvis's: one per planet was more detail than wanted (2026-12-20).

- **Inner glyph ring (shipped):** a ring of 33 positions holds the 32 shared glyphs and a point of origin, the same on every gate. The ring turns to each glyph and changes direction between chevrons, like a Milky Way gate. Its pictures are animations the script steps ([architecture](docs/architecture.md#turning-ring)). The glyphs are rendered from the Noto Sans Tifinagh and Noto Sans Carian fonts.
- **Chevron order:** chevrons 1 to 7 run clockwise from the top. They skip the two bottom positions, which are kept for chevrons 8 and 9 and are hidden by double track. Each chevron has its own `LuaRendering` light at the tip positions in `scripts/chevron_tips.lua`.
- **No arcs:** the gate strikes no electric arcs at all, neither while charging nor while dialing nor while the veil forms. This drops `bte-stargate` 0.1's charging arcs, its three dial triangles, and its star of arcs. An arc per chevron was planned, then dropped too (agreed on 2026-12-19).
- **Receiving gate:** it lights its chevrons in step with the dial, then forms its own event horizon. Both gates show the horizon and play the hum while connected.
- **Call-outs:**
  - Floating text by the gate, a status line in the gate and DHD windows, and a generated voice.
  - Wording: "Chevron one encoded" up to "Chevron six encoded", then "Chevron seven locked". Failure: "Chevron seven will not lock". On the far side: "Incoming wormhole".
  - Every line is spoken on a dialing-computer dial, and only players near the gate hear it. A DHD dial speaks only "Chevron seven locked": its 0.75 s chevrons are shorter than the lines (about 1.7 s), and the shows call out only from the dialing computer. This narrows the agreed "every chevron line is spoken"; it is easy to change. Text is translated through locale files. The voice is English only.
  - The voice comes from Piper's en_US John voice (MIT, trained on public-domain LibriVox recordings), called by `generate.py` with an intercom filter and Piper's random variation off, so it regenerates identically. It was picked by ear from five voices with licences that allow a published mod, after eSpeak NG sounded too robotic. The finished `.ogg` files are committed. Piper and the voice model must be installed to regenerate them (`PIPER_SETUP` in `generate.py`).
- **New sounds:** a ring spin, a two-part chevron clunk for chevrons 1 to 6, a heavier lock for the last chevron, and a slipping failure. There is also a rumble rising from chevron 4 to 7, DHD key and centre dome presses, and an incoming alarm. The ring spin between chevrons is a heavy ratchet, picked by ear from six metallic candidates after three noise grinds sounded wrong.
- **Assets:** every new dial, DHD, and voice sound is designed from scratch in `resources/audio/generate.py`, with no matching to show clips. The six sounds still kept from Stargate (close, hum, and travel) were mixed from patterns measured in the Stargate film's gate sounds, and are due to be replaced. The opening sound has been: it is now the kawoosh, designed from scratch. Show audio, voices, soundalikes, logos, and traced glyph art are never used.

### Wormhole Rules

**Partly shipped** in 0.1.0: one-way travel (only through the dialing gate's front; whatever enters the receiving gate is destroyed; the back of a ring does nothing). The 38-minute limit shipped too (with the time-open output), and the kawoosh (its zone, its animation, and a new opening sound designed from scratch; the reach and length are in the `bte-sgn-dialing` mod data). The cut at shutdown shipped too, and so did the iris blocking the kawoosh.

- **Kawoosh:**
  - It fires at both gates on the tick the connection locks. It reaches **12 tiles** forward from the ring plane, 7 tiles past the gate's south edge.
  - Everything in the zone is destroyed: characters, vehicles, Spidertrons, wildlife, carriages, items on the ground, and every building, rails and belts included (agreed on 2026-12-19). Destroyed buildings leave ghosts, so construction robots rebuild them. The gate's own parts and its DHD are spared. A closed iris blocks it.
  - A train waiting at the built-in entry signal is in the zone. Without an iris, players must hold trains back with their own signals until the lock, and live with the rails in the zone being destroyed at every lock until robots rebuild them.
- **One-way travel:**
  - Only the dialing gate sends, and only from its front (south) side.
  - Entering the receiving gate's horizon destroys the traveller. Walking through the back of a ring does nothing.
  - A receiving gate's entry signal stays red.
- **Cut at shutdown (shipped):** when a connection closes, carriages that are fully through arrive. The carriage crossing the horizon is destroyed with its cargo and anyone riding in it, and carriages behind it stay at the dialing gate, inside the kawoosh's zone. Circuits that close the gate wait for the gate's **Train passing** output to read 0.
- **38-minute limit:**
  - A connection open longer than 38 minutes (136,800 ticks) makes the dialing gate explode, with a blast larger than a nuclear reactor's. The gate is destroyed and leaves remnants.
  - A map alert and the gate's status line warn from 35 minutes (126,000 ticks).
  - The canon wormhole simply closes at 38 minutes. The explosion is a deliberate change.
  - **A critical phase before the blast (agreed on 2026-12-20, shipped in 0.1.0):** at 38 minutes the dialing gate goes critical and explodes 2 minutes later (`critical_ticks`). Nothing can stop it in that time: it cannot be closed, mined, or destroyed, and its connection stays open. It visibly heats up: a glow on its ring that brightens and pulses faster, with smoke at the end. Its window counts down, an alert fires, and a new output, **Time left before the critical gate explodes**, counts the ticks.
- **Power:** the dialing gate pays for the dial and the 1 GW upkeep. The receiving gate needs no power.

### Kawoosh Follow-Ups

Agreed on 2026-12-19. **Shipped** in 0.1.0 ([README](README.md#dialing-by-circuit), [architecture](docs/architecture.md#kawoosh)):

- **State signals:** the gate outputs its state on the red wire, next to the time open: the ticks left of the kawoosh, the chevrons locked, and dialing, connected, and receiving, so players can automate around the kawoosh.
- **Robots are not spared:** construction robots sent in while the kawoosh lasts die with what they carry. Players hold them back with the kawoosh signal.
- **Rocks, ruins, and nests are not spared:** the kawoosh destroys them like any building, so a gate facing a nest clears it at every lock.
- **From the second review:** no train is sent into a receiving gate whose exit rails are still being rebuilt; other mods' hidden parts (no item to rebuild them from) are spared; moving things die before buildings; landmines die too; and a tip says to power, heat, and service a gate from its sides or back.

### Belts Through the Gate

Agreed on 2026-12-19 and 2026-12-20. **Shipped** in 0.1.0 ([README](README.md#belts), [architecture](docs/architecture.md#belts)).

- **Entry:** belts run into the gate through its front (south) side, as trains do, and come out of the partner's front. Travel is one way, so items only flow from the dialing gate to the receiving gate, and only while the connection is open.
- **Slots (agreed on 2026-12-20 from the mock-up):** six belt slots, one tile each, across the six tiles the two rail lanes take. The player chooses each belt's direction, into the gate or out of it. A rail lane takes the place of belt slots:
  - no rails: six belts;
  - one lane, in the middle: four belts, two on each side;
  - two lanes: two belts, between the lanes.
- **Look (agreed on 2026-12-20):** the ring is sunk into the gate's deck, so its opening meets the deck on one straight line across all six slots, and every belt ends on that line. A ring standing on the ground would meet a flat belt only at its lowest point, so the corner belts would have run into the ring's stone. The gate draws each slot's belt over its floor while the slot is in use. A climbing belt for the outer slots was mocked up and set aside.
- **Closed or dialing gate:** the belts back up. Items wait at the gate until a connection is open, then flow again. Nothing is lost, except to the kawoosh.
- **Kawoosh:** the belts in front of the gate lie in the kawoosh's zone. Without an iris they are destroyed at every lock, with the items on them, and robots rebuild them. With the iris, circuits can close it during the dial so nothing is lost.
- **Direction (agreed on 2026-12-20):** taken from the player's belt at the slot, just outside the gate's front. A belt pointing into the gate makes the slot send; one leading away makes it receive. A slot feeds the slot at the same position on the far gate, as the train lanes do.
- **Speed (agreed on 2026-12-20):** each slot runs at the tier of the player's belt there, from the transport belt to the turbo transport belt, and any belt tier a mod adds.
- **How (probed headless):** linked belts carry items between surfaces (`docs/dev/factorio-runtime.md`, "Linked Belts Across Surfaces"). Each slot is a hidden belt run of the player's tier from the gate's edge to the veil, ending in a linked belt there. The dialing gate's sending slots are linked to the receiving gate's receiving slots while the connection is open.
- **Iris:** while either gate's iris is not fully open, the slots are unlinked and the belts back up, as automatic trains wait.
- **The gate's own runs:** part of the gate and spared by the kawoosh. A slot keeps its direction and tier while its destroyed belt waits as a ghost, and is cleared when the belt is mined or the ghost removed.
- **Under construction (agreed on 2026-12-20, revised the same day):** the construction site and its stages show the pit as bare earth, so the ring's lower half shows as it is built. The deck covers the pit's sides from stage 3, and the last stage has it all laid, the ring sunk, as the finished gate. The construction kit's icon shows a stage, so it keeps the pit too. The remnants, the gate's icon, its map markers, and the technology icon are sunk.

### Iris and IDC

**Shipped** in 0.1.0 ([README](README.md#iris), [architecture](docs/architecture.md#iris)), with its blades, icons, and technology icon. The fitting site still uses the steel chest's picture. Agreed on 2026-12-19: the iris is built at the gate from delivered materials (a fitting site, 60 s), not crafted.

- **Iris:** built permanently into a gate, from materials delivered to a fitting site behind it. It opens or closes in about 1.5 s, from the gate window or by circuit signal.
- **Uses:**
  - Closed during a dial, it holds the gate's own kawoosh behind it for its 1.5 s, and cannot open before that is over (agreed on 2026-12-20). It blocks the kawoosh, sparing trains, rails, belts, and buildings in front of the gate. Trains can then wait right at the entry signal. Circuits can close it for the dial and open it once the kawoosh is over.
  - Closed at the receiving gate, it destroys whatever arrives.
- **The dialing planet, on the receiving gate's output (agreed on 2026-12-21):** every receiving gate, on the ground and on a ship, outputs which planet is dialing in, as its address glyphs, so circuits can open the iris only for trusted planets. It keeps the iris automatable without IDC's codes.
- **IDC: dropped from v1 (the user, 2026-12-21), a v2 candidate.** It shipped in 0.1.0: the dialing gate's circuit input sent an IDC value across the connection, and the receiving gate output it for its own circuits to decide whether to open. It was removed from the mod, the manual, and the tests on 2026-12-21.

### Technologies and Recipes

Random jumps are removed (**shipped**). A gate can dial any planet whose address is known. **Controllable Stargate Jumps** became **Dial Home Device** (`bte-sgn-dial-home-device`, **shipped**); it unlocks the Control Crystal and the DHD. Unless noted, technologies use every science pack except Military and Promethium.

| Technology | Requires | Cost | Unlocks |
| --- | --- | --- | --- |
| **Experimental Gates** | As `bte-stargate` 0.1 | 1,000 × 60 s | The construction kit, and dialing through the gate's built-in computer |
| **Dial Home Device** | Experimental Gates | 2,000 × 60 s | The Control Crystal and the DHD |
| **Stargate Rail Transit** | Dial Home Device | 5,000 × 60 s | Train station mode |
| **Stargate Iris** | Stargate Rail Transit and Promethium Science Pack | 10,000 × 60 s, with Promethium | Building the iris at a gate |

| Recipe | Made in | Ingredients |
| --- | --- | --- |
| Control Crystal (`bte-sgn-control-crystal`) | Electromagnetic Plant | Holmium Plates and Quantum Processors. Quantities to balance. |
| DHD | Assembling machine | 8 Control Crystals, 10 Supercapacitors, 50 Refined Concrete, and 20 Tungsten Plates |
| Iris (built at the gate's fitting site, 60 s) | | 200 Tungsten Plates, 100 Holmium Plates, 50 Superconductors, and 10 Quantum Processors |

The construction kit and site keep the Space Age recipes of `bte-stargate` 0.1.

### Automation (agreed on 2026-12-20, built)

The gate's quirks must be manageable by circuits, so a player can run it unattended. Each scenario becomes a runtime test that proves it can be built.

- **Primary gate by circuit (built):** a gate with the primary signal on its circuit input is its planet's primary gate. Among several such gates, the oldest wins. Without any, the rule stays: the oldest gate with a DHD, else the oldest gate. One gate per planet still holds a connection at a time.
- **Signals through the gate (built):** while a wormhole is open, signals pass both ways, as radio does in the shows. Each gate has a transmit point and a receive point: what one gate's transmit point carries appears on the other gate's receive point.
- **Signal points (agreed on 2026-12-20, built):** two circuit units, one on each side by the front, each with a red post at its back and a green post at its front, built like the game's combinator terminals. The west unit is the gate's own: Control (its input) and Status (its outputs, moved off the gate's own network so the two never mix). The east unit is the radio: Transmit and Receive. Drafted and rejected: four separate posts a side, and a mirrored radio on both sides with the gate wired directly.
- **Scenario tests:**
  1. **Timeout:** a circuit closes the gate before its 38-minute limit, from its open-ticks output.
  2. **Rebuilding after the kawoosh, without an iris:** the gate's own small logistic network holds its building materials only while the gate is safe. From the first chevron until the kawoosh is over, bulk inserters run by a decider combinator on the gate's outputs empty its storage chest, so no robot sets out into the zone. Construction robots then rebuild what the kawoosh destroyed. Switching off the roboports' power is not enough: an unpowered roboport still sends robots out on its stored energy (seen in the automation test).
  3. **With an iris:** the iris holds the kawoosh, so opening the gate destroys nothing. Belts start to flow once it opens, and stop when it closes.
  4. **Two gates on one planet:** a rail gate and a belt gate. A circuit opens the belt gate for 30 minutes, then the rail gate for 5 minutes, and the far planet picks its receiving gate to match, by the primary signal.
  5. **One master:** Nauvis, with an iris and one belt gate, dials each other planet in turn. After each connection the planet dials Nauvis back to send its goods, 5 minutes each way. Signals through the gate coordinate the turns, so no dial back races Nauvis's next dial.

### Postponed to v2: Gate-Styled Station Signals

Decided on 2026-12-20: in the first release the station's entry and exit signals at the gate's front edge stay vanilla rail signals, read like any other on the network. In v2 they get the gate's own look, still showing their state: for example steel posts with cyan, yellow, and red lamps beside the gate's track.

### Gates on Space Platforms (wanted in v1, the user, 2026-12-21; design open)

**Redesign: the gate on the deck (the user, 2026-12-21).** The gate room below is dropped, as more art than it is worth. The gate stands on the platform's deck, as Pegasus's space gates float in orbit (Stargate Atlantis). What carries over: precedence and Standby, two belt slots joining the ship's belts, the ground power rules, the technology with Experimental Gates, the dialing planet on the output, and the iris. A screenshot of the gate on a platform today: `markup/shipgate-deck.png`. To go through one at a time:
- **How a traveller crosses without facing vacuum:** ideas are a shield over the gate's front (Atlantis's and Destiny's shields), a boarding tube to the hub, or the gate docked against a hub hatch. Set aside for now (the user, 2026-12-21). Transporter rings are a v2 feature, which the user wants for other reasons too.
- **A. The gate's floor must match the platform's art** (the user): its concrete deck and kerb sit on the platform as a pad.
- **B. Behind the gate is open space:** kept as it is for v1, a v2 idea (the user, 2026-12-21). Ideas were a bulkhead behind the ring, the gate's power gear behind it, or a backing plate inside the ring; Pegasus's space gates have nothing behind them either.
- **C. The kawoosh and repairs (decided on 2026-12-21: deferred ghosts, the user's "THE solution"):** a platform rebuilds a destroyed building from its ghost about 64 ticks (1.07 s) after its death, inside the kawoosh's 1.5 s, so the rebuild would be destroyed again. On a ship, the mod takes each ghost the kawoosh leaves (`on_post_entity_died`), clones it out of the way, and clones it back when the kawoosh ends; the platform then rebuilds everything once. A probe confirmed it: nothing rebuilt while held, and rebuilt 64 ticks after being put back, with its recipe and module request (docs/dev/factorio-runtime.md). Only the kawoosh's own victims are held (the user): the mod kills them itself, and the death event runs inside its kill call (a probe), so a building is marked only for that call. Deaths from anything else, on the same ship in the same tick or anywhere else, keep their ghosts. Held ghosts are filed under the gate whose kawoosh made them, and go back when that kawoosh ends. The kawoosh never harms the platform's foundation tiles, but it destroys the hub like any other building in its zone (the user, 2026-12-21: a player who points a gate at the hub may). A hub destroyed this way loses the platform, as any hub's death does. This replaces the older draft's "no gate blast ever damages the hub". **Test required (the user, 2026-12-21):** the ship gate's runtime suite kills a hub with the kawoosh, since losing the platform mid-connection can show bugs (open connections, held ghosts, the far gate, and players seated in that hub).

Wanted in the first release (the user, 2026-12-21; it was postponed before). Space Age forbids vehicles and rolling stock on space platforms, so a platform gate would carry only characters. The rules found so far:

- While the platform is parked over a planet, its gate takes that planet's address and outranks the planet's ground gates, as Apophis's ship did in "Within the Serpent's Grasp". While the platform travels, its gate has no address.
- A connection that is already open is unaffected when a platform arrives. When the platform leaves orbit, any connection through its gate closes.
- Uses: reaching a planet with no gate (arrive on the platform, then ride a cargo pod down), a mobile gate, and blocking a planet's incoming dials.
- Open: how the gate is built and powered on a platform, and its technology.
- **Proposal (2026-12-20, open): a gate inside a building.** A gate standing in the open on a platform makes no sense in either direction. A platform instead builds a building with a gate inside it, reached from within (stored in the ship). It works only when connected to the platform's storage. The intended feel is just a gate inside a building.
  - It mirrors the ground gate's circuit outputs. It can dial, and it can be built with or without an iris; without one, everything around it is destroyed when it is dialed.
  - A train coming through destroys the part of the platform behind the gate. So does a car or a tank, with a smaller blast than a train's.
  - A Spidertron folds up and goes into the platform's storage. A character goes into the storage too.
  - Belts coming through push their items into the storage. Belts leaving the platform's gate pull items from it; how is still to be worked out.
  - While the building is not connected to the platform's storage, anything that enters it destroys it.
  - **Corner cases (design pass, 2026-12-20; marked PROBE where an engine fact still needs a headless probe):**
    - *Connected:* the building counts as connected when it touches the hub, or a cargo bay connected to the hub, as cargo bays chain (`cargo_bay_connection_owner`). It is checked again on the tick something arrives. One gate building per platform.
    - *What arrives:* only what fits in storage. A player is seated in the hub (`enter_space_platform`, PROBE); the main inventory goes into the hub, and with no room the traveller is refused at the origin. A Spidertron is mined into the hub with its grid; its riders arrive as characters. Cars, tanks, and each train carriage explode in front of the door, with riders dying, and blasts that grow from car to tank to carriage. Automatic trains never go (a ship gate has no station rails); a train driven by hand does. Belts feed the hub through a hidden loader and a proxy container (PROBE), backing up when it is full. A closed iris destroys arrivals with no blast.
    - *Sending from a ship:* a player in the hub steps through from the gate window and arrives on foot. Belts leave through slots set in the window to send, each with an item filter (an unfiltered slot sends nothing, so the hub is not drained). Nothing with wheels can leave a ship.
    - *Platform states:* travelling, the gate has no address and cannot dial or be dialed. Arriving, it becomes the planet's primary gate (polled through `space_location`, since scripts can move platforms without an event). Leaving orbit closes connections under the cut rules. A deleted platform removes its gate with no blast. The hub's death ends connections; no gate blast ever damages the hub (replaced on 2026-12-21: the kawoosh destroys a hub in its zone). The building has plain health against asteroids.
    - *Blasts:* centred about 3 tiles in front of the door, sparing the hub and the gate; destroyed buildings leave ghosts, which the platform rebuilds from the hub. The 38-minute overload is the planet's blast, and does not spare the hub.
    - *Engine limits:* vehicles, rolling stock, and rails cannot exist on platforms (gravity 1); players on a platform are seated in the hub; only inserters reach a hub natively; there are no robots on platforms.
  - **Decided on 2026-12-21 (the user):**
    - **A gate room, inside a building:** a gate open on the deck would put an arriving traveller in vacuum, so the gate stands in a pressurised gate room, as the shows' ship gates do (Apophis's ship in "Within the Serpent's Grasp", SG-1; Destiny's gate room, SGU). An arriving player steps from the room into the ship's interior, the hub, where every player on a platform sits (`LuaPlayer.enter_space_platform`).
    - **Standalone or joined:** the room has storage of its own, and a hidden cargo bay of its size inside it. Standing alone, arrivals go into its own storage and its sending slots take from it. Built against the hub or a joined cargo bay, the hidden bay joins the hub and adds the room's storage to the hub's; arrivals go into the hub and the sending slots take from it. Joining moves the room's contents into the hub, where they always fit, since the bay adds exactly the room's slots. A headless probe (docs/dev/factorio-runtime.md) confirmed that a modded 8×8 cargo bay joins a hub and adds its storage, and that a bay reports its hub as `cargo_bay_connection_owner`.
    - **Cut off, as vanilla:** the room's storage leaves the hub, as any cargo bay's does. If the hub is too full, the overflow spills onto the deck, as the probe found the engine does when a cargo bay is removed from a full hub. The room then stands alone with its own storage empty.
    - **Sending:** whatever is in the room's storage (or the hub's, joined) goes out through a belt slot set to send, each slot with an item filter; an unfiltered slot sends nothing, so the hub is not drained.
    - **The kawoosh stays inside the room and harms nothing (the user, 2026-12-21).** The room must be big enough for it, respecting the ground gate's dimensions: the gate's 14-tile width and the kawoosh's 12 tiles in front of the ring, about 14 by 26 tiles, and expensive. So a ship gate needs no iris to be dialed safely.
  - **Open decisions:**
    - **The dialing console, fitted into the room (the user, 2026-12-21):** a dialing console item delivered into the room becomes part of it, and its quality sets the cut and the speed as on the ground. It must make a visible change to the room; how is settled with the room's art. Both ways are possible, and the mod already uses each: another picture of the room by `graphics_variation` (as the gate's build stages), or sprites drawn over it by script (as the console's lights).
    - **Standby (decided on 2026-12-21):** a ship gate parked over a planet takes that planet's incoming dials, outranking its ground gates, so the player's own ship catches their own traffic: part of the challenge (the user). A Standby switch, in the gate window and as a circuit signal, lets a ship gate refuse incoming dials, which then go to the planet's ground gates as if the ship were not there; it can still dial out. It needs both a dialing console fitted into the room and a technology discovered on Aquilo (name and cost to settle). Without them, a parked ship gate is always active. **Standby is for every gate, not only ships (the user, 2026-12-21):** the Aquilo technology is a generic one, and a ground gate on standby is skipped when its planet's primary gate is chosen. A ground gate needs a linked dialing console for it, as a ship gate needs one fitted (the user, 2026-12-21).
    - **Two belt slots on a ship gate (decided on 2026-12-21):** against the ground gate's six, so a ship gate carries at most 120 items a second at turbo speed. Six turbo slots into a hub (360 items a second) would bypass rockets altogether; with two, the gate is a strong link to orbit and rockets keep their role for bulk.
    - **Which gate takes a planet's dials (agreed on 2026-12-21):** gates on standby are skipped; active ship gates parked over the planet outrank every ground gate; among active ship gates, one with a dialing console fitted comes first, then the oldest; with no active ship gate, the planet's own primary gate takes the dial by the ground rules (a gate with a linked console first, then the oldest).
    - **The iris, fitted into the room (agreed on 2026-12-21):** the ground gate's iris (10 iris blades, 3 velarium crystals, and 10 processing units), delivered into the room, with a visible change to the room. Opened or shut from the gate window or by the Iris signal; shut, it destroys whatever arrives before it reaches the hub. Its main use is keeping the ship from blowing up: vehicles and trains exploding on arrival, biters and pentapods breaking out onto the deck, and stray traffic from the planet's incoming dials. Biters on the deck stay in, to play with later (the user: it would be fun if Factorio simulated space inside buildings). Other forces' players boarding is set aside, as an aspect Factorio does not develop well (refused at the origin, as the draft recommended).
    - Riders of an arriving car or tank: die (recommended) or are thrown into the hub. Biters arriving: break out onto the deck (recommended) or are destroyed. Other forces' players: refused at the origin (recommended first), or a boarding party on the deck.
    - Whether a stray belt item destroys an unconnected building, or its slots just stay unlinked (recommended).
    - **Power: the ground rules (decided on 2026-12-21):** a ship gate dials at the same 480 MW peak and upkeep, with power cells and a fitted console's cut as its means; no ship discount.
    - **The ship gate as a player's second gate (the user's idea, 2026-12-21, observations agreed as notes):** a receiving gate needs no power, so a ship parked over a new planet can take Nauvis's dial with no power aboard. Nauvis pays the connection, sends belts into the hub (two slots, 120 items a second, up to 38 minutes) and players into the hub, and the ship sends it all down by cargo pod, which costs nothing from orbit. What limits it: the ship cannot easily dial out (480 MW, so power cells from Gleba); the room's size and cost (about 14 by 26 tiles of platform); the ship must fly there first; and it removes most rocket launches from Nauvis for a new planet, the balance to watch in play. The harmless kawoosh in space is a plus. If it should be the natural second gate, its technology comes early, after Experimental Gates; only Standby needs Aquilo.
    - **More decisions (the user, 2026-12-21):**
      - **The ship cannot easily dial out, and that stays:** a ship gate is most useful on the road to the Shattered Planet.
      - **Price:** the gate's own price stays the same, and the room adds the price of cargo bays covering the same area. A vanilla cargo bay is 4 by 4 tiles for 20 steel plates, 20 low density structures, and 5 processing units. So a room of 16 by 28 tiles (448 tiles, 28 bays) adds 560 steel plates, 560 low density structures, and 140 processing units; one of 14 by 26 (364 tiles, about 23 bays) adds about 460, 460, and 115. The room's size is settled with its art.
      - **The ship flies there first, as it should.** Gates that already stand on planets are a v2 idea.
      - **No technology of its own:** the ship gate comes with Experimental Gates. A later placement would be a mistake.
      - **Rocket launches:** a ship gate removing most launches from Nauvis for a new planet is accepted, to watch in play.
    - **The room's art (2026-12-21):** four quick sketches (`markup/gate-room-proposals.png`, the Fable review) did not resemble Space Age's platform art, the hub and the cargo bay above all. The open well (A) and the sunken well (B) are dropped; the pressure vessel (C) and the canopy (D) are to be improved, closer to the hub's and cargo bay's look.
    - **The room's pictures (the user, 2026-12-21):** only two, a room whose gate is still to be built (through every assembly stage) and a room with its finished gate. The stages of the gate's assembly are not shown inside the room.
    - **How it is built (agreed on 2026-12-21):** the room is placed like any platform building, a gate room item built from its ghost by the platform out of the hub, at its cargo-bay price. The gate then assembles inside the room, stage by stage as on the ground, from the same construction kit and components. Joined to the hub, each stage takes its components straight from the hub's storage; standing alone, they are fed into the room's own storage by inserters or belts. The dialing console and the iris are fitted the same way.
    - **What arrives (agreed on 2026-12-21):** a car, a tank, a Spidertron, or a train explodes inside the room, its riders with it, and the room contains the blast. But the blasts add up: a locomotive with two carriages, three pieces of rolling stock, damages the room enough to destroy it as a building (the user). Biters and pentapods break out of the room onto the deck. With the room's storage full, the far gate's sending belt stops, as a ground gate's belts back up when the far side is blocked; nothing is destroyed.
    - **A destroyed room takes its gate with it (the user, 2026-12-21):** the room and its gate are one building, so a room destroyed by arrivals leaves the gate's wreck, and the gate must be built again. It is what makes an iris worth having on a ship.
    - **A Storage joined signal (agreed on 2026-12-21):** the ship gate's circuit output reads 1 while the room is joined to the hub's storage and 0 while it stands alone, so circuits can tell where arrivals go.

### Aquilo and Belts (agreed on 2026-12-20; heat ports and store built in 0.1.0)

- Lore first, and still six belts. The gate gets heat pipe inputs (on every planet since 2026-12-20) and is hard to heat: it has a lot of mass. A warm gate heats the belts next to it.
- It is fine if the only way to bring six belts in is underground belts ending in front of the gate, with heat pipes run right behind them.
- **Heat ports (agreed on 2026-12-20):** two on the back and two on the front near the corners, and four along each side, moved a tile towards the back. The engine draws the nuclear reactor's own connection patch at each port, running into the gate's machinery, with a heat port box in the gate's art on every planet where the machinery leaves room (built). The back ports draw no patch: there the pipe stops at the gate's edge, where the machinery begins. A port with no pipe draws none either, so a frozen gate is clean frost. A heat inlet of the mod's own design was tried and dropped: it did not match the game's heat pipe style.
- **The gate glows with heat (agreed on 2026-12-20, built):** only what carries heat glows, as the game lights only a reactor's copper: the hoses, conduits, feed cables, and vents, in the game's heated pipe colours and drawn as it draws a heated pipe. The 32 address glyphs sit on the ring's turning track, engraved (since the glyph ring, 2026-12-20; they first showed only while hot), and glow while the gate is hot. The chevrons and the heat port boxes stay cold. A first version made the whole gate glow, which read as repainted, not hot. The glow starts at 350 °C and is at full strength at 1,000 °C. Heat ports, the store, and the glow are on every planet; only planets that need heating freeze the gate.
- **Critical heat (agreed on 2026-12-20, built):** through the 2-minute critical phase the gate heats far past 1,000 °C on every planet, to 9,000 °C by the blast. Its glow builds up to the blast. It is lore only: the store stays capped at 1,000 °C and outputs no more, and the critical phase's heat is a temperature the script tracks itself, which the glow follows.
- The manual says only that the gate can be heated. It never says how to bring belts in; players work that out.
- **Heat capacity (agreed on 2026-12-20, built):** measured in reactor time, not raw numbers. The gate is warm at **30 °C**, as any Aquilo building is (Factorio gives planets no temperature, only a needs-heating flag). One nuclear reactor at full power (40 MW), heating only the gate from beside it, takes **10 minutes** to bring a frozen gate there: net of the gate's 5 MW draw, 1.4 GJ a degree. The store holds up to 1,000 °C, as a reactor does, so a gate filled that far stays warm for about 75 hours after its heat is cut. The intended feel (2026-12-20): early on the gate is a nuisance, swallowing most of a young base's heat for its first 10 minutes, so players manage it with care; later it becomes a large heat buffer for the base, since heat flows both ways through its ports, as through a reactor's (probed: a store at 500 °C warmed a cold pipe on a port to 498 °C in 10 s). Other heat figures should be stated the same way, as minutes of one reactor.
  - The engine has no warm-up mass: an entity's `heating_energy` is a steady draw. So the gate has a heat store of its own, a hidden reactor with twelve heat ports (four along each side, one near each end of the back and front) that player pipes connect to.
  - The steady draw once warm is separate: 5 MW in the current prototype, an eighth of a reactor.

### Gate Parts Made Elsewhere (wanted on 2026-12-20, open)

- The parts the gate is built from, the ones its assembly stages show going in, are made in ordinary assemblers from their own recipes, not inside the gate.
- The construction site takes only the finished parts. It no longer takes raw materials.
- Open: which parts there are, their recipes and costs, and how the stages map to them. A proposal comes before anything is built. This changes the construction bill (`tests/prototypes.py` and the manual).

### Proposal: Technology Tree (2026-12-20, open)

What should be achievable:

- After reaching space from Nauvis, a player can build gates without a DHD or iris (at least two).
- On Vulcanus, Fulgora, or Gleba, the player can build a DHD.
- On Aquilo, the player can build an iris.
- Resources: a new asteroid kind carrying naquadah, for lore. It smelts in standard furnaces, with a process a little more complex than the usual ones.
  - A basic gate needs naquadah and items that can be made on Nauvis.
  - A DHD needs naquadah and one item from each planet, obtainable early there.
  - An iris needs naquadah and Aquilo resources obtainable early.
- **Amount (2026-12-20):** the exact numbers matter less than feeling natural beside the other recipes. The yardstick: a basic ship with a decent asteroid-collecting setup (to be defined) should need about 10 round trips from Nauvis to another planet to gather the naquadah for one gate.
- Open: the exact recipes, and how this fits the technologies in the table above.
- **Changed on 2026-12-21:** the iris now needs the three inner planets, not Aquilo, and the dialing console (the DHD) needs only one planet. The material's process is richer than plain furnace smelting. See the fourth draft of the technologies below.

### Proposal: Velarium, Gate Components, and Technologies (drafted on 2026-12-21, partly agreed)

A draft that answers the two sections above together, since the components are made from velarium. What is agreed is marked so; the rest is open. Every amount is a first guess to balance in the game. The decisions it needs are listed at the end, and the user's feedback on the first draft follows them.

**Velarium (second draft, 2026-12-21)**

The shows call it naquadah. The mod gives it a name of its own, **velarium** (picked on 2026-12-21), from *velum*, a veil, since the mod calls the event horizon the veil. It ends in "-ium" like Space Age's own metals (holmium, lithium, and promethium). Web searches on 2026-12-21 found no game material by that name. Its items are the velarium chunk, velarium ore, crude velarium, stable velarium, unstable velarium, the velarium plate, liquid velarium (a fluid), the velarium crystal, and the velarium pellet. The other candidates were Surgite, Ringstone, and Kessite.

What the shows say about naquadah, and what the mod takes from each fact (SG-1 Lexicon, [naquadah](https://rdanderson.com/stargate/lexicon/entries/naquadah.htm) and [naquadria](https://www.rdanderson.com/stargate/lexicon/entries/naquadria.htm)):

| Lore | In the mod |
| --- | --- |
| The gates are made of it. It does not occur in Earth's solar system, though most Goa'uld worlds have it. | It is never found in the ground of any Space Age planet. It comes only from space. |
| In "Fail Safe" (season 5, episode 17), an asteroid with a naquadah core threatens Earth. | It comes in asteroid chunks. |
| An extremely dense, dark grey, quartz-like metal. | Its plates are heavy: 100 fill a rocket, against 1,000 iron plates. |
| Resonance scans measured an ore deposit of it. Hand-held scanners and ships in orbit detect it too. | Crude velarium is purified in a centrifuge, by resonance separation. |
| It greatly magnifies explosive energy, and a device set off near naquadah in the soil once started a chain reaction. | Resonance separation is where its energy shows: it throws off unstable velarium. |
| Naquadria is a heavier, unstable form made from raw naquadah by a chain reaction. It decays back over thousands of years, gives far more energy, and grows less stable the more energy is drawn from it. | That is unstable velarium. It spoils into stable velarium, as naquadria decays into naquadah and as Space Age's spoilable items do. |
| The DHD has an internal naquadah power source ("The Torment of Tantalus", season 1, episode 11; [StargateWiki, DHD](https://stargate-sg1-solutions.com/wiki/Dial_Home_Device_(DHD))). | A use for unstable velarium: the DHD's crystals and the gate power cell (below). |

Where the chunks are:

- **A fourth chunk kind:** the **velarium chunk** joins the metallic, carbonic, and oxide chunks. There are no larger velarium asteroids, so turrets and damage stay as they are. Space Age adds promethium the same way, as a fourth kind in its spawn tables (`asteroid-spawn-definitions.lua`, the fourth ratio entry).
- **Routes:** the three routes from Nauvis, to Vulcanus, Gleba, and Fulgora, along their whole length, at a small share of each route's chunks.
- **Tuning (decided on 2026-12-21):** the velarium chunk spawns on top of the vanilla chunks, at 0.11 times all of a route's vanilla chunks' chance at each spawn point, so about 10% of the route's chunks. A game probe with the yardstick ship (decision 2) found 0.38 needed for 10 round trips a gate at 4 ore a chunk and 5 ore a crude, which the user found too much (28%). At 0.11, with 9 ore a chunk and 4 ore a crude, a gate takes about 12 round trips, which the user accepted. The probe confirmed it at 0.11: 161 chunks in 10 round trips on average (153, 169, and 160 by route), so about 186 chunks and 11.5 round trips a gate.

The process (agreed on 2026-12-21):

1. **Crushing (asteroid crusher, on the space platform):** 1 chunk gives 9 velarium ore in 2 s (raised from 4 on 2026-12-21, with the chunk at about 10% of a route's chunks). The chunk comes back 30% of the time, as in Space Age's basic crushing recipes.
2. **Smelting (any furnace):** 4 ore give 1 crude velarium in 12.8 s (from 5 ore on 2026-12-21; 3.2 s an ore, as iron). Stone, steel, and electric furnaces all work, on the platform or on the ground.
3. **Resonance separation (centrifuge):** 10 crude velarium give 8 stable velarium and, with a 20% chance, 1 unstable velarium, in 12 s (approved by the user on 2026-12-21). It separates the two forms, as uranium processing separates uranium-235 from uranium-238. The centrifuge is Nauvis's own machine, unlocked by Uranium Processing.
4. **Smelting again (any furnace):** 1 stable velarium gives 1 velarium plate in 3.2 s, as iron smelts (the time approved by the user on 2026-12-21; the 1 to 1 ratio is still a first guess, decision 9). Plates no longer come straight out of a centrifuge.

Approved with the build (the user, 2026-12-21):

- **Stack sizes and weights:** the velarium chunk 1 a stack and 100 kg, velarium ore 50 and 5 kg, crude velarium 50 and 10 kg, stable velarium 100 and 10 kg, unstable velarium 50 and 10 kg, the velarium plate 100 and 10 kg, the velarium crystal 50 and 5 kg, and the velarium pellet 100 and 1 kg.
- **Liquid velarium in pipes:** colours A, a gold base (0.70, 0.50, 0.04), from the light oil it is quenched in, and a blue flow (0.15, 0.35, 1.00).
- **As vanilla:** unstable velarium spoils more slowly at higher quality (2.5 times as long for legendary), as Space Age's spoilable items do, and productivity modules work in all seven recipes.

- **Unstable velarium:** it spoils into 1 stable velarium in 30 minutes, as naquadria decays into naquadah. The shows take thousands of years; 30 minutes is the mod's choice. It is used fresh: it is quenched into liquid velarium (the pellet chain, below) close to where it is separated, or shipped quickly.
- **How much:** the Control Crystal and the gate power cell take unstable velarium through a small intermediate item, the velarium pellet (see the gate power cell, below), so a dialing console needs less than one unstable velarium. The 20% chance and the ratio are tuned together (decision 9). Without the intermediate, a dialing console's 8 Control Crystals would need 8 unstable velarium, about as much separating as a whole gate.
- **No hazard (decided on 2026-12-21):** unstable velarium only spoils. A building holding it exploding when destroyed, as naquadah magnifies blasts, was weighed and skipped as much runtime work for little benefit. It is a candidate for v2. The agreed hazard of a spoiled gate power cell (below) stands.
- **Later, if wanted:** an enrichment loop for more unstable velarium, as Kovarex enrichment is for uranium.

**Gate components (agreed on 2026-12-21)**

The first draft's eight big parts are withdrawn: an assembler making a whole housing or tower is not a realistic experience. Of the three options then drafted (A, components in bulk; B, only the ring's parts; C, one kit per stage), the user took A's six components, without copying the rocket's model of one part in uniform batches. Each is made in an assembling machine, and the big pieces (housings, towers, capacitor banks, and deck) are put together at the site from them.

| Component | Per gate | Made from (first guess) |
| --- | --- | --- |
| Ring casting | 36 | 8 velarium plates, 10 steel plates, 2 low density structures |
| Chevron | 9 | 4 velarium plates, 5 processing units, 4 lamps, 2 electric engine units |
| Glyph tile | 33 | 1 velarium plate, 5 steel plates, 1 electric engine unit |
| Structural frame | 180 | 5 steel plates, 2 refined concrete |
| Velarium conductor | 60 | 2 velarium plates, 10 copper cables, 1 plastic bar |
| Control module | 20 | 10 processing units, 1 radar |

Assembly waits at each stage for that stage's delivery (decided). Each stage takes its own mix, in the order a real build goes: the frames first, the ring and its parts rising through every stage, the velarium conductors with each rack, and the control modules last.

- **The velarium conductor replaces the capacitor cell (decided on 2026-12-21):** the gate stores nothing in the new power model; it only carries power, from its cells and the grid to the ring. The racks on the gate become the conductors that carry the opening's peak, so the pictures stay. The user kept the recipe's complexity: 2 velarium plates, 10 copper cables, and 1 plastic bar for insulation, all from Nauvis, so the baseline gate needs no other planet. The name is not just "conductor", to stay apart from vanilla's superconductor.
- **Processing units (decided on 2026-12-21):** 100 in the construction kit and 10 in each control module (200 in all), with the chevrons' 45: 345 a gate, against a rocket silo's 200 and a launch's 50.

| Stage | Structural frames | Ring castings | Glyph tiles | Chevrons | Velarium conductors | Control modules | What it builds |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Construction site | 100 | 9 | 8 | 2 | 20 | | The deck, the ring's base, and the front capacitor bank |
| Stage 1 | 80 | 4 | 4 | 2 | | | The housings, bare; the frames for the towers arrive here, ahead of them |
| Stage 2 | | 5 | 4 | | | | The ring to 180°, the towers clad |
| Stage 3 | | 6 | 6 | 2 | 20 | | The ring to 240°, the west capacitor bank |
| Stage 4 | | 7 | 6 | 2 | 20 | 8 | The ring to 310°, the east capacitor bank, the housings fitted |
| Stage 5 | | 5 | 5 | 1 | | 12 | The ring closed, the towers finished, the circuit units, and the dialing computer |
| **Per gate** | **180** | **36** | **33** | **9** | **60** | **20** | |

- **The ring:** its castings, glyph tiles, and chevrons follow how far it stands in each picture (90°, 130°, 180°, 240°, 310°, and 360°), so the art already matches. The chevrons stand wherever the ring under them does: 2, 4, 4, 6, 8, then 9.
- **An art change:** the two circuit units stand in the pictures from the construction site on. They are built in stage 5, so they come out of the pictures of the site and stages 1 to 4, which are rendered again. Stage 4's control modules go into the housings.
- **Open:** each picture shows a stage built. Then the site's picture already shows its delivery before anything arrives. Either the kit carries the site's parts, or a bare site picture is drawn and the site's parts move to the first delivery (decision 10).
- **Velarium per gate:** 36 × 8 + 9 × 4 + 33 × 1 + 60 × 2 = 477 plates (357 before the conductors). At 1 stable velarium a plate and 10 crude velarium to 8 stable velarium, that is 477 stable velarium, about 60 separations of 10 crude (596 crude velarium, and about 12 unstable velarium), 2,385 ore, and 265 crushings (9 ore each), or about 186 chunks collected (30% come back).
- **Two gates, the least a network needs:** 954 plates, or about 24 round trips by the yardstick (about 12 a gate, accepted by the user on 2026-12-21).
- **The construction kit:** it stays the item placed to make the site, under its published name. It carries the heat port boxes and the control cabinet, which stand from the site on. Its recipe becomes Nauvis items: 100 steel plates, 100 refined concrete, and 100 processing units (raised from 20 on 2026-12-21).

**Technologies (fourth draft, agreed on 2026-12-21)**

Asked on 2026-12-21: an iris only on Aquilo comes too late, when the game is nearly over. So the iris becomes the technology that needs all three inner planets. The dialing console and Stargate Rail Transit each need only one of them, and a third technology takes the remaining planet. Then: belts through the gate are too basic to wait for Gleba, so Belts Through the Gate and Stargate Radio become standalone technologies right after Experimental Gates. The Gleba slot is the gate power cell (below). Aquilo adds no technology; the gate already needs heat there.

| Technology | Planet | Requires | Science packs | Cost (agreed) | Unlocks |
| --- | --- | --- | --- | --- | --- |
| **Velarium Processing** (new) | Nauvis, in space | Space Science Pack and Uranium Processing | Automation, Logistic, Chemical, and Space | 500 × 60 s | The chunk's crushing, both smelting steps, the resonance separation, and the pellet chain (quench, crystallize, and encapsulate) |
| **Experimental Gates** | Nauvis | Velarium Processing, Low Density Structure, Electric Engine, Electric Energy Accumulators, Lamp, and Radar | As Velarium Processing | 1,000 × 60 s | The construction kit, the gate's components, and the dialing computer |
| **Belts Through the Gate** (new) | Nauvis | Experimental Gates | As Experimental Gates | 500 × 60 s | The gate's six belt slots |
| **Stargate Radio** (new) | Nauvis | Experimental Gates | As Experimental Gates | 300 × 60 s | The radio: signals through the gate, on its Transmit and Receive posts |
| **Dialing Console** | Fulgora | Experimental Gates and Electromagnetic Plant | As Experimental Gates | 1,000 × 60 s | The Control Crystal and the dialing console |
| **Stargate Rail Transit** | Vulcanus | Experimental Gates and Tungsten Carbide | As Experimental Gates | 1,000 × 60 s | Train station mode |
| **Gate Power Cell** (new) | Gleba | Experimental Gates and Bioflux | As Experimental Gates | 1,000 × 60 s | The gate power cell |
| **Stargate Iris** | All three | Dialing Console, Stargate Rail Transit, Gate Power Cell, Carbon Fiber, and the Metallurgic and Electromagnetic Science Packs | As Experimental Gates, with Metallurgic, Electromagnetic, and Agricultural | 2,000 × 60 s | Building the iris at a gate |

- **A visit, not a science pack (agreed on 2026-12-21):** each single-planet technology requires one of that planet's first technologies, which complete by doing something there, with no science packs. Its research then costs only the Nauvis packs and can run on Nauvis.
  - Electromagnetic Plant (Fulgora): craft 50 holmium plates. It unlocks the supercapacitors the dialing console needs, and its prerequisite, Holmium Processing, the holmium plates.
  - Tungsten Carbide (Vulcanus): mine a big volcanic rock. Stargate Rail Transit needs no Vulcanus item.
  - Bioflux (Gleba): craft a biochamber. It gives bioflux, which spoils, as a candidate for the gate power cell's Gleba ingredient.
- **Costs (agreed on 2026-12-21):** set against Space Age's technologies at the same stage, all at 60 s a unit. Velarium Processing matches the Space Platform Thruster (500), and Experimental Gates, Dialing Console, Stargate Rail Transit, and Gate Power Cell match the Planet Discovery of Vulcanus, Fulgora, or Gleba (1,000). The iris stays below Planet Discovery Aquilo (3,000), since the iris takes seven packs, not Aquilo's nine. Every cost but Experimental Gates drops from today's (2,000 for Dial Home Device, 5,000 for Stargate Rail Transit, and 10,000 for the iris), which were set when the gate came at the end of the game.
- **The iris may take planet science packs (agreed on 2026-12-21):** it comes after all three planets, when a player has those packs. Its carbon fiber needs the Agricultural Science Pack anyway.

Why each planet (agreed on 2026-12-21):

- **Fulgora, the dialing console:** the dialing console's glyphs are the Fulgoran script, found in Fulgora's ruins. Its Control Crystals are made in the electromagnetic plant, Fulgora's own machine.
- **Vulcanus, Stargate Rail Transit:** only a visit to Vulcanus is needed. Heavy rail traffic suits the planet of foundries.
- **Gleba, the gate power cell:** picked on 2026-12-21 from these candidates.
  - **Manual dialing:** turning the ring by hand with outside power, as SG-1 does without a DHD. PLAN.md has it as "no manual dialing for now".
  - **A power source from unstable velarium (the user's pick, 2026-12-21):** the shows' DHD has its own naquadah power source, and SG teams carry naquadah generators. It becomes the gate power cell, below.
  - **A longer dial:** an eighth chevron for a distant target at much more power. Space Age has one solar system, so it would need a target beyond the four planets, such as the Solar System Edge or a space platform (postponed).

**The gate power cell (direction agreed on 2026-12-21)**

A portable power source, as SG teams bring a naquadah generator to a gate. It is meant to let a gate dial and hold a connection with no electric grid, as off-world gates with a DHD do in the shows. Whether cells alone cover the upkeep is part of the energy figures.

- **Made from little metal:** a small intermediate item, the velarium pellet. The pellet chain (agreed on 2026-12-21) is meant to be a nuisance to build, since the demand is small and occasional, but without byproducts to dispose of:

  | Step | Machine | Time (approved by the user on 2026-12-21) | Recipe (amounts a first guess) |
  | --- | --- | --- | --- |
  | 1. Quench | Chemical plant | 2 s | 1 unstable velarium + 20 light oil give 10 liquid velarium. Quenching in oil, as metal is quenched. It must happen before the unstable velarium spoils. |
  | 2. Crystallize | Chemical plant | 5 s | 10 liquid velarium + 1 sulfur give 1 velarium crystal |
  | 3. Encapsulate | Assembling machine | 10 s | 1 velarium crystal + 2 plastic bars + 1 steel plate give 100 velarium pellets |

  - **Liquid velarium** is a fluid, and fluids never spoil, so quenching stops the clock. It recalls the shows' liquid naquadah, which powers staff weapons. It travels by pipe, or in vanilla barrels.
  - **The velarium crystal** also goes into the iris (3 a gate's iris), so the iris needs the chain at least to step 2.
  - So one unstable velarium makes 100 pellets, a ratio to tune. The Control Crystal takes 11 and the cell 7 (both agreed), so the metal is needed but in small amounts.
- **Unlocks:** the velarium pellet comes with Velarium Processing (agreed on 2026-12-21), so the dialing console on Fulgora does not wait for Gleba.
- **Recipe (agreed on 2026-12-21):** made in a biochamber in 20 s from 7 velarium pellets, 5 bioflux, 2 carbon, and 2 iron plates. Everything but the pellets can be made on Gleba: the Bioflux technology requires Biochamber (which unlocks carbon from burnt spoilage), and Biochamber requires Jellynut (iron bacteria). A battery was dropped: it needs sulfuric acid, which Gleba makes only after Bioflux Processing (biosulfur). Steel gave way to iron plates. At the example 100 pellets from one unstable velarium, that is 14 cells.
- **It spoils (agreed on 2026-12-21):** after 6 times the connection limit. It is defined from the limit itself (`limit_ticks` in the `bte-sgn-dialing` mod data), so it follows any change to the 38 minutes: today 6 × 38 minutes = 228 minutes, or 3 hours 48 minutes. A used cell leaves nothing: no empty casing comes back (agreed on 2026-12-21; a casing to return would be a nuisance in an already complex system). A spoiled cell explodes (agreed on 2026-12-21), as naquadria is unstable and naquadah magnifies blasts:
  - **Size:** a grenade's blast (the user, 2026-12-21): 35 explosion damage within 6.5 tiles. One blast for each spoiled stack is suggested, not one per cell (`items_per_trigger` set to the stack size; how a partial stack behaves is not yet probed).
  - **Wherever it is:** in a chest, on a belt, in a player's inventory (the blast goes off on the player), or in a space platform's hub. A hub has 5,000 health, so a grenade's blast only damages it and the buildings near it. Factorio supports this as spoiling into an effect (`spoil_to_trigger_result`), the way Gleba's pentapod eggs hatch. Whether the blast fires inside a hub or a player's inventory is not yet probed.
  - **The gate is the way to move cells:** carrying them through a gate is the intended route, and shipping them by rocket is meant to carry risk.
  - **Cells in a gate do not spoil:** the gate keeps them cold. A script holds their spoiling still (`LuaItemStack.spoil_tick` is writable, per the API docs; not yet probed). It pauses a cell's spoiling rather than resetting it, pushing the spoil tick forward as time passes, so a cell leaves the gate with the time it had left.
- **The velarium pellet does not spoil (decided on 2026-12-21):** the pellet chain is what stabilizes unstable velarium (quenching stops its clock), so pellets ship to Fulgora and Gleba as ordinary goods. The spoiling and the danger come back in the gate power cell.
- **Up to 3 cells in a gate,** so players can automate feeding it.
- **One cell pays the opening.** A cell holds exactly the energy of the baseline opening, a gate without a dialing console, using its dialing computer (the user, 2026-12-21). The other cells pay the upkeep while the connection is open, so how long one holds a connection follows from the opening's cost and the upkeep.
- **Cells first:** a cell burning in the gate comes before the grid. The gate draws from the grid only what its cells do not cover.
- **Balance rule (the user, 2026-12-21):** the gate power cell must be worth making. A player who reaches Gleba as the second planet after Nauvis (Nauvis, then Fulgora or Vulcanus, then Gleba) must find the cells a noticeable help. A player who reaches Gleba third, after both, must find them at least a small help, and may find them a noticeable one too (the user, 2026-12-21). Every energy figure (the opening, the upkeep, and a cell's energy) is checked against this rule.
- **Power model (agreed on 2026-12-21):**
  - **Proof of a plant:** a player must show they can give one 2×2 nuclear plant to the gate (480 MW: four reactors of 40 MW, each with two neighbours, so 120 MW each), but the gate must not take the plant all the time.
  - **The dial ramps up:** a baseline gate (no dialing console) does not charge up. Its draw rises from 0 as the dial begins to 480 MW at "Chevron seven locked", and holds 480 MW through the kawoosh. It rises a step per chevron (agreed on 2026-12-21): chevron k draws k/7 of 480 MW. With the dialing computer's 2.5 s chevrons, that is 4.8 GJ, plus 0.72 GJ for the 1.5 s kawoosh: about 5.52 GJ, the baseline opening.
  - **Upkeep after the lock (agreed):** the two cells after the opening's (three in all) hold a connection for the full limit, so the upkeep is 2 openings over 38 minutes, about 4.8 MW. An opening costs 19 minutes of upkeep.
  - **Short of power (agreed):** whenever the grid and cells fall short, during the dial, the kawoosh, or the upkeep, the dial fails and the gate shuts down.
  - **Defined from the rules:** the opening comes from the dial time, the kawoosh's length, and 480 MW; the upkeep from the opening and the connection limit. Each figure follows any change to those.
  - **The dialing console (agreed):** it lets a gate charge up ahead, and it dials faster. Its total is lower, which is accepted: its 0.75 s chevrons cost 1.44 GJ before the 0.72 GJ kawoosh, about 2.16 GJ. Its store (agreed on 2026-12-21): about 3.6 GJ, one opening with a dialing console plus 5 minutes of upkeep (2.16 GJ + 4.8 MW × 5 minutes). It charges from the grid at up to 60 MW, so it fills in about a minute, and it does not leak. It takes no cells.
  - **The open cell (agreed on 2026-12-21):** cells go only into the gate, never the dialing console. A dial with a dialing console takes 2.16 GJ of a cell's 5.52 GJ, so the gate keeps the rest of an open cell inside it and uses it first next time, as a furnace keeps a half-burned piece of fuel. Nothing is wasted.
  - **Order of draw with a dialing console (agreed on 2026-12-21):** the gate's cells first, then the dialing console's store, then the grid, as cells come before the grid without a dialing console.
  - **A cell delivers as fast as the gate draws (agreed on 2026-12-21):** one cell alone pays a whole dial at its 480 MW peak, with no grid at all, as the shows' off-world gates do. The cells' value is that they deliver power fast: they remove the need for a 480 MW grid.
- **The energy figures:** all figures are stated for the baseline: a gate without a dialing console, dialing with its dialing computer. A cell holds the baseline opening, about 5.52 GJ (it was 8 GJ under the old store).

| Recipe | Made in | Ingredients (first guess) |
| --- | --- | --- |
| Control Crystal (agreed) | Electromagnetic plant, 10 s | 5 velarium plates, 11 velarium pellets, 5 holmium plates, and 2 processing units |
| Dialing console (agreed) | Assembling machine, 30 s | 8 Control Crystals, 20 velarium plates, 10 supercapacitors, and 50 refined concrete |
| Iris blade (agreed on 2026-12-21) | Assembling machine | 10 velarium plates, 5 tungsten plates, 5 holmium plates, and 5 carbon fiber |
| Iris (agreed on 2026-12-21) | Put into the gate itself | 10 iris blades, 3 velarium crystals, and 10 processing units, fitted after some time (60 s today) |

- **Fulgora only, for the dialing console:** holmium plates and supercapacitors, both early Fulgora products.
- **One dialing console in total (agreed on 2026-12-21):** 60 velarium plates (about an eighth of a gate's 477), 88 velarium pellets (just under one unstable velarium at the example 100 pellets each), 60 holmium plates (40 in the crystals and 20 in the supercapacitors), 16 processing units, and 50 refined concrete. For comparison, an electromagnetic plant takes 150 holmium plates. Each crystal takes 11 pellets, an unusual number the user asked for.
- **Fitting the iris (agreed on 2026-12-21):** the gate takes the iris's parts itself, as it takes power cells: no fitting site behind it and no button. Once its 10 iris blades, 3 velarium crystals, and 10 processing units are inside, the iris is fitted after some time. In total that is the draft's 100 velarium plates, 50 tungsten plates, 50 holmium plates, and 50 carbon fiber, made into blades first.
- **The kawoosh lock stays (decided on 2026-12-21):** an iris closed for a dial stays shut until the kawoosh is over, as shipped. Opening it early was filmed with a patched copy of the mod: the kawoosh breaking out mid-burst over half-open blades looked bad, and doing it well would need new art. It matches the shows: a closed iris suppresses the kawoosh, and the SGC opens it only after a team's identification code arrives, long after the kawoosh; no scene found opens one mid-burst. Players and circuits still decide when the iris opens; routing the gate's kawoosh signal to the iris already works (automation scenario 3). **Postponed to v2 (the user, 2026-12-21):** an iris openable at any time, with the kawoosh breaking through it, once there is art for that.
- **Blueprints (required on 2026-12-21):** a blueprint holding gates works at any point in the game. It builds each gate with whatever it had: its iris, station mode, and belt slots, in whatever state they were (the user's example: a late-game blueprint of several gates with all of these). How a blueprinted gate is built from its components is open. Runtime tests must cover it: a blueprint of several gates, each with an iris, train station mode, and belt slots, built and checked against the original.
- **All three, for the iris:** tungsten plates (Vulcanus), holmium plates (Fulgora), and carbon fiber (Gleba; it does not spoil).
- **What moves:** the gate no longer needs quantum processors, the Fusion Reactor technology, the level 3 modules, tungsten plates, holmium plates, superconductors, or supercapacitors. Its technology no longer needs the four planets' science packs, nor Production and Utility. The iris no longer needs the Promethium Science Pack or Aquilo.
- **Tests and manual:** the bill tests (`tests/mods/bte-stargate-network-bill-test`), `tests/prototypes.py`, the README's Technologies and Construction sections, and the README icons change with it. Sites already placed in a save keep their old filters until a migration empties them: it spills what was delivered beside the site and filters its slots for the parts. A migration researches Velarium Processing, Belts Through the Gate, and Stargate Radio for every force that already has Experimental Gates, so existing gates keep their components, belt slots, and radio.
- **Picture:** the tree is drawn for the user in `markup/tech-tree.png` (not committed).

**Icons (listed on 2026-12-21)**

Every item, fluid, recipe with two products, and technology above needs its own icon. Each is drafted as a quick prototype first and judged on a belt in the game beside vanilla items, as the Control Crystal's was (an etched crystal blade, picked on 2026-12-21).

- **Velarium chain (built on 2026-12-21):** chunk, ore, crude, stable, and unstable velarium, liquid velarium (a fluid), velarium crystal, velarium pellet, and velarium plate, plus resonance separation's recipe. Velarium stays metallic (the user, 2026-12-21): a dark metal with a faint cyan sheen, unstable velarium with an amber glow under its surface, and the crystal a metallic one. Ores and chunks get several pictures for the ground and belts, as vanilla ores do.
  - **Drafts (2026-12-21):** all nine drafted (`tools/sprites/lib/sgn-velarium-icons.js`, `markup/velarium-icons-drafts.png`). Decided: the drafted ore stays, with its three variants. Liquid velarium carries the unstable icon's look, since it is made from unstable velarium, but is mostly the light oil it is quenched in (1 to 20): the oil's gold with dark blue flecks and amber streaks. In pipes the game draws a fluid from its two colours, not its icon: the user picked colours A in a real pipe in the game (2026-12-21; see Velarium, above). The plate is the base game's iron plate recoloured (dark shadows, cyan highlights; `markup/velarium-ore-recolour.png`), generated from the game's file at build time of the art. Factorio's terms allow it: "Any adaptations or works derived from the Factorio assets are permitted to be included and distributed as part of your mod" (Mod Portal section, read on 2026-12-21). Wube keeps its rights to them and may ask for their removal. The README's asset attribution must say so when it ships.
  - **The chunk keeps its tan stone (the user, 2026-12-21),** over a duller brown-grey tried to keep gold for unstable velarium's glow.
  - **Stable velarium and the pellets stay as drafted (the user, 2026-12-21).** The pellets are a scatter of small capsules, as Gleba's seeds are drawn (`markup/velarium-pellet-seeds.png`).
  - **Components, cell, and blade drafts (2026-12-21):** all eight drafted (`tools/sprites/lib/sgn-component-icons.js` and `sgn-component-traced.js`, `markup/component-icons-drafts.png`); the user liked them. Parked:
    - **The capacitor cell's icon is dropped:** the velarium conductor replaces it (see the components). Its icon is draft C of three (the user, 2026-12-21): a short section of heavy cable, cut end towards the viewer, showing its layers, a velarium sheath, plastic insulation, copper strands, and a velarium core with a cyan point of light (`tools/sprites/lib/sgn-conductor-icons.js`, `models/sgn-conductor-c.js`, `markup/conductor-icon-drafts.png`).
    - **The iris blade (decided on 2026-12-21):** one lone blade, a slim sickle with a rounded heel in the first draft's tungsten, without its pin. The user picked it from three outlines as closest to the iris blades of a fan's 3D-printing model of a gate. A redraw with a velarium spine and carbon fibre band was rejected; the first draft's colour and texture, close to the iris icon's, were right.
  - **Recipe graphs go into the README (the user, 2026-12-21)** once these items ship. Built: the README's Velarium section shows `docs/velarium-chain.svg` (drawn by `tools/velarium-graph.py`), each item as a card and each recipe as a grey box between them; the user approved it on 2026-12-21.
  - **All nine are decided and built (2026-12-21):** exported into the mod, the ore with four ground and belt pictures and the chunk with three, and liquid velarium shown in a pipe. The pellets have one picture.
- **Next, with the velarium chain:** the Dialing Console technology. It is the gate's picture with two vanilla badges (the quantum processor and the radar), which the user found terrible (2026-12-21). It should show the dialing console itself.
- **Still to draw:**
  - the six components: structural frame, ring casting, glyph tile, chevron, velarium conductor, and control module (all drafted);
  - the gate power cell and the iris blade;
  - the four new technologies (Velarium Processing, Belts Through the Gate, Stargate Radio, and Gate Power Cell), and the Rail Transit technology, which is also the gate's picture with two vanilla badges.

**Decisions this needs**

1. **Power (decided on 2026-12-21):** the power model above. The old store (10 GJ, a 1 GW upkeep, and a 0.5% leak) is removed from the baseline gate. When built, this replaces the shipped figures described under Dialing and Wormhole Rules above. The dialing console's store is part of the dialing console's role.
2. **The yardstick ship (decided, unit to confirm):** 4 asteroid collectors at 100 km/s (see the feedback below).
3. **Planets (decided):** the Dialing Console on Fulgora, Stargate Rail Transit on Vulcanus, and the Gate Power Cell on Gleba, each needing a visit rather than a science pack (2026-12-21).
4. **Withdrawn:** Stargate Rail Transit no longer requires the Dialing Console. Its planet is part of decision 3.
5. **Delivery (decided):** assembly waits at each stage for that stage's components.
6. **Components (decided):** A's six components, delivered in a different mix at each stage (2026-12-21).
7. **Art (decided):** the component icons rendered from the gate's own model pieces, and new icons for the velarium chunk, velarium ore, crude velarium, stable velarium, unstable velarium, velarium plates, liquid velarium, the velarium crystal, and the velarium pellet.
8. **The name (decided):** velarium (2026-12-21).
9. **Unstable velarium:** its spoil time, the 20% chance, how many pellets one unstable velarium makes (the Control Crystal's 11 and the cell's 7 are agreed), the pellet chain's amounts, the 1:1 smelting of stable velarium, the iris's 3 velarium crystals, and the optional hazard.
10. **The site's picture:** the kit carries the site's components, or a bare site picture is drawn.
11. **Quality (raised on 2026-12-21, in progress):** how quality scales the gate, its components, the dialing console, the gate power cell, and the iris. Today the finished gate keeps the construction site's quality and health percentage (README, "Site delivery and assembly"). The rules follow vanilla Factorio, measured in 2.1.25 (a headless probe of `LuaQualityPrototype` and per-quality entity figures): most multipliers are 1 + 0.3 per level (×1.3, ×1.6, ×1.9, and ×2.5 for legendary, level 5); machines work faster at the same power; generators, reactors, locomotives, and thrusters give more power and use fuel as much faster; accumulators hold ×2 to ×6; fuel value never changes; spoiling items keep ×1.3 to ×2.5 longer; and a building's quality comes only from the item placed.
    - **No modules in the gate (the user, 2026-12-21):** it keeps `module_slots = 0`.
    - **Agreed (2026-12-21):** the gate's heat store is not affected; the gate power cell keeps its energy and lasts longer (×1.3 to ×2.5 spoil time); unstable velarium lasts longer the same way; the iris gets nothing; the kawoosh and the 38-minute limit never change.
    - **The gate holds, the console dials (decided by the user on 2026-12-21, replacing rule A and the console's store):**
      - **Gate quality only lengthens the connection** past the 38 minutes (the extension, below). The dialing computer stays at 2.5 s a chevron and the opening at 480 MW and 5.52 GJ at every quality. Rule A's faster dial and its 1.21 GW opening peak are dropped.
      - **The dialing console has no store** (the 3.6 GJ at up to 60 MW, and the cells, store, grid draw order, go): power cells already let a gate dial without a large plant.
      - **The console keeps, at every quality,** making its gate the planet's primary gate and checking the destination before dialing ("Watergate", SG-1 4x07; the DHD's safety protocols the SGC's computer lacks, "Red Sky", 5x05).
      - **The console's quality cuts the dial's draw:** 20% at normal, 26%, 32%, 38%, and 50% at legendary (20% × the vanilla multiplier, as an efficiency module scales; the scale is the Fable review's, picked by the user over 25 + 5% a level). It also makes the dial faster (decided on 2026-12-21): it saves 32% of the computer's 2.5 s chevron × the quality multiplier, so a chevron takes 1.7 s at normal, 1.46 s, 1.22 s, 0.98 s, and 0.5 s at legendary, and the whole dial falls from the computer's 17.5 s to 11.9 s and to 3.5 s at legendary. The user judged 0.75 s fine and 0.5 s "weird but in the right way" from the dial videos (`markup/dial-*-with-sound.mp4`): at 0.5 s the ring moves up to 4 track frames a tick on a few ticks, the sounds overlap rather than gap, and the lock is crowded. The cut applies to the dial's draw and to the upkeep (a legendary console's gate peaks at 240 MW and holds at 2.4 MW), never to the extension's 6.7 MW a minute, which stays the gate's own challenge.
      - **Voices (decided on 2026-12-21, set explicitly):** a computer dial says every call-out ("Chevron N encoded", then "Chevron seven locked"); a console dial at any quality says only "Chevron seven locked", as today. The SGC's computer is the slow one with the call-outs; a DHD dial is quick and quiet. The encoded lines (1.9 to 2.1 s) would not fit any console chevron (1.7 s at most).
      - **Motivation for a legendary console (settled on 2026-12-21):** a dial of 3.5 s instead of the computer's 17.5 s, and half the draw (240 MW peak, 2.4 MW upkeep) instead of 480 MW and 4.8 MW.
    - **Parked (the user, 2026-12-21), to come back to one at a time:**
      - **Is a faster dial worth it?** Rule A (speed and power both scale, so a legendary gate dials at 1 s a chevron and peaks at 1.2 GW, 6.6 GJ an opening) is liked, but it saves only about 10 s of a 19 s dial.
      - **A faster or shorter kawoosh with quality: postponed to v2 (the user, 2026-12-21),** as too much work for the gain now. It would go down to 1 s at legendary, by whichever animation change looks more natural.
      - **A longer connection limit with quality (decided on 2026-12-21; to adjust from player feedback):** every gate holds the first 38 minutes at the normal upkeep (about 4.8 MW), the wormhole's own life. A better gate may hold on past them for 36 minutes per quality level (36, 72, 108, and 180 minutes at legendary, level 5), fighting physics: its draw rises by 6.7 MW each minute past 38 (the user's pick, a cultural reference). The limits are 74, 110, 146, and 218 minutes. At its limit an uncommon gate draws 246 MW, a rare one 487 MW, an epic one 728 MW, and a legendary one 1.21 GW (4.8 + 6.7 × 180, the *Back to the Future* number, the Fable review's idea). A shortfall closes the connection. The dialing console's cut does not reach the 6.7 MW a minute. Past about 5 minutes beyond 38, holding on costs more than redialing: the extension buys an unbroken connection (a long train mid-transit), not cheaper travel. The lore: only enormous power held a wormhole open longer ("A Matter of Time", SG-1 2x16; "38 Minutes", SGA 1x04).
      - **The cultural number 1.21 GW** moved from rule A's dropped opening peak to a legendary gate's draw at its limit (above).
      - **Revisit after quality: the gate window and its circuit signals (the user, 2026-12-21),** including how a connection past 38 minutes shows and how a circuit can let it close.
      - **Check a legendary dial in the game first,** as a video with its sounds: the ring, the chevron lights, the call-outs, and the sounds must keep up at 1 s a chevron.
    - **Components at the site's quality (agreed on 2026-12-21):** the site's slots accept components only of its own quality, as a recipe at a quality takes only ingredients of that quality. A legendary gate needs a legendary construction kit and 345 legendary components. The kit and the dialing console are crafted in assemblers, so vanilla's rule already holds for them (a legendary console takes legendary Control Crystals). Power cells are fuel and the iris gets nothing from quality, so both are taken at any quality. Before, a legendary site took normal components, which the user found unfair.
    - **Open:** the dialing console's role (its faster dial would clash with the gate's, so that may go; its quality should raise how much more power-efficient it makes the gate).

**Feedback on the draft (2026-12-21)**

- **Velarium processing:** two furnace passes are too simple for a material this rare. Look for lore that makes the process richer. The second draft above answers it.
- **Name:** "naquadah" is the shows' word. The mod gives the material a name of its own: velarium (decision 8, picked on 2026-12-21).
- **Parts:** the counts in the table were for one whole gate. Eight big parts made in an assembler is not a realistic experience, so the first draft's parts are withdrawn. Options A to C replaced them, and the user took A's six components with a different mix at each stage (2026-12-21).
- **Towers:** plain steel instead of heat pipes is right (first draft; towers are now built at the site from structural frames).
- **Technology tree:** the user wants a picture of the whole tree, with its dependencies, before deciding. Then: the iris needs all three inner planets, and Dialing Console, Stargate Rail Transit, and a third technology need one each. Then: belts and the radio become standalone technologies before the inner planets, and each single-planet technology needs a visit to its planet rather than its science pack (the fourth draft above, agreed on 2026-12-21).
- **Decision 1, power:** look for lore that shows how a gate's cost should scale. The user's idea: opening a gate costs far more than keeping it open, so the gate first collects energy for the opening. If the store could also hold, say, 5 minutes of upkeep, a player could charge for 30 minutes to get 5 minutes of connection. Settled on 2026-12-21 by the power model above: no store without a dialing console, a dial that ramps to 480 MW, and a low upkeep.
- **Decision 2, the yardstick ship:** 4 asteroid collectors at 100 km/h, as the user gave it. Space Age states ship speed in km/s, so 100 km/s is assumed until the user says otherwise. Crushers and thrusters do not matter for the sum.
- **Decision 5, delivery (decided):** assembly waits at each stage for that stage's parts.
- **Decision 7, art (decided):** yes. The component icons are rendered from the gate's own model pieces, and velarium's icons are drawn new.
- **Next (2026-12-21):** go over the dialing console, the gate power cell, and the iris, now that the components are settled. The dialing console's resources are agreed.
- **The name (decided on 2026-12-21):** the DHD becomes the **dialing console**, a name of the mod's own (the shows call it the Dial Home Device). The technology becomes Dialing Console, and the prototype becomes `bte-sgn-dialing-console` (the mod is not yet published, so renaming breaks no saves). This proposal uses the new name; the sections on the shipped mod keep "DHD" until the rename is built.
- **Its art (decided on 2026-12-21):** design C of three draft models, the drum: a low round drum between four buttresses, seven amber chevron lenses on its rim placed as the gate's are, and a cyan centre the colour of the veil. The model is `tools/sprites/models/sgn-dhd-drum.js`. Built since: its frozen picture, its lights as its gate dials, and its heat store with a port in each side (warm at 30 °C, 16 MJ a degree, glowing from 350 °C; figures agreed on 2026-12-21). Its icon and remnants followed the same day.
- **The next big topic, the dialing console's role (marked on 2026-12-21):** its own art (done: design C, see above, with its own icon and remnants; the Control Crystal's own icon, an etched crystal blade, followed on 2026-12-21); its value, now that it comes mid-game; and Control Crystals burning out with use, as in the shows' DHD. Its store, the open cell, the order of draw, its name, and its art are agreed (2026-12-21).
  - **Crystals do not burn out (decided on 2026-12-21):** replacing them would be too much chore for too little benefit.
  - **Its value is enough (decided on 2026-12-21):** with its store, a gate dials without a 480 MW plant, and it dials faster, cheaper, and safer. It needs nothing more.
- **Scenario film:** the user wants a GIF of automation scenario 2, the robots kept out of the kawoosh and rebuilding after it. A first GIF placed chest ghosts in the zone during the dial: with the circuit all 10 robots survived, and without it 9 of 10 died. The user asked for it without ghosts, only rebuilding what stood in the zone from the start. Refilmed so (`markup/kawoosh-robots.gif`, not committed): both sides keep all 10 robots, because the kawoosh lasts 1.5 s and robots set out for the new ghosts only after it. The circuit matters only for robots already in the zone when the kawoosh fires.
