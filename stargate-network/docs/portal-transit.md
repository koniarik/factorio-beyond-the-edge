# Stargate Network: Portal transit

This reference covers the runtime module:

- `scripts/transfer.lua`: how characters, crewed vehicles, and autonomous units cross between Stargates.

Train transit is covered in [railway.md](railway.md). Gameplay rules are in the [Stargate manual](../README.md).

## Entity transfer classes

Factorio handles players, vehicles, and AI units differently when they move between surfaces. `Transfer` scans open gate portals every `3` ticks and uses one of three paths:

- **Characters (`character`):**
  - The character waits on the hidden `bte-sgn-limbo` surface during a two-stage camera cutscene (`128` departure ticks, then `64` arrival ticks).
  - It then walks `5` tiles south of the destination ring.
- **Vehicles (`car`, `spider-vehicle`):**
  - The whole vehicle is teleported across surfaces. `LuaControl.teleport` keeps seated drivers, passengers, fuel, inventories, and equipment grids.
  - The vehicle waits in limbo with `disabled_by_script` while seated players watch the same gate cutscenes.
  - On arrival it drives or walks `5` tiles south. Spidertron autopilot queues are cleared.
- **Units (`unit`, `spider-unit`):**
  - Factorio's `teleport` rejects cross-surface moves for AI unit types, so biters, spitters, and pentapods are cloned instead.
  - The clone goes into limbo (`disabled_by_script`) and the original is destroyed at the origin.
  - After the transit delay, the unit is cloned to the receiving gate and given a southbound `go_to_location` command.

Before any transfer, `Transfer` checks that the traveller's prototype meets the destination surface's `surface_conditions`. For example, it refuses a combustion car into zero pressure.

An arriving Spidertron is recorded in `storage.arrived` with the gate it came out of, for `60` ticks (`1 s`). Its body can come down inside the ring while its legs settle, which would send it straight back. Only that Spidertron at that gate is held. Other gates, other Spidertrons, characters, cars, tanks, and units are never held.

### Remote-controlled vehicles

Under Space Age remote driving, `vehicle.get_driver()` returns a `LuaPlayer` instead of a `LuaEntity`. If the remote link stayed active when a tank or Spidertron entered a portal, the player's camera would follow it onto the black `bte-sgn-limbo` surface.

- `Transfer` ejects the remote driver on entry.
- It resets the player's view to the departure surface.
- Remote view does not accept `cutscene` controllers, so held movement keys keep panning normally from the origin gate.

## Character cutscene choreography

![A character's jump as a timeline: 128 departure ticks, 64 arrival ticks, then the walk out](portal-transit.svg)

A character's trip has three steps:

1. **Departure (`128` ticks, about `2.1 s`):**
   - The character moves to `bte-sgn-limbo`.
   - A `cutscene` controller holds the camera on the origin gate and blocks `WASD` camera drift.
   - The `32`-frame additive `bte-sgn-passage` ripple and a cyan flash play over the veil.
2. **Arrival (`64` ticks, about `1.1 s`):**
   - A cutscene camera cannot move to another surface directly. The character is briefly teleported to the destination surface, and a second `cutscene` controller starts on the arrival gate (or the raw landing coordinates).
   - The character returns to limbo in the same tick.
   - The reversed `bte-sgn-arrival` shimmer converges on the exit spot.
   - Arrival audio (`bte-sgn-arrive`) plays a few ticks after the camera switch, once Factorio's audio listener has settled on the new surface.
3. **Run-out (`5` tiles south):**
   - The character appears in front of the arrival gate, at the mirror image of where it went in (`Gate.arrival`, from the entry's offset east of the gate's centre kept in `transfer.origin.dx`): what went in on the east comes out on the west, within the portal. On a single-track station gate it comes out beside the rail, on the side opposite to the one it went in on (west when it went in on the centre line); on a two-track one, on the clear strip between the rails, all of its width clear of them. A traveller turned back out of its own gate (the far gate gone or blocked) comes out where it went in, not mirrored.
   - It walks south through per-tick `walking_state` updates under a tracking cutscene, so held movement keys cannot cut the walk short.

### Cutscene safety invariants

- **Skipping cutscenes:** `on_cutscene_cancelled` and `on_cutscene_finished` finish the remaining transit or run-out at once. The skip shortcut never strands a character.
- **Cross-surface controller restoration:** Calling `exit_cutscene()` right after a cross-surface jump would leave a bodiless camera on the old surface. Every cutscene exit first teleports the bodiless `LuaPlayer` to the character's target surface, then calls `set_controller({type = defines.controllers.character, character = ...})`.
- **Re-entrancy guard:** `exit_cutscene()` fires `on_cutscene_cancelled` synchronously inside the call. Scripted transitions set `storage.leaving_cutscene` so the cancellation handler ignores internal phase switches.
- **Blocked or deleted surfaces:**
  - If the receiving gate's exit apron has no valid placement position within `24` tiles, the traveller lands at the sending gate.
  - If either surface is deleted while a traveller is in limbo, the traveller lands on another valid surface.

Stargate 0.1 sent travellers through an unpaired gate to a random visited world (`scripts/destinations.lua`). Stargate Network removed that: a gate sends only through a connection it dialed (`scripts/gate.lua`, [architecture.md](architecture.md#dialing-and-connections)).
