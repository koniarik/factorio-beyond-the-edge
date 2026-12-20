# Beyond the Edge: Stargate — Backlog and Future Scope

This is the single planning document for `bte-stargate`. Everything here is a proposal, not a promise. Shipped behaviour lives in [README.md](README.md) and [`docs/`](docs/).

The **Asked** column counts players who asked for an item after the 0.1 launch, across the YouTube video comments, the Mod Portal threads, and the Reddit post (up to 2026-12-12). Items are listed in order of priority. Priority weighs demand, effort, and how well the item fits the mod.

Lore framing for the restrictions below: the engineer did not copy the show's gate. He built his own from references found in Fulgoran ruins, and the Fulgorans were not the original builders either. That is why the first gates follow the old limits, and why late research can lift them.

The show-accurate redesign (dialing, a DHD, chevrons, the kawoosh, one-way travel, and the 38-minute limit) continues as a separate mod, Stargate Network: see [`../stargate-network/PLAN.md`](../stargate-network/PLAN.md). Its plan answers sections 2 to 5 below differently (for example, the 38-minute limit makes the gate explode there, and the rules are always on rather than a lore mode). `bte-stargate` stays on its 0.1 line, so those sections remain only as the record of what players asked for.

---

## 1. Fixes and Quick Wins

| # | Item | Asked | Notes |
| --- | --- | --- | --- |
| 1 | **Check the receiving gate power rule** | — | The README says only the sending gate needs power, even for trains. Replies to players said automatic trains need both gates powered. Check the code and correct whichever is wrong. |
| 2 | **Quieter travel sound** | 4 | A volume setting, and a passing sound closer to the show. One player asked for a sound pack with the original sounds. The rework waits for new reference recordings. Method: [`docs/dev/generated-assets.md`](../docs/dev/generated-assets.md). |
| 3 | **Combat robots follow the player** | — | Robots following a character cross the gate with it. |

## 2. Kawoosh

Asked 8 times. The top Reddit comment (146 upvotes) asks for it.

- The opening splash, with animation and sound. It ships only if it looks good.
- A **deadly kawoosh** as a lore rule (asked 3 times): anything in front of the gate when it opens is destroyed. A later iris could protect the gate.

## 3. Balance and Lore Mode

The most common feedback. About 15 players said the gates are too strong or make space platforms pointless. Several suggested the unlock should come later, such as with promethium science or after the Shattered Planet.

A **Hardcore lore** map setting turns on all the rules below, and each rule also has its own setting. Without these settings, the advanced features (several gates per planet, two-way travel, continuous operation) need very late research using every science pack.

| # | Rule | Asked | Behaviour |
| --- | --- | --- | --- |
| 1 | **One-way travel** | 9 | Only the dialling side can be entered. The return trip needs the other gate to dial. |
| 2 | **One active gate per planet** | 8 | Only one gate per planet can be open at a time, for sending or receiving. |
| 3 | **38-minute limit** | 8 | A gate closes after 38 minutes open. A cooldown follows, longer after a longer activation. |
| 4 | **Travel energy cost** | 7 | Energy for opening scales with distance, such as more for Aquilo. Energy for travel scales with the weight of each person, vehicle, wagon, and cargo. The gate does not check first. If energy runs out mid-transfer, the gate closes, the train is cut, and the middle wagons are destroyed. Circuit signals (energy level, destination, and estimated cost) let players sort trains before the gate. One player suggested 10 GW upkeep instead of 1 GW. |
| 5 | **Promethium fuel** | 2 | The gate consumes promethium, either as asteroid chunks or as a crafted power cell, while open. |
| 6 | **Explosion when destroyed** | 1 | A destroyed open gate explodes, like the show's overloaded gates. |

Open question: whether a gate should close early when nothing has passed through for a while (asked once).

## 4. Circuit Dialling

Asked 7 times.

- Circuit signals set a gate's destination, so one gate can serve several worlds on a timer or on demand. Signal sequences could act as gate addresses.
- Trains already on their way are not redirected. A train enters only when its next stop is on the dialled world; otherwise it waits at the signal before the gate. Chain signals and a stacker before the gate let several trains wait for their world.
- LTN and Cybersyn 2 trains can try to reroute when a gate changes its target.
- The usual "no path" alert applies when no gate leads to the next stop, the same as when a rail is removed.

## 5. Dialling Visuals

| # | Item | Asked | Notes |
| --- | --- | --- | --- |
| 1 | **Turning inner ring and chevrons** | 10 | The ring turns and the chevrons lock one by one while dialling. Many upvotes on Reddit. Fits circuit dialling and the ancient gates of Homecoming Journey best. One player prefers the current look, without the show's symbols. |
| 2 | **Rougher look** | 1 | The ring looks too clean for an engineer working from scraps. |
| 3 | **Entry ramp** | 1 | A ramp in front of the ring, so cars do not drive over the lip. |
| 4 | **Other orientations** | 3 | Entry from the sides or the top. The current angle relies on the ring hiding wagons while they pass, so other angles do not look right. Low priority. |

## 6. Integrations

- **Space Exploration recipes** (asked twice). With SE installed, the kit and the site use SE materials:
  - Kit: 16 naquium processors, 4 naquium tessaracts, 10 holmium solenoids, 8 efficiency modules 6, and 100 refined concrete.
  - Site: 300 naquium plates, 200 aeroframe scaffolds, 200 heavy composites, and 200 superconductive cables.
  - Research needs deep space science 4. No arcospheres.
  - Needs checking: the SE 0.7 item names, and random jumps to SE orbits and asteroid fields.
- **Project Cybersyn:** LTN and Cybersyn 2 are supported ([README](README.md#logistic-train-networks), [`docs/logistic-trains.md`](docs/logistic-trains.md)). The original Project Cybersyn has no API for surface connections added by another mod. Support waits for one.

## 7. Ideas Under Evaluation

Mentioned by players, not yet decided. Ordered by demand.

- **Incoming visitors** (3): gates nobody dialled open from outside and bring hostile forces.
- **Hardcore trains** (2): no automatic choice of exit track, trains keep their side, a double-track gate cannot send to a single-track gate, and a bad layout derails the train. Alternatively, allow only one centred track.
- **Whole train arrives at once** (1): carriages appear only after the whole train has entered.
- **Gates on space platforms** (1): a setting that ignores the gravity limit. Trains on platforms would need another mod.
- **Earlier unlock** (1): a shorter tech tree, reachable around Fulgora. Most players ask for the opposite.
- **Multi-gate routing:** whether a station gate should address several destination gates through circuit signals. Standalone gates currently keep one reciprocal partner by design.
- **Interactive client spot checks** in a live client window:
  - Cutscene skipping with several riders.
  - Spidertron leg settling on crowded pads.
  - Grid snapping for blueprints and the cursor.

  Automated screenshot probes are documented in [`docs/testing.md`](docs/testing.md#seeing-what-is-drawn).

Not planned: pollution and logistic robots crossing gates.

## 8. Homecoming Journey Integration Boundary (`S4`)

The planned Homecoming Journey campaign that this section was meant for has been dropped from the repository (December 2026); the section stays as a record. `bte-stargate` stays standalone. It has no hard dependency on [Mechanoids](../mechanoids/PLAN.md), Warp Drive, Space Lab, or Homecoming Journey.

- **Versioned `remote` interface and custom events:**
  - Register campaign-owned ancient gate anchors and unrestored receivers by a stable ID owned by the caller. Registration is idempotent across reloads.
  - Configure campaign gate power profiles and locked links without reading or changing the private `storage` of `bte-stargate`:
    - Lock out manual **Paired gate** re-pairing on campaign-managed ancient gates.
    - Exclude these gates from the target pickers of player gates.
    - Still allow **Train station** mode once **Stargate Rail Transit** is researched.
    - Keep enforcing energy, collision, and train transfer safety checks.
  - Support campaign technology gating hooks:
    - Unlock **Stargate Rail Transit** after the first completed return trip between any restored ancient gate pair. Standalone **Controllable Stargate Jumps** is not required.
    - Hold the standalone technologies for craftable player gates until all eight ancient gates are restored.
  - Handle a campaign gate collapsing back to ruin while trains are active. This can happen, for example, during a Mechanoid reclamation raid. Any train in transit must finish or reroute without orphaned carriages or broken station state, and a clear alert fires.
  - Emit events and query hooks for completed construction, player transfer, and train transfer.
- **Ancient Fulgoran gate art (`tools/sprites/`):**
  - A separate 3D model and generated sprite sheets for the ancient gate network of Homecoming Journey, on the same `14x14` rail-aligned footprint.
