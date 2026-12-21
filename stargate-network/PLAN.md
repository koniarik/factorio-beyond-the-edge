# Beyond the Edge: Stargate Network — Plan

This is the planning document for `bte-stargate-network`. Everything here is a proposal until it ships. Shipped behaviour lives in [README.md](README.md) and [`docs/`](docs/).

The mod started as a copy of `bte-stargate` 0.1.2 ([`../stargate/`](../stargate/)). Until a feature below ships, the copied code still behaves like `bte-stargate`. Player requests collected for `bte-stargate` are in [its plan](../stargate/PLAN.md).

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

- **DHD (`bte-sgn-dhd`):** an optional building. **Shipped** in 0.1.0 with placeholder art (the base game's accumulator); its own sprite waits for the sprite renderer (`tools/sprites/`, which needs `npm install --no-package-lock` there). A frozen DHD works like none.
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
  - Outputs: the time the connection has been open, in ticks, and the IDC received from the dialing side.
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
- **IDC:** the dialing gate's circuit input can send an IDC value across the connection. The receiving gate outputs the IDC it receives, and the receiving side's own circuits decide whether to open.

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

### Postponed: Gates on Space Platforms

Not in the first release. Space Age forbids vehicles and rolling stock on space platforms, so a platform gate would carry only characters. The rules found so far:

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
    - *Platform states:* travelling, the gate has no address and cannot dial or be dialed. Arriving, it becomes the planet's primary gate (polled through `space_location`, since scripts can move platforms without an event). Leaving orbit closes connections under the cut rules. A deleted platform removes its gate with no blast. The hub's death ends connections; no gate blast ever damages the hub. The building has plain health against asteroids.
    - *Blasts:* centred about 3 tiles in front of the door, sparing the hub and the gate; destroyed buildings leave ghosts, which the platform rebuilds from the hub. The 38-minute overload is the planet's blast, and does not spare the hub.
    - *Engine limits:* vehicles, rolling stock, and rails cannot exist on platforms (gravity 1); players on a platform are seated in the hub; only inserters reach a hub natively; there are no robots on platforms.
  - **Open decisions:**
    - The kawoosh without an iris: it bursts out of the door and destroys a fixed zone in front of it, ghosts rebuilt by the platform (recommended, so a ship gate works before the iris), or the building destroys itself at the first lock.
    - A **Standby** switch, so a player's own ship parked over Nauvis does not take every incoming Nauvis dial.
    - Balance: six turbo slots into a hub bypass rockets (360 items a second); accept it, or cap ship slots.
    - Riders of an arriving car or tank: die (recommended) or are thrown into the hub. Biters arriving: break out onto the deck (recommended) or are destroyed. Other forces' players: refused at the origin (recommended first), or a boarding party on the deck.
    - Whether a stray belt item destroys an unconnected building, or its slots just stay unlinked (recommended).
    - Ship precedence over ground gates and among ships, a DHD linked to a ship gate, a Storage connected signal, the technology (a Shipboard Stargate after Experimental Gates is suggested), how it is built (a kit and site fed from the hub, mirroring the ground gate), and power: 8 GJ and 1 GW are more than an early platform holds.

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

### Proposal: Naquadah, Gate Parts, and Technologies (drafted on 2026-12-21, open)

A draft that answers the two sections above together, since the parts are made from naquadah. Nothing here is agreed. Every amount is a first guess to balance in the game. The decisions it needs are listed at the end.

**Naquadah**

- **Asteroid chunks only:** a fourth chunk kind, the **naquadah chunk**, joins the metallic, carbonic, and oxide chunks. There are no larger naquadah asteroids, so no turret or damage balance changes. Space Age adds promethium the same way, as a fourth kind in its spawn tables (`asteroid-spawn-definitions.lua`, the fourth ratio entry).
- **Where:** on the three routes from Nauvis (to Vulcanus, Gleba, and Fulgora), spread along the whole route, at a small share of the route's chunks. None near Aquilo or beyond: by then players have all they need.
- **Crushing:** an asteroid crusher turns 1 chunk into 5 naquadah ore in 2 s, returning the chunk 30% of the time, as Space Age's basic crushing recipes do. The technology that unlocks it is the first in the tree (below).
- **Smelting, in two passes (as steel is):** any furnace smelts 5 naquadah ore into 1 crude naquadah (6.4 s), then 1 crude naquadah into 1 naquadah plate (3.2 s). Stone, steel, and electric furnaces all work, so the ore can be smelted on the ship or on the ground.
- **Tuning the yardstick:** the share of naquadah chunks is set by a game probe, not by hand. A defined basic ship (its collectors, crushers, and speed are a decision below) flies round trips between Nauvis and each inner planet. The share is set so that 10 round trips bring home one gate's naquadah plates.

**Gate parts**

Each part is made in an assembling machine from its own recipe. The construction site takes only these parts. Their counts follow the art: the ring is 36 castings, and the track 33 tiles. Each part's stack size divides its count, so the site's slots hold exactly the bill, as they do now (`prototypes/construction.lua`).

| Part | Per gate | Stack (site slots) | Made from (first guess) | Weight |
| --- | --- | --- | --- | --- |
| Ring casting | 36 | 12 (3) | 8 naquadah plates, 10 steel plates, 2 low density structures | 50 kg |
| Chevron | 9 | 9 (1) | 4 naquadah plates, 5 processing units, 4 lamps, 2 electric engine units | 50 kg |
| Glyph track tile | 33 | 11 (3) | 1 naquadah plate, 5 steel plates, 1 electric engine unit | 20 kg |
| Capacitor bank | 3 | 1 (3) | 20 accumulators, 10 processing units, 20 copper cables | 200 kg |
| Gate housing | 2 | 1 (2) | 100 steel plates, 50 refined concrete, 20 electric engine units, 10 processing units | 500 kg |
| Gate tower | 2 | 1 (2) | 60 steel plates, 20 pipes, 10 processing units | 250 kg |
| Deck section | 8 | 4 (2) | 50 refined concrete, 10 steel plates | 250 kg |
| Circuit unit | 2 | 1 (2) | 20 processing units, 5 radars, 10 copper cables | 100 kg |

- **Site slots:** 18, against 11 now.
- **Naquadah per gate:** 36 × 8 + 9 × 4 + 33 × 1 = 357 plates. That is 1,785 ore, from 357 chunks crushed, or about 250 chunks collected, since 30% come back from the crusher.
- **Weight per gate:** 7,210 kg of parts and the 1,000 kg kit, so 9 rockets for a gate built from parts made on Nauvis. A player can instead ship naquadah plates and make the parts on the far planet.
- **Two gates, the least a network needs:** 714 naquadah plates (20 round trips by the yardstick) and 18 rockets.
- **Nauvis materials, kit included:** 1,025 steel plates, 600 refined concrete, 175 processing units, and 91 electric engine units per gate. For comparison, a rocket silo takes 1,000 steel plates, 1,000 concrete (plain, not refined), 200 processing units, 200 electric engine units, and 100 pipes.
- **The construction kit:** it stays the item placed to make the site, under its published name. Its recipe becomes cheap Nauvis items (100 steel plates, 100 refined concrete, 20 processing units), since the parts now carry the cost.

How the stages show the parts going in (`tools/sprites/lib/stargate-parts.js`, `STATES`):

| Stage | Ring standing | What it adds |
| --- | --- | --- |
| Construction site | 90° (9 castings, 8 track tiles) | The deck sections around the pit, the front capacitor bank, and the two circuit units |
| Stage 1 | 130° (13 castings, 12 track tiles) | The two gate housings, bare |
| Stage 2 | 180° (18 castings, 16 track tiles) | The two gate towers, clad |
| Stage 3 | 240° (24 castings, 22 track tiles) | The west capacitor bank, and the pit's sides |
| Stage 4 | 310° (31 castings, 28 track tiles) | The housings finished, and the east capacitor bank |
| Stage 5 | 360° (all 36 castings and 33 tiles) | The towers finished, the deck over the pit, and the hoses |
| Finished gate | | The finishing details only |

- The chevrons go up with the ring: each stands once the castings under it do.
- The heat port boxes and the control cabinet stand from the site on. They come with the kit, not with a part.
- The site still takes the whole delivery before the 60 s assembly starts. The table only says which part each picture shows.

**Technologies**

| Technology | Requires | Science packs | Unlocks |
| --- | --- | --- | --- |
| **Naquadah Processing** (new) | Space Science Pack | Automation, Logistic, Chemical, and Space | The naquadah chunk's crushing, and both smelting recipes |
| **Experimental Gates** | Naquadah Processing, Low Density Structure, Electric Engine, Electric Energy Accumulators, Lamp, and Radar | Automation, Logistic, Chemical, and Space | The construction kit, the eight gate parts, and the dialing computer |
| **Dial Home Device** | Experimental Gates, Carbon Fiber, and the Metallurgic, Electromagnetic, and Agricultural Science Packs | As Experimental Gates, with Metallurgic, Electromagnetic, and Agricultural | The Control Crystal and the DHD |
| **Stargate Rail Transit** | Experimental Gates | As Experimental Gates | Train station mode |
| **Stargate Iris** | Dial Home Device and Cryogenic Science Pack | As Dial Home Device, with Cryogenic | Building the iris at a gate |

| Recipe | Made in | Ingredients (first guess) |
| --- | --- | --- |
| Control Crystal | Electromagnetic plant | 5 naquadah plates, 5 holmium plates, 5 processing units |
| DHD | Assembling machine | 8 Control Crystals, 20 naquadah plates, 20 tungsten carbide, 20 carbon fiber, 50 refined concrete |
| Iris (at the gate's fitting site, 60 s) | | 100 naquadah plates, 100 lithium plates, 50 steel plates, 10 processing units |

- **Early items per planet:** tungsten carbide (Vulcanus, made in an assembling machine before the foundry), holmium plates in the Control Crystal (Fulgora), carbon fiber (Gleba; it does not spoil), and lithium plates (Aquilo). Carbon fiber is the latest of the three: it is made in a biochamber, after the Carbon Fiber technology.
- **What moves:** the gate no longer needs quantum processors, the Fusion Reactor technology, the level 3 modules, tungsten plates, holmium plates, superconductors, or supercapacitors. Its technology no longer needs the four planets' science packs, nor Production and Utility. The iris no longer needs the Promethium Science Pack.
- **Tests and manual:** the bill tests (`tests/mods/bte-stargate-network-bill-test`), `tests/prototypes.py`, the README's Technologies and Construction sections, and the README icons change with it. Sites already placed in a save keep their old filters until a migration empties them: it spills what was delivered beside the site and filters its slots for the parts.

**Decisions this needs**

1. **Power for an early gate:** the gate draws 1 GW while open and stores 10 GJ (`docs/power.md`). A base that has just reached space rarely has 1 GW. Options: keep it, so the first gates open only for short connections; lower the upkeep for gates without a DHD; or scale the upkeep with distance.
2. **The basic ship for the yardstick:** its collectors, crushers, thrusters, and speed, so the probe can be built.
3. **DHD timing:** "one item from each planet" means a DHD after all three inner planets (as drafted). Or it can need only the planet where it is built, so the first DHD comes earlier.
4. **Rail Transit:** right after Experimental Gates (as drafted, since trains are built on Nauvis), or after the DHD as now.
5. **Delivery:** the whole delivery before assembly (as drafted, as now), or assembly that waits at each stage for that stage's parts.
6. **Parts:** eight parts as drafted, or fewer, larger ones (for example a ring segment of 30° instead of 36 castings).
7. **Art:** icons for the eight parts rendered from the gate's own model pieces, and the naquadah chunk, ore, crude naquadah, and plate icons drawn new.
