# Stargate Network: Runtime Tests

```sh
./stargate-network/tests/run-runtime-tests.sh
```

The runner:

1. Packages the mod and checks that the ZIP holds no `tests/`, `docs/`, or `__pycache__/` folder and no `.py`, `.pyc`, or `.sh` file.
2. Smoke-tests a fresh save with the package alone.
3. Runs `stargate-network/tests/mods/bte-stargate-network-runtime-test` in a headless save.
4. Runs the dialing, address, and overload tests (below).

Space Age is required, so there is no base game pass. Aquilo frost, the pentapod strafer, zero gravity, and spoilage are always tested.

The prototype tests (`tests/run-prototype-tests.sh`) also check Stargate Network with `stargate-network/tests/mods/bte-stargate-network-bill-test`, which replaces the construction bill the way an overhaul mod would. They check it with `stargate-network/tests/mods/bte-stargate-network-planet-test` too, which adds three planets. Their addresses must match an independent Python version of the hash in `tests/prototypes.py`.

The runtime helper's `data-final-fixes.lua` shortens the build to 240 ticks, gives the site one spare unfiltered slot, and shrinks the gate's power figures ([architecture.md](architecture.md)). The pass marker is `STARGATE_TEST_PASS`. Failures use `error("STARGATE_TEST_FAIL: ...")`.

### Keeping steps independent of timing

Each step is `{ticks, function}`: it runs that many ticks after the previous one. Gates scan every 3 ticks and check power every 60, so a fixed wait can land a tick or two either side of an event depending on the tick the step starts on. Rules:

- A step that checks something happening (an arrival, a train stopping at a signal) adds `ready = function() ... end`. It runs once its ticks have passed and `ready()` holds, or `STEP_GRACE_TICKS` (900) later, when its own checks report what is wrong.
- Measure things that keep moving (a car driving out) on the tick they happen, not after a fixed wait.
- Judge a dip by when it ends and how much it cost, not by an average over a window whose length depends on timing.
- Clean up a case over the whole gate, ring included, so a leftover carriage cannot hold the next train.

To check, insert an empty step (`{N, function() end},`) at the start of `steps` and run the suite for several `N` (such as 1, 7, 29, and 59). Every run must pass.

## What it verifies

**Construction**
- Slot filters, and each material takes exactly its amount and no more.
- An incomplete delivery waits. A complete one is consumed, and the assembling gate replaces the site in place (position, health fraction).
- A stray stack in the spare slot is spilled.
- The assembling gate shows its six phase pictures in turn and has a progress bar. The finished gate replaces it.
- Mining a half-filled site returns the kit and the delivery. Neither gate can be mined.
- A destroyed gate leaves the finished gate's remnants. A destroyed site leaves the pit, and an assembling gate destroyed in each of its twelve pictures (six stages, then the same frozen) leaves its stage's wreck: the pit for the site and stages 1 and 2, the half ring for stages 3 and 4, and the finished gate's for stage 5. This failed before the stages had wrecks of their own.
- A gate snaps to even coordinates, a rail to odd ones.

**Gates and power**
- `bte-sgn-rail-transit` unlocks station mode.
- **Test links:** this suite places most gates on one surface, which the planet rules forbid. Its remote `pair(a, b)` sets a test link: gate `a` dials gate `b` directly, skipping the planet rules, and still charges and dials as usual. Re-linking an open gate switches it to the new gate at once, as Stargate 0.1's pairing did, and a re-link is refused while a train passes through. The planet rules have their own test (below).
- Both connected gates form their veils, show yellow lamps while forming, and are lit while connected. The receiving gate needs no power.
- A connection ends when the receiving gate is destroyed.
- Gates open when on, powered, linked, and allowed by their circuit condition.
- No wire reaches the gate itself: `can_wire_reach` is false from a combinator beside it, and a player-origin `connect_to` with a reach check is refused. The circuit condition is wired at the Control post instead, and a Control post's script wire cut by the test is remade within one update.
- Power sharing (`SHARE`: three gates beside a 300 MW load with 100 MW spare).
- Steady-draw mode, on poles and on a global electric network without poles, including the window's power figures. Direct gates and empty switched-off gates leave `storage.active_gates` and rejoin it when power falls short.
- On Aquilo an unheated gate freezes, stays closed, and does not charge. It shows its shared base frost and frozen upper arch.
- A cold site carries the gate's heat store, at 15 °C, and its frozen picture, but still takes materials. Heat pipes thaw both. With its heat cut off and its store set to 500 °C, the filled site is built into a gate that keeps that one store at about 500 °C and is not frozen. Removing the gate removes its store.
- On Vulcanus, where nothing needs heating, a gate has a heat store all the same and never freezes. It draws no heat glow while cold, full strength at 1,000 °C, half at 675 °C, and none below 350 °C. Removing the gate removes its store and glow.
- No arcs (beams) are drawn while a gate charges, dials, locks, forms its veil, or stands open.

**Travel** ([portal-transit.md](portal-transit.md))
- A character in the portal goes through the limbo surface to the front of the receiving gate and runs out of the ring. The test uses a bare character entity, since headless runs have no player. The spectator view is untested.
- The character keeps partial health, armor equipment shield and battery charge, rare quality items, spoilage, item tags, partial ammo magazines, and tool durability.
- Deleting an origin surface while a traveller is in limbo recovers cleanly onto a valid surface.
- A completely blocked arrival at the receiving gate falls back to the dialing gate. It never forces placement onto water or obstacles.
- A car, a biter, and a pentapod strafer travel A to B and are inactive in limbo. The car triggers by its centre, even when hugging the side barrier. A car whose centre sits just outside stays. The car arrives facing south with its fuel, at the mirror image of where it went in (2.2 tiles east in, on the west side out, kept a margin from the side blocks), and drives out. It runs over a character standing where walkers stop, as any car does.
- A crewed tank and a piloted spidertron cross to another surface with everyone seated. The spidertron walks out.
- An arriving spidertron cannot re-enter the gate it came out of for 60 ticks. It may enter other gates, another spidertron may enter that gate, and a tank is never held. The hold's end is checked in the last step.
- Direct-mode gates cut short of power return to the adaptive request. The once-a-second check finds the shortage within 60 ticks, at a moment that depends on the tick the case starts on. From then, the factory dips for about five ticks (seen: 0.91, 0.59, 0.73, 0.89, 0.94). It must be fully fed again within 10 ticks and lose under 1.5 ticks of its draw. An average over the whole step depended on that start tick and failed when earlier steps moved it.
- Gates off the grid, or on a network with no generation, stand unlit (body variations 13 to 16). Once power arrives the gate charges with red lights. Lamps are yellow while the gate dials and while the veil forms, and aqua once it settles. The discharge takes 60 ticks: about half the ignition cost is spent after 30 ticks.
- New gates are named after their planet with distinct numbers (`Nauvis gate N`). The GUI, including the station's train stop window being replaced by the Stargate window, is untested because headless runs have no player.
- Characters and vehicles still travel through station-mode gates, even with wagons on the rails. On a single-track gate they step out beside the rail, on the side opposite to the one they went in on (west for one that went in on the centre line). On a double-track gate they walk down the clear centre strip between the rails.
- Construction sites cannot be placed by hand on a zero-gravity surface. A scripted zero-gravity gate refuses a car.

**Trains** ([railway.md](railway.md))
- Station mode lays rails, a named station, and its signals.
- A crewed train with cargo, fluid, a group schedule, and its next stop crosses surfaces through two-track gates. A train pushed by hand crosses through single-track gates.
- A mode change is refused with a train on the rails.
- New and upgraded gates connect their stop to the last rail inside the north edge. An upgrade keeps the existing stop's unit number.
- A train in automatic mode waits at the closed entry signal while the gate is off or the partner's exit block is occupied. Each entry signal has its wired switch.
- Carriages that do not fit at a partner are smashed, including the last one sent when it stops still in the ring.
- An automatic train inside a gate whose partner cannot receive stops at the edge instead of driving into the ring. It is sent once the gate is linked and arrives in automatic mode.
- A train driven by hand into a closed gate is not taken.
- Mirrored lanes: a right-hand gate sends a train driven by hand to a right-hand, a left-hand, a single-track gate, and one that is not a station. It comes out on the mirrored lane (x -1) of the first two: the arrival lane, and the left-hand gate's departure lane. At the other two it is wrecked there, each carriage leaving remnants on that lane and its driver thrown clear at the far gate. An automatic train for a single-track gate is held at the entry signal and nothing of it comes out. This failed before the rule, when trains came out on the far gate's arrival lane. The other train tests send from left-hand gates (departure lane at x -1) to left-hand ones (arrival lane x 3), so the far side's branches and stops stay at x 3.
- A long automatic train comes round a U-turn into a gate, its tail further north than its head (chain case 6). It goes in at speed and gains speed as the whole train would, never standing still for a tick. It does not move like its locomotive alone once that is out.
- An automatic train heading for the gate's station crosses the edge at speed, gathers speed through the ring, and arrives coupled at least as fast.
- A train that has reserved its way through the green entry signal, when the gate closes before it arrives, waits at the closed gate: the connection ends at once.
- A train of up to nine carriages, automatic or driven by hand at top speed, is cut when the dialing gate switches off as it starts through or partway. The hand-driven case starts on a fixed phase of the 3-tick rail check (`MANUAL_PHASE`): at 1.38 tiles a tick it moves 4.1 tiles between checks, so whether a carriage straddles the ring at the cut depended on how many ticks the steps before took (adding a step of 805 ticks made it lose none). Exactly what was through arrives, coupled; each case loses exactly its expected carriages (`lost`), only one crossing the horizon; and the rest stays at the dialing gate, stopped and short of the ring plane. One case cuts with two carriages through and the next straddling the plane, and loses just that one; the hand-driven case loses its locomotive. The run logs each case's counts. Switching only the receiving gate off changes nothing (it needs no power), so it arrives whole. Every carriage appears behind the partner's veil. This failed when the part already out drove away faster than the rest was fed in (a seven-carriage train from a save, whose last two wagons came out loose).
- An arriving train drives itself while still arriving and stops at a red signal beyond the partner.
- It takes a branch right after the partner when its path needs one.
- A train pushed by its rear locomotive, coming out six wagons first, takes that branch too, led by a tug. No tug is left afterwards.
- The wagons still going in after their locomotive keep a locomotive facing in (the departure tug).
- A red signal and a standing wagon just beyond the partner, too close for the train: the locomotive comes out and survives, and the rear is wrecked.
- Track broken beyond the partner (no path): the train is pushed out to the rails' end.
- A train with a locomotive at each end, scheduled back through a single-track partner, turns there. It is taken again at once as it reaches the ring instead of standing there with no path.
- Chained gates (each case on fresh surfaces, the train released once every gate is open):
  - A 31-carriage train goes through four gate pairs in a row. On each surface the track loops round from one gate's exit into the next (laid with the rail planner's extensions). The train enters each next gate while its tail still comes out of the one before, with three transfers running at once. It arrives whole, coupled, and heading for its stop.
  - Through two pairs, a train pushed by a locomotive at its rear and a train driven by hand go on the same way.
  - A train whose next stop is not the gate its track leads into, or one driven by hand into a closed gate, jams there and its rest is wrecked. No transfer is left running and nothing is left at the first gate.
- Supersonic modded 5-carriage trains (`max_speed = 9.0`, `braking_force = 200`, hyperfuel) enter cleanly and stay coupled across an immediate 180° curve right outside the partner gate's edge. This covers automatic trains with an empty gate wait condition across staggered 3-tick arrival phases, and trains driven by hand at 6.5 tiles/tick.
- Carriages are taken only once behind the veil. Arrivals land behind the partner's veil.
- The opening animation stops as the veil companions appear, so the two never draw together.
- A double-headed train pulls only with its forward locomotive.
- `trains_limit = 0` holds automatic trains in `destination_full` until raised.
- Cloning across surfaces keeps rolling-stock quality, burner progress, equipment shield and battery charge, cargo wagon bar and slot filters, quality items, spoilage, item tags, partial ammo, tool durability, `500 °C` fluid temperature, artillery shells, and temporary stops. It drops source-surface rail records.
- Destroying a station gate mid-transfer throws a driver on its rails clear. Surviving carriages on both sides return to automatic mode.
- Expired `rail_guard` entries are pruned.
- A removed gate leaves no rails behind.

## Dialing test

The runner then runs `stargate-network/tests/mods/bte-stargate-network-dialing-test`, for up to 12,000 ticks, with the shipped dialing figures (7 chevrons of 150 ticks, 10 % extra energy) and a small capacitor. Gates stand on Nauvis, Vulcanus, Gleba, and Fulgora. It checks:

- The oldest gate on a planet is its primary gate, and a dial reaches it, not a younger gate there.
- The kawoosh at both gates of the first dial destroys a character, a car and its driver, an iron plate on the ground, a belt, a wall, a landmine, and a rock at Nauvis, the belt and wall leaving ghosts, and a character and a biter at Vulcanus. Characters past its 12 tiles and beside the ring, a belt past the zone, and a building placed by no item (standing in for another mod's hidden part) survive. The gates' state signals read right halfway through the dial, at the lock (the kawoosh's 90 ticks counting down), once connected, a tick after a connected gate is switched off, and a tick after a gate is switched off before its first chevron. An indestructible wall in the zone survives a later dial. The main runtime suite turns the kawoosh off (`kawoosh_reach = 0`).
- Every sound the dial and the DHD play resolves (`helpers.is_valid_sound_path`). Headless runs cannot hear, so the gate logs what it plays (`record_sounds` and `sounds` in the test interface). The first dial's sounds come in order on both gates, each chevron's clunk within 4 ticks of its chevron. A DHD dial spins seven short spins, starts one short rumble, and speaks only the lock.
- The dial starts at chevron one, encodes chevron four halfway, and locks after seven chevrons (1,050 ticks). Halfway, three chevrons are lit on the dialing gate and on the gate it dials, and none on another gate there. Once connected, all seven are lit at both ends, and they go dark when the gate is switched off or a dial fails at chevron seven. The store then holds what an even draw of 80 % plus the 0.5 % a second leak leaves (about 15 %).
- Both gates form their veils. The dialing gate opens, and the receiving gate shows its horizon but does not send.
- A character entering the dialing gate arrives at the receiving gate. One entering the receiving gate is destroyed.
- While Nauvis and Vulcanus are connected, no other gate on either planet dials. A gate on Gleba dialing Vulcanus fails at chevron seven ("busy") and loses the energy it drew.
- Switching the dialing gate off closes the connection. Of two dials starting together, the older gate locks first, and its incoming connection cancels the other's dial on its destination planet.
- Of two dials to one planet completing on the same tick, the older gate wins and the other will not lock.
- A planet signal on the circuit input dials that planet. Six glyph signals valued 1 to 6 dial the planet they spell, and changing the destination closes the old connection.
- A character that comes through the back of a ring does not travel at a dialing gate and is not destroyed at a receiving gate. One fast enough to be seen in front of the portal and then behind the plane still travels.
- A traveller just out of the receiving gate survives being placed back in its portal; after the guard it is destroyed.
- A rebuild (the configuration change handler) keeps a connection. A gate of another force reaches the player's primary gate.
- A dial switched off at chevron four keeps the energy it had not drawn, with no failure. A dial to a planet with no gate fails ("no-gate") and loses its energy.
- Destroying the oldest gate makes the next oldest the primary.
- The ring's track (scripts/ring.lua): through a DHD dial it shows more than 20 frames, turning both ways, and comes to rest at frame 0 with both halves drawn. The prototype tests check its three animations of 66 frames, the mod data, and that no per-planet origin pictures remain. Its look is checked in graphics screenshots, not here.
- DHD: the first of two DHDs beside a gate links to it and makes it the primary gate before an older one; the second stays unlinked, each with its status. A DHD refuses a busy planet at once, with no dial and no energy spent. A DHD dial locks after seven chevrons of 45 ticks and draws 80 % / 1.1. The dome refuses glyphs that are no address and sets the destination from an address. Through a DHD dial, the text for the window's call-out line (`Dhd.callout_text`) runs from "Chevron one encoded" to "Chevron seven locked", each once and in order; the window itself was checked in a graphics screenshot (December 2026). Removing the DHD gives the gate the unlinked one, and removing both makes the oldest gate primary again. Not covered: a frozen DHD (headless Aquilo heating is not built), a cloned DHD, linking by distance among several gates, and the keypad window (headless runs have no player).
- A gate does not dial its own planet; the "does not dial" checks first assert the gate is full.

Energy checks start from the charge measured when each dial begins: forcing a store with the `set_charge` remote upsets the power bank's accounting of a gate in direct mode, so the gates charge themselves.

Its pass marker is `STARGATE_DIALING_TEST_PASS`, and failures use `error("STARGATE_DIALING_TEST_FAIL: ...")`.

## Kawoosh test

The runner then runs `stargate-network/tests/mods/bte-stargate-network-kawoosh-test`, for up to 6,000 ticks, with the shipped kawoosh and the runtime test's small capacitor and 63-tick dial. Two gates on lab surfaces are linked in station mode. One automatic train waits at the built-in entry signal, inside the zone; a second waits behind it at a chain signal at the README's minimum, 8.5 tiles past the gate's south edge. It checks that the lock destroys the first train, its wagon, and the rails in the zone, leaving ghosts, and spares the second. Once the kawoosh is over, the test revives the dialing side's ghosts, as robots would. It checks that the entry signal stays red while the receiving gate's exit rails are still ghosts, and while only their first piece is rebuilt, with the gate's status line saying why, then revives the rest; the second train then goes through and drives on whole to a far stop, every carriage past the zone, the dialing gate's **Train passing** output reading 1 during the transfer and 0 after it. Then the receiving gate's iris is fitted and closed, and the arrived train is cleared from its one rail block. A train driven by hand goes through the red entry signal and is destroyed at the iris; an automatic one waits at the red entry signal, with the far-iris status line, and goes through once the iris opens. Its pass marker is `STARGATE_KAWOOSH_TEST_PASS`, and failures use `error("STARGATE_KAWOOSH_TEST_FAIL [phase]: ...")`.

## Iris test

The runner then runs `stargate-network/tests/mods/bte-stargate-network-iris-test`, for up to 8,000 ticks, with the runtime test's small capacitor and 63-tick dial. Two gates on lab surfaces are linked. It checks:

- A fitting site stands behind each gate, one at a time; a part of the bill does not start the build; a full site is used up, an overfilled one returning its 90 surplus quantum processors beside it; the iris builds over 60 s (halfway at 30 s) and is then fitted, open.
- Closed from the window, the iris is fully closed 90 ticks later, and outputs Iris closed.
- A fully closed iris blocks its gate's kawoosh (a character and a wall in front survive), while the open far gate's kawoosh kills. Switched open at the lock, the iris stays shut while the kawoosh lasts behind it, and the gate's kawoosh output still counts down.
- A dialing gate behind its own closed iris stays connected with its wormhole formed, does not send, and its status line says so; opened, it sends.
- The Iris signal on the receiving gate's circuit input closes its iris.
- A gate's outputs as a save from before IDC's removal left them (the critical countdown in slot 10, nothing recorded) have slot 10 cleared on the next write. This failed before `write_outputs` cleared the old slots with no record of what is shown.
- Behind its own closed iris, the gate still draws its upkeep, and a traveller in its portal is not sent.
- A traveller arriving through the closed iris dies, and the dialing gate's status line says the far iris is closed; once the signal is gone and the iris open, the next arrives.
- A site holding materials outlasts its gate, cannot be destroyed, and is taken over, with its contents, by the next gate built there.

The kawoosh test covers trains at a closed far iris: one driven by hand is destroyed, and an automatic one waits at a red entry signal, with its status line, until the iris opens.

Not covered: a chained train handed over into a closed far iris, a far lane blocked while its iris is closed, an iris closing mid-train, a partly closed iris, a fitting site mined to cancel, and mixed-quality deliveries.

Its pass marker is `STARGATE_IRIS_TEST_PASS`, and failures use `error("STARGATE_IRIS_TEST_FAIL [phase]: ...")`.

## Belt test

The runner then runs `stargate-network/tests/mods/bte-stargate-network-belt-test`, for up to 3,000 ticks, with the runtime test's small capacitor and 63-tick dial and the shipped kawoosh. Two gates on lab surfaces each have belts at their front. It checks:

- A turbo belt into slot 1 makes it send at the turbo tier, a fast belt out of the far gate's slot 6, its mirror image, makes it receive, and an express underground belt's exit sends at the express tier. Each slot gets a run.
- Before the connection, the feed belt backs up and nothing arrives.
- The kawoosh destroys the player's belt at the slot, but the slot and its run remain. The test then revives the ghosts, as robots would.
- Open, the slots are linked and items arrive at the far gate's mirrored slot, each lane's items on the same lane (iron on the left, copper on the right). A sending slot with nothing opposite stays unlinked.
- A closed far iris unlinks them and stops the items; opened, they are linked again; switched off, the gate unlinks them.
- Each slot in use draws five conveyor tiles, the top one stretched into the ring's opening, and the studded edge strips beside the slots in use (five edges of five tiles for slots 1, 2, and 6).
- The receiving gate's sending slot stays unlinked: travel is one way. An underground belt's entrance pointing in sets up no slot.
- A mined belt clears its slot and run, spilling what was on it. One lane of station mode takes the middle slots and leaves slot 6; station mode off gives slot 3 back. A belt turned by a script turns its slot round within 30 ticks.
- A gate removed takes its runs and pictures. At the far gate, a belt destroyed with no ghost clears its slot, and one that leaves a ghost keeps it until the ghost is removed.
- On Aquilo, a cold gate's slot draws the belt's frost (Space Age's frozen belt patch) over its five tiles while the gate is frozen. Warmed, the frost is hidden. Without it, a frozen gate's slots showed bare belt.

Not covered: frost on a slot laid while the gate is already frozen, and on a slot whose belt waits as a ghost; a slot rotated, flipped, or fast-replaced by a player, a lane splitter, belt tiers from other mods, both irises closed at the lock, a configuration change, and many gates with belts at once.

Its pass marker is `STARGATE_BELT_TEST_PASS`, and failures use `error("STARGATE_BELT_TEST_FAIL [phase]: ...")`.

## Overload test

The runner then runs `stargate-network/tests/mods/bte-stargate-network-overload-test`, for 2,000 ticks, with the limit shortened to 600 ticks (warnings from 300) and the critical phase to 180, a 63-tick dial, and a small capacitor. The receiving gate is switched off, so its output must clear without polling. It checks that both gates output about 120 for `bte-sgn-open-ticks` on red 120 ticks after connecting, nothing on green, and that the gate does not count as wired by its own output; that the gate is not critical just before the limit; that past it the dialing gate is critical, glowing with heat at full strength on Nauvis (`bte-sgn-gate-heat`), indestructible and unminable, outputs the ticks left, and its window says so; that switched off and struck for 10^9 it still stands, stays connected, and shows its heat glow; that once the critical time is over it is destroyed with its heat glow, the receiving gate survives and is freed, and its output clears; and that 240 ticks later a wooden chest 20 tiles from the dialing gate has been destroyed by the blast. Not covered: the alerts and the status countdown (headless runs have no player). Its markers are `STARGATE_OVERLOAD_TEST_PASS` and `STARGATE_OVERLOAD_TEST_FAIL`.

## Automation test

The runner then runs `stargate-network/tests/mods/bte-stargate-network-automation-test`, for 36,000 ticks, with the limit shortened to 600 ticks and the critical phase to 180, a 3.5 s dial (longer than the iris's 1.5 s close, as a real dial is), and a small capacitor. Each scenario of [PLAN.md, "Automation"](../PLAN.md) is built as a player would, from vanilla parts and the gate's outputs at its Status post:

- **Timeout:** the gate's **Engage when** condition, open ticks below 400 read through a red wire from its Status post to its Control post, closes the connection after 395 to 440 ticks, every time, so it never goes critical.
- **Robots without an iris:** the gate's own logistic network holds its building materials only while a decider combinator on the gate's outputs says it is safe (no chevron lit, or connected, and no kawoosh left). Two bulk inserters fill its storage chest while safe and empty it while not. A ghost placed during the dial waits, the kawoosh destroys a chest in its zone and leaves a ghost, and robots rebuild both afterwards, with none lost.
- **With an iris:** each gate's decider closes its iris while it dials or is dialed and while its kawoosh lasts. Nothing in either zone is destroyed, belts and all. Items flow from a sending slot to the far receiving slot, and stop once the gate closes and is switched off.
- **Two gates on each planet:** on Vulcanus the rail gate is the older, but a constant combinator gives the belt gate the Primary signal, so Nauvis's belt gate reaches it. While it holds the connection, Nauvis's rail gate cannot dial. Once it has closed and the signal has moved to Vulcanus's rail gate, Nauvis's rail gate reaches that one.
- **The radio:** a signal into Nauvis's Transmit post reads at Vulcanus's Receive post one tick after the connection, and the other way round, through Vulcanus's closed iris. It holds while connected, a gate never hears its own Transmit, and both Receive posts clear once the connection closes.
- **One master:** Nauvis, Vulcanus, Gleba, and Fulgora each have one belt gate with an iris. Nauvis dials each other planet in turn and sends for 200 ticks, transmitting a return signal. Each planet latches it from its Receive post and dials Nauvis back once its gate is free, and Nauvis waits for that return before its next dial. The connections come in order, six of them, no dial fails, and every gate receives items. Controllers in Lua stand in for the player's circuits, reading only the gates' Status and Receive posts and writing only through constant combinators.

The engine behaviour it relies on is in [`docs/dev/factorio-runtime.md`](../../docs/dev/factorio-runtime.md#keeping-robots-out-of-an-area-by-circuit).

Its markers are `STARGATE_AUTOMATION_TEST_PASS` and `STARGATE_AUTOMATION_TEST_FAIL`.

## Lightning test

The runner then runs `stargate-network/tests/mods/bte-stargate-network-lightning-test`, for 600 ticks, on Fulgora with its storms turned off (`lightnings_per_chunk_per_tick` 0), so that only the strikes it calls with `execute_lightning` fall. `execute_lightning` needs a surface with a lightning generator, which only a planet with `lightning_properties` has. It checks:

- that the gate gets one attractor, 12 tiles behind its centre, which cannot be destroyed;
- that a strike called on a small electric pole beside the gate goes to the attractor: the pole (100 health) stands unharmed, and the gate takes no damage. A probe without the attractor saw the same strike destroy the pole;
- that the attractor's buffer is emptied and the bank gains the whole 1 GJ, within the leak, although a substation's supply area covers the attractor and a consumer on it takes any power offered. Before the attractor's `output_flow_limit` was 0, that network took the strike within a tick;
- that a strike on the gate's front edge, 18 tiles from the attractor, is caught too, and fills a bank 0.4 GJ short of full to its capacity and no further;
- that the attractor is destroyed with its gate.

Its markers are `STARGATE_LIGHTNING_TEST_PASS` and `STARGATE_LIGHTNING_TEST_FAIL`.

## Dialing console test

`tests/mods/bte-stargate-network-console-test` runs on Aquilo, where a dialing console freezes unless its own heat store is warm. It checks:

- that a frozen console's keypad refuses to dial a real address, saying it is frozen, and leaves its gate without a destination (this failed, dialing Gleba, before the dome checked the freezing). Not covered: the frozen glyph key, address book, and Disengage clicks, since headless runs have no player;
- that a heated gate beside a frozen console gets none of its benefits: an older gate stays the planet's primary gate, a dial to a planet with no gate is not refused at once but fails at chevron seven, a dial runs at the dialing computer's speed, and the console stays dark;
- that the console, thawed while the connection is open, lights its lamp, seven lenses, six address keys, and centre lens (15 lights), and glows at 500 °C;
- that, frozen again mid-connection, it goes dark within a second and its glow goes;
- that a gate removed while its console is lit leaves no light on the console (this failed, with 15 lights left, before `remove_companions` cleared them);
- that the console's heat store goes with it.

Its markers are `STARGATE_CONSOLE_TEST_PASS` and `STARGATE_CONSOLE_TEST_FAIL`.

## Velarium test

`tests/mods/bte-stargate-network-velarium-test` runs for 1,600 ticks on Nauvis and on a space platform it creates. It checks:

- that the seven velarium recipes are locked until Velarium Processing is researched, and unlocked by it;
- that unstable velarium spoils into stable velarium in 30 minutes: a fresh stack's `spoil_tick` is 108,000 ticks ahead, and a stack set to spoil 5 ticks later is one stable velarium 14 ticks after that;
- that a legendary stack lasts 2.5 times as long, Space Age's legendary spoil multiplier (`get_spoil_ticks("legendary")` and the stack's own `spoil_tick`). These checks need Quality; the pass marker says whether they ran, and the runner requires that they did;
- that every recipe runs in its machine: 8 ore into 2 crude velarium and 5 stable velarium into 5 plates (electric furnaces), 20 separations into 160 stable velarium and some unstable velarium (centrifuges; 5 in the test save), 2 unstable velarium and 40 light oil into 20 liquid velarium, and that into 2 crystals (chemical plants), and one crystal into 100 pellets (an assembling machine);
- that 5 chunks crush into 45 ore in a crusher on the platform, since a crusher works only in space. A chunk stacks to one, so a returned chunk blocks the crusher's output until it is taken. The test takes them each tick, as an inserter would, and requires at least one back (2 came back in the test save).

Its markers are `STARGATE_VELARIUM_TEST_PASS` and `STARGATE_VELARIUM_TEST_FAIL`.

## Address test

The runner runs `stargate-network/tests/mods/bte-stargate-network-address-test` with the three test planets, for 600 ticks. It checks:

- Nauvis has its hand-picked address, and the gate window's caption and tooltip for it.
- Each test planet has an address with six glyphs. All three names hash to the same origin, so each must keep a different origin signal.
- A surface that is not a planet has no address.
- The address book starts empty in a save with no players. Building gates adds their planets, but not the surface without a planet.
- A rebuild drops a planet that no longer exists.
- Another force's book holds its own planet, and merging the forces merges the books.

Its pass marker is `STARGATE_ADDRESS_TEST_PASS`, and failures use `error("STARGATE_ADDRESS_TEST_FAIL: ...")`.

Not covered: player events (headless runs have no players), so learning from `physical_surface` rather than remote view is not tested, and seeding from charted planets (headless runs never chart).

## Seeing what is drawn

Positions logged by script can be right while the picture is wrong (the drawing glitch in [railway.md](railway.md#curved-approach-rendering-quirk)). To check what a player sees with nobody at the keyboard:

1. Write a probe mod, its directory named after its `info.json` name. It builds the scene in `on_init` on a lab-tile surface, as `tests/mods/bte-stargate-network-runtime-test` does. To use the gate's test remote interface, name the probe `bte-stargate-network-runtime-test` and copy that mod's `info.json` and `data-final-fixes.lua` (the test power source). In `on_tick`, around the moment of interest, call `game.take_screenshot({surface = s, position = p, resolution = {w, h}, zoom = 0.5, path = "dir/<tick>.png", show_entity_info = false, daytime = 0})`. Use `helpers.write_file` for the positions it should match. Take one screenshot of the empty track before anything moves, as a reference.
2. Run `./tests/factorio.sh graphics TICKS <stargate directory or ZIP> <probe directory>`. A window opens and closes by itself; leave it alone. Output goes to `~/Library/Caches/bte-factorio/write-data/script-output`, which is cleared at each graphics run. For a player's save, copy it over `base.zip` as in [Replaying a Player Save](../../docs/dev/testing-and-probes.md#replaying-a-player-save), and restore it afterwards.
3. Measure rather than eyeball. At zoom 0.5 a tile is 16 px: `px = resolution / 2 + (world - position) * 16`.
   - Convert frames to raw grey (`ffmpeg -i f.png -vf format=gray -f rawvideo -`).
   - Subtract the reference frame, since static rails otherwise dominate.
   - Sum a narrow column along the track into a profile per frame.
   - Find the shift that best matches consecutive profiles. A train at 0.34 tiles a tick moves 5 to 6 px, so any other value marks a glitch.
   - To compare one frame with logged positions, draw lines at the logged edges (`ffmpeg ... drawbox`) and look.
4. For the dial itself, `tests/mods/bte-stargate-network-screenshot-test` already films it: `./tests/factorio.sh graphics 1600 <Stargate Network ZIP> stargate-network/tests/mods/bte-stargate-network-screenshot-test` writes nine shots to `script-output/sgn/`, from chevron four to the connected gates, by day and night. It dials with the dialing computer, so every chevron is spoken. Set `USE_DHD` for a DHD dial, which needs only 900 ticks. Set `USE_IRIS` for the Nauvis gate to have an iris, closed for the dial and opening 100 ticks after the lock. The runner does not run it.
   An engineer stands in the kawoosh's zone at each gate, and a taller camera films the lock up close every 2 ticks, from 10 ticks before it to 130 after, as `script-output/sgn/kawoosh/n-NNNN.png` and `v-NNNN.png`.
   It also logs the sounds played to `script-output/sgn/sounds.txt`, for mixing a soundtrack, since a window run has its audio off. The file starts with a `film TICK` line, then one `TICK GATE SOUND` line per sound. And it films the dial: a 512 by 720 px frame of each gate every 3 ticks, from the call-outs to the kawoosh's far end, at dusk, as `script-output/sgn/film/n-NNNN.png` (Nauvis, dialing) and `v-NNNN.png` (Vulcanus, receiving). From that folder, this joins them side by side into a real-time GIF (about 2.6 MB for a DHD dial) (Homebrew's `ffmpeg-full` for `drawtext`, and `gifsicle`):

   ```sh
   ffmpeg -framerate 10 -i n-%04d.png -framerate 10 -i v-%04d.png -filter_complex "[0]select='not(mod(n\,2))',setpts=N/10/TB,scale=240:-1[a];[1]select='not(mod(n\,2))',setpts=N/10/TB,scale=240:-1[b];[a][b]hstack,split[x][y];[x]palettegen=max_colors=128:stats_mode=diff[p];[y][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" raw.gif
   gifsicle -O3 --lossy=100 raw.gif -o stargate-network/docs/dial.gif
   ```

   The manual's `docs/dial.gif` is that, with each gate labelled by `drawtext` (every other frame, at 10 per second: real time). `docs/kawoosh.gif` joins the `kawoosh` frames the same way at 30 per second, 288 px wide each.

   `docs/kawoosh.gif` is the same join of the `sgn/kawoosh/` close-up frames at 30 frames a second, scaled to 288 px each and labelled, then `gifsicle -O3 --lossy=60`.
   The labels in the sent GIF add `drawtext=fontfile=...:text='Nauvis, dialing'` after each `scale`. The rippling veil changes every pixel each frame, so full-size frames give a GIF of about 15 MB.
5. To try a change, copy the mod to a temporary directory and edit and run the copy. The repository and the installed mod stay untouched. A vanilla version of the scene, without this mod, separates the engine's behaviour from the mod's.

## Not covered

Like the other suites, it does not exercise GUI, visuals, or real inserter and belt feeding in a visible game. A visible game runs unattended as in [Seeing what is drawn](#seeing-what-is-drawn). For GUI, a probe there can open a window and call `game.take_screenshot{show_gui = true}`. `player.opened` needs the character within reach.

## Filming the manual's GIFs

The manual's GIFs are filmed in a game window. One script regenerates them all, in about 10 minutes of game windows, from the repository root (`FACTORIO_BIN` and `BTE_FACTORIO_HOME` set, and `gifsicle`). It uses whatever `FFMPEG` names, or else Homebrew's `ffmpeg-full` when it is installed. On 2026-12-20 Homebrew's plain `ffmpeg` no longer started (a missing `libx265` library), and the run stopped before writing any GIF:

```sh
stargate-network/tests/films/film-all.sh            # every GIF in the manual
stargate-network/tests/films/film-all.sh dial iris  # only those
```

How each is made: The dial and the kawoosh come from the screenshot test above (`docs/dial.gif` from its `film` frames, `docs/kawoosh.gif` from its `kawoosh` frames), and the iris from the same test with `USE_IRIS` set (`docs/iris.gif`). Every other GIF has a scene of its own in `stargate-network/tests/films/`, a helper mod named `bte-stargate-network-film-<scene>` that gets the test interface. `tests/films/film.sh` films one scene and joins its frames, with the arguments `film-all.sh` uses:

| GIF | Command |
| --- | --- |
| `docs/belts.gif` | `stargate-network/tests/films/film.sh belts 1700 stargate-network/docs/belts.gif 250 20 100 "Nauvis sends" "Vulcanus receives"` |
| `docs/train.gif` | `stargate-network/tests/films/film.sh train 2100 stargate-network/docs/train.gif 200 20 100 "Nauvis sends" "Vulcanus receives"` |
| `docs/dhd.gif` | `stargate-network/tests/films/film.sh dhd 800 stargate-network/docs/dhd.gif 480 20 80 "Dialing Vulcanus with a DHD"` |
| `docs/travel.gif` | `stargate-network/tests/films/film.sh travel 1900 stargate-network/docs/travel.gif 250 20 90 "Nauvis" "Vulcanus"` |
| `docs/overload.gif` | `stargate-network/tests/films/film.sh overload 2000 stargate-network/docs/overload.gif 480 20 80 "Critical past the limit (10 s, then 6 s, in this test)"` |
| `docs/build.gif` | `stargate-network/tests/films/film.sh build 4000 stargate-network/docs/build.gif 360 25 80 "Building a gate (timelapse)"` |
| `docs/freeze.gif` | `stargate-network/tests/films/film.sh freeze 5000 stargate-network/docs/freeze.gif 400 20 80 "Aquilo - a frozen gate warmed through its ports"` |
| `docs/heat.gif` | `stargate-network/tests/films/film.sh heat 900 stargate-network/docs/heat.gif 400 20 80 "Nauvis at night - a gate heated from cold to 1,000 °C"` |

Notes from filming them (December 2026):

- A scene finds the lock as the first tick the dialing gate has a partner, not from the dial's start plus seven chevrons: the lock came later than that sum, so an iris opened by it was not yet closed at the lock and the kawoosh struck.
- A character that no player controls does not walk clear of the receiving gate, so it blocks the next arrival; the travel scene walks it on.
- A vehicle driven at the ring must stay within two tiles of its centre line: the ring's side blocks reach 2 tiles west of the centre.
- A gate warms through its heat ports only. The freeze scene runs a heat pipe from a 1,000 °C heat interface past its four east ports.
- ffmpeg's `drawtext` cannot take a colon in its text.
- The heat scene holds its pipes and the gate's store at one temperature every tick (`temperature` on each), so both glow alike as it rises. Left to flow, the store's 1.4 GJ a degree would keep it far colder than the pipes.

