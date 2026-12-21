# Beyond the Edge: Stargate Network

> **In development.** Stargate Network is a show-accurate redesign of Stargate, planned in [PLAN.md](PLAN.md). It started as a copy of Stargate 0.1.2. Planet addresses, dialing, the dialing console, the 38-minute limit, the chevron lights, the dial's sounds and voice, the kawoosh, the iris, and the velarium chain have shipped. The gate does not use velarium yet. The dialing console has its own art, lights, icon, and remnants.

**Beyond the Edge: Stargate Network** is a standalone mod for **Factorio: Space Age**. It adds player-built gates that dial each other across planets, following the rules of the Stargate shows. Characters, vehicles, wildlife, and trains (manual or automated) travel from a dialing gate to the gate it reached.

The mod adds:
- Five technologies: **Velarium Processing**, **Experimental Gates**, **Dialing Console**, **Stargate Rail Transit**, and **Stargate Iris**.
- **Velarium**, the metal of the gates, caught in asteroid chunks on the routes from Nauvis and processed into plates and pellets.
- A <img src="../docs/icons/bte-sgn-construction-kit.png" width="24" height="24" alt=""> **Stargate Construction Kit** that fits in one rocket.
- A **Stargate Construction Site** that collects bulk materials on the ground.
- The permanent **Stargate**.
- The **dialing console**, a drum that dials its gate faster and checks the destination first.

## How it works

1. Research **Experimental Gates** and craft a **Stargate Construction Kit**.
2. Place the kit on a planet and deliver bulk materials to the **Construction Site**. The gate assembles itself in 60 s.
3. Power the finished gate and choose a **destination** planet in its window, or set one by circuit. The gate charges its own capacitor bank, then dials the planet's address, one chevron at a time.
4. At the seventh chevron it locks onto the planet's primary gate, and the connection opens. Walk or drive into the front of the dialing gate's ring to travel. Travel is one way.
5. With **Stargate Rail Transit** research completed, a gate becomes a train station that passes whole trains through its connection.

## Technologies

| | Requirement |
| --- | --- |
| **Experimental Gates** requires | <img src="../docs/icons/technology/quantum-processor.png" width="24" height="24" alt=""> Quantum Processor, <img src="../docs/icons/technology/fusion-reactor.png" width="24" height="24" alt=""> Fusion Reactor, and all four tier 3 module technologies (Speed, Productivity, Efficiency, and Quality Module 3; Quality Module 3 only when Quality is enabled) |
| Science packs | Every pack except Military and Promethium, so gates can be built before travelling to the Solar System Edge. The Stargate Iris adds <img src="../docs/icons/promethium-science-pack.png" width="24" height="24" alt=""> Promethium. <img src="../docs/icons/automation-science-pack.png" width="24" height="24" alt=""> Automation, <img src="../docs/icons/logistic-science-pack.png" width="24" height="24" alt=""> Logistic, <img src="../docs/icons/chemical-science-pack.png" width="24" height="24" alt=""> Chemical, <img src="../docs/icons/production-science-pack.png" width="24" height="24" alt=""> Production, <img src="../docs/icons/utility-science-pack.png" width="24" height="24" alt=""> Utility, <img src="../docs/icons/space-science-pack.png" width="24" height="24" alt=""> Space, <img src="../docs/icons/metallurgic-science-pack.png" width="24" height="24" alt=""> Metallurgic, <img src="../docs/icons/agricultural-science-pack.png" width="24" height="24" alt=""> Agricultural, <img src="../docs/icons/electromagnetic-science-pack.png" width="24" height="24" alt=""> Electromagnetic, <img src="../docs/icons/cryogenic-science-pack.png" width="24" height="24" alt=""> Cryogenic |

| Technology | Cost | Unlocks |
| --- | --- | --- |
| <img src="../docs/icons/technology/bte-sgn-velarium-processing.png" width="48" height="48" alt=""><br>**Velarium Processing** | 500 × 60 s of <img src="../docs/icons/automation-science-pack.png" width="24" height="24" alt=""> Automation, <img src="../docs/icons/logistic-science-pack.png" width="24" height="24" alt=""> Logistic, <img src="../docs/icons/chemical-science-pack.png" width="24" height="24" alt=""> Chemical, and <img src="../docs/icons/space-science-pack.png" width="24" height="24" alt=""> Space science packs, after <img src="../docs/icons/technology/space-science-pack.png" width="24" height="24" alt=""> Space Science Pack and <img src="../docs/icons/technology/uranium-processing.png" width="24" height="24" alt=""> Uranium Processing | The seven recipes of the velarium chain ([Velarium](#velarium)). |
| <img src="../docs/icons/technology/bte-sgn-experimental-gates.png" width="48" height="48" alt=""><br>**Experimental Gates** | 1,000 × 60 s | The <img src="../docs/icons/bte-sgn-construction-kit.png" width="24" height="24" alt=""> **Stargate Construction Kit** recipe, and dialing with the gate's built-in dialing computer. |
| <img src="../docs/icons/technology/bte-sgn-dial-home-device.png" width="48" height="48" alt=""><br>**Dialing Console** | 2,000 × 60 s | The <img src="../docs/icons/bte-sgn-control-crystal.png" width="24" height="24" alt=""> **Control Crystal** and <img src="../docs/icons/bte-sgn-dhd.png" width="24" height="24" alt=""> **dialing console** recipes. |
| <img src="../docs/icons/technology/bte-sgn-rail-transit.png" width="48" height="48" alt=""><br>**Stargate Rail Transit** | 5,000 × 60 s | **Train station** mode (**Single track** or **Double track**), so trains pass through a gate's connection. |
| <img src="../docs/icons/technology/bte-sgn-iris.png" width="48" height="48" alt=""><br>**Stargate Iris** | 10,000 × 60 s, after Stargate Rail Transit and Promethium Science Pack | Building an **iris** into a gate ([Iris](#iris)). |

## Velarium

Velarium is the dense, dark metal the gates are made of. It is never found in the ground of any planet. It comes only from space, in asteroid chunks of its own. Four steps make it into plates, and three more make its unstable form into pellets. The gate's recipes do not use it yet.

![The velarium chain: each item as a card, and each recipe as a grey box between the items it uses and makes](docs/velarium-chain.svg)

### Velarium chunks

<img src="../docs/icons/bte-sgn-velarium-chunk.png" width="24" height="24" alt=""> **Velarium chunks** float along the three routes from Nauvis: to Vulcanus, to Gleba, and to Fulgora, along their whole length. They are a fourth kind of chunk, beside the metallic, carbonic, and oxide chunks, and come in addition to them: about 10% of all chunks on these routes are velarium chunks. No other route carries them, and there are no larger velarium asteroids. Asteroid collectors catch them as they catch any chunk.

**Example:** a ship with four asteroid collectors filtered to velarium chunks, flying at 100 km/s, brings home about 16 chunks a round trip between Nauvis and Vulcanus, Gleba, or Fulgora. Crushed, smelted, and separated, they make about 41 velarium plates.

### Processing

| Step | Machine | Time | Ingredients | Products |
| --- | --- | --- | --- | --- |
| **Velarium chunk crushing** | Crusher (space platforms only) | 2 s | <img src="../docs/icons/bte-sgn-velarium-chunk.png" width="24" height="24" alt=""> 1 velarium chunk | <img src="../docs/icons/bte-sgn-velarium-ore.png" width="24" height="24" alt=""> 9 velarium ore, and <img src="../docs/icons/bte-sgn-velarium-chunk.png" width="24" height="24" alt=""> the chunk back 30% of the time |
| **Crude velarium** | Any furnace | 12.8 s | <img src="../docs/icons/bte-sgn-velarium-ore.png" width="24" height="24" alt=""> 4 velarium ore | <img src="../docs/icons/bte-sgn-crude-velarium.png" width="24" height="24" alt=""> 1 crude velarium |
| **Resonance separation** | Centrifuge | 12 s | <img src="../docs/icons/bte-sgn-crude-velarium.png" width="24" height="24" alt=""> 10 crude velarium | <img src="../docs/icons/bte-sgn-stable-velarium.png" width="24" height="24" alt=""> 8 stable velarium, and <img src="../docs/icons/bte-sgn-unstable-velarium.png" width="24" height="24" alt=""> 1 unstable velarium 20% of the time |
| **Velarium plate** | Any furnace | 3.2 s | <img src="../docs/icons/bte-sgn-stable-velarium.png" width="24" height="24" alt=""> 1 stable velarium | <img src="../docs/icons/bte-sgn-velarium-plate.png" width="24" height="24" alt=""> 1 velarium plate |
| **Velarium quenching** | Chemical plant | 2 s | <img src="../docs/icons/bte-sgn-unstable-velarium.png" width="24" height="24" alt=""> 1 unstable velarium and <img src="../docs/icons/light-oil.png" width="24" height="24" alt=""> 20 light oil | <img src="../docs/icons/bte-sgn-liquid-velarium.png" width="24" height="24" alt=""> 10 liquid velarium |
| **Velarium crystallization** | Chemical plant | 5 s | <img src="../docs/icons/bte-sgn-liquid-velarium.png" width="24" height="24" alt=""> 10 liquid velarium and <img src="../docs/icons/sulfur.png" width="24" height="24" alt=""> 1 sulfur | <img src="../docs/icons/bte-sgn-velarium-crystal.png" width="24" height="24" alt=""> 1 velarium crystal |
| **Velarium pellet** | Assembling machine | 10 s | <img src="../docs/icons/bte-sgn-velarium-crystal.png" width="24" height="24" alt=""> 1 velarium crystal, <img src="../docs/icons/plastic-bar.png" width="24" height="24" alt=""> 2 plastic bars, and <img src="../docs/icons/steel-plate.png" width="24" height="24" alt=""> 1 steel plate | <img src="../docs/icons/bte-sgn-velarium-pellet.png" width="24" height="24" alt=""> 100 velarium pellets |

Furnaces on a space platform smelt velarium too, so a ship can crush and smelt its catch before it lands. Productivity modules work in every step, as in vanilla crushing, smelting, and uranium processing.

**Example:** 16 chunks are about 23 crushings (the chunk comes back 30% of the time), which give about 206 ore, 51 crude velarium, and about 5 separations: about 41 stable velarium and about 1 unstable velarium.

### Unstable velarium

<img src="../docs/icons/bte-sgn-unstable-velarium.png" width="24" height="24" alt=""> **Unstable velarium** is a heavier form that resonance separation throws off. It spoils into <img src="../docs/icons/bte-sgn-stable-velarium.png" width="24" height="24" alt=""> 1 stable velarium after **30 minutes**, so none is lost. Higher quality lasts longer, as Space Age's spoilable items do: a legendary one lasts 2.5 times as long.

Quenching it in light oil stops the clock, since fluids never spoil. <img src="../docs/icons/bte-sgn-liquid-velarium.png" width="24" height="24" alt=""> **Liquid velarium** travels by pipe or in barrels. Crystallized and then encapsulated, one unstable velarium becomes 100 <img src="../docs/icons/bte-sgn-velarium-pellet.png" width="24" height="24" alt=""> **velarium pellets**, which never spoil and ship as ordinary goods.

**Tip:** Quench unstable velarium close to the centrifuges, or it decays into stable velarium on the way.

### Items

| Item | Stack | Weight | Per rocket |
| --- | --- | --- | --- |
| <img src="../docs/icons/bte-sgn-velarium-chunk.png" width="24" height="24" alt=""> Velarium chunk | 1 | 100 kg | 10 |
| <img src="../docs/icons/bte-sgn-velarium-ore.png" width="24" height="24" alt=""> Velarium ore | 50 | 5 kg | 200 |
| <img src="../docs/icons/bte-sgn-crude-velarium.png" width="24" height="24" alt=""> Crude velarium | 50 | 10 kg | 100 |
| <img src="../docs/icons/bte-sgn-stable-velarium.png" width="24" height="24" alt=""> Stable velarium | 100 | 10 kg | 100 |
| <img src="../docs/icons/bte-sgn-unstable-velarium.png" width="24" height="24" alt=""> Unstable velarium | 50 | 10 kg | 100 |
| <img src="../docs/icons/bte-sgn-velarium-plate.png" width="24" height="24" alt=""> Velarium plate | 100 | 10 kg | 100 |
| <img src="../docs/icons/bte-sgn-velarium-crystal.png" width="24" height="24" alt=""> Velarium crystal | 50 | 5 kg | 200 |
| <img src="../docs/icons/bte-sgn-velarium-pellet.png" width="24" height="24" alt=""> Velarium pellet | 100 | 1 kg | 1,000 |

Velarium plates are heavy: 100 fill a rocket, against 1,000 iron plates.

## Construction

A gate is built in two parts. The kit holds the precision electronics and fits in one rocket. The heavy plates are delivered on the ground.

### Stargate Construction Kit

One <img src="../docs/icons/bte-sgn-construction-kit.png" width="24" height="24" alt=""> **Stargate Construction Kit** takes **60 s** to craft. It stacks to 1 and weighs **1,000 kg** (one full rocket).

| Ingredient |
| --- |
| <img src="../docs/icons/quantum-processor.png" width="24" height="24" alt=""> 16 Quantum Processors |
| <img src="../docs/icons/supercapacitor.png" width="24" height="24" alt=""> 10 Supercapacitors |
| <img src="../docs/icons/quality-module-3.png" width="24" height="24" alt=""> 8 Quality Module 3 (8 Efficiency Module 3 when Quality is disabled) |
| <img src="../docs/icons/tungsten-plate.png" width="24" height="24" alt=""> 50 Tungsten Plates |
| <img src="../docs/icons/refined-concrete.png" width="24" height="24" alt=""> 100 Refined Concrete |
| <img src="../docs/icons/superconductor.png" width="24" height="24" alt=""> 50 Superconductors |
| <img src="../docs/icons/holmium-plate.png" width="24" height="24" alt=""> 50 Holmium Plates |

### Site delivery and assembly

Placing the kit creates a **Stargate Construction Site**. It can be placed on any planetary surface with gravity of at least 0.1 m/s², but not on space platforms. The site is an unpowered container. Its **11 slots** are filtered to exact stacks of four materials, so it never overfills. Materials can be delivered by hand, inserter, or robot.

![A Stargate Construction Site filled in four deliveries, then assembling through its stages into the finished gate, its pit decked over at the end (a timelapse of 65 s)](docs/build.gif)

| Material | Amount | Slots |
| --- | --- | --- |
| <img src="../docs/icons/tungsten-plate.png" width="24" height="24" alt=""> Tungsten Plate | 250 | 5 |
| <img src="../docs/icons/holmium-plate.png" width="24" height="24" alt=""> Holmium Plate | 300 | 3 |
| <img src="../docs/icons/superconductor.png" width="24" height="24" alt=""> Superconductor | 200 | 1 |
| <img src="../docs/icons/supercapacitor.png" width="24" height="24" alt=""> Supercapacitor | 200 | 2 |
| **Total** | | **11** |

When all slots are full, the site consumes the materials and becomes an **Assembling Stargate**. Assembly takes **60 s**. The finished **Stargate** then replaces it and keeps its quality and health percentage.

**Note:** A Construction Site can be mined, which returns the kit and all delivered materials. Once assembly starts, the gate is permanent: neither an assembling nor a finished gate can be mined or deconstructed. Destruction at any stage leaves only scorched remnants (they fade after 15 minutes) and refunds nothing. The remnants show how far the gate stood. A site, or a gate in its first 30 s of assembly, leaves the wrecked pit. From 30 s to 50 s it leaves the half ring. In the last 10 s, and once finished, it leaves the whole gate's wreck.

### Specifications

| Property | <img src="../docs/icons/bte-sgn-construction-kit.png" width="48" height="48" alt=""><br>Construction Site | Assembling Stargate | Finished Stargate |
| --- | --- | --- | --- |
| **Dimensions** | 14×14 (2×2 rail grid) | 14×14 (2×2 rail grid) | 14×14 (2×2 rail grid) |
| **Health** | 3,000 | 5,000 | 20,000 |
| **Resistances** | 100% impact, 100% electric, 80% fire, 50% acid | 100% impact, 100% electric, 80% fire, 50% acid | 100% impact, 100% electric, 80% fire, 50% acid |
| **Placement** | Planetary surfaces (gravity ≥ 0.1 m/s²) | Automatic (60 s assembly) | Permanent (not minable or blueprintable) |
| **Heat** | Accepts materials while cold | Continues assembly while cold | 12 heat ports; on Aquilo warm at 30 °C (one reactor: 10 minutes) |
| **Power bank** | None | None | 10 GJ capacitor (1 GW active upkeep) |
| **Minable** | Refunds kit and all delivered items | No | No |

## Dialing and travel

A connection runs from a **dialing gate** to a **receiving gate**. Both show a blue veil inside the ring while connected. Crossing the dialing gate's veil from the front (the south side, where its floor is) starts a jump. Crossing the concrete floor of a closed gate does not, nor does walking through the back of a ring.

![A full dial: Nauvis locks seven chevrons one by one with their call-outs while Vulcanus lights in step, then both kawoosh and their veils form](docs/dial.gif)

Selecting a finished gate opens its control panel:

- **Address:** The gate's planet address (see [Addresses](#addresses)).
- **Name:** A new gate is named after its planet with the next free number, such as *Nauvis gate 1*. It can be renamed.
- **Destination:** The planet the gate dials. The list holds the planets in the force's address book, except the gate's own planet.
- **Engage gate:** Turns the gate on or off. Turning a dialing gate off closes its connection.
- **Engage when:** Appears when a red or green circuit wire is connected to the gate's Control post. The gate does not dial, and closes its connection, while the condition is false.
- **Keep charged when disengaged:** Keeps the capacitor full (**50 MW** trickle) while the gate is disengaged or held closed by the circuit.

A full gate with a destination dials it: **7 chevrons of 2.5 s** (17.5 s in all) with its dialing computer, drawing **8 GJ** (80 % of its capacitor bank) evenly as the chevrons encode. Then both gates form their veils for 2 s. Only a fully formed veil can send travellers or start a train transfer.

**Kawoosh:** as a connection locks, an unstable vortex bursts out of the front of both rings with a roar and a surge of water, then is sucked back in. Over 1.5 s it reaches out **12 tiles** from the ring (7 tiles past the gate's south edge), across the ring's width, and destroys whatever it reaches:

- characters, and the characters riding in vehicles (a player driving by remote control is thrown out unharmed)
- vehicles, Spidertrons, wildlife, enemies, robots, and items on the ground
- whole trains, if any of their carriages is in the zone
- every building, rails and belts included, and rocks, ruins, enemy nests, worms, and landmines

It takes 0.6 s to reach its full length, so the far end is struck last. With Construction Robotics researched, destroyed buildings leave ghosts for construction robots to rebuild. A demolisher dies if its head is in the zone. A gate whose [iris](#iris) is fully closed as it locks has no kawoosh. Robots flying in to rebuild while it lasts are destroyed with what they carry. The gate itself and its dialing console are spared, and so are other mods' hidden parts, which nothing could rebuild, and so is anything wholly beside the ring or past the 12 tiles. This happens at both gates, the receiving one too.

![The kawoosh bursting from the dialing gate on Nauvis and the receiving gate on Vulcanus, killing an engineer in front of each](docs/kawoosh.gif)

**Tip:** Keep the 12 tiles in front of a gate clear while it dials, and stand aside to watch the lock. Rails that must cross the zone are destroyed at every lock; robots nearby rebuild them. Power poles, heat pipes, and roboports in front of a gate are destroyed too, so power, heat, and service a gate from its sides or back. Disengaging during a dial cancels it: the energy already drawn is lost, and the rest stays in the bank.

The status line follows the dial: "Dialing Vulcanus: encoding chevron 3", "Chevron seven locked: forming the wormhole to Vulcanus", and "Connected to Vulcanus" once it is open.

The ring shows the dial as well:

- **Inner ring:** the ring's inner track carries the 32 glyphs and a point of origin, engraved in its face. Every gate's track is the same. For each chevron it turns that chevron's glyph to the top, under the top chevron, then holds while the chevron locks. It turns the other way for each chevron and ends with the point of origin at the top. A frozen gate's track stands still.
- **Chevrons:** the seven chevrons light orange one by one, clockwise from the top. The two bottom chevrons stay dark; they are kept for longer addresses. All seven stay lit while the gate is connected, and they go dark when it closes or a dial fails.
- **Call-outs:** text floats above the ring at each chevron: "Chevron one encoded" up to "Chevron six encoded", then "Chevron seven locked". A failed lock shows "Chevron seven will not lock". The dialing console window shows the same call-out on its top line.
- **Sounds:** the inner ring clatters round like a heavy ratchet between chevrons, and each chevron drops and seats with a two-part clunk. A rumble rises from chevron four, and chevron seven locks with a heavier clunk and a surge of power. A failed lock slips and winds down.
- **Voice:** a generated voice speaks the call-outs, heard only near the gate. A dialing-computer dial speaks every chevron. A dial from a dialing console is too fast for its chevrons and speaks only "Chevron seven locked". The gate being dialed speaks "Incoming wormhole" either way.
- **Receiving gate:** the gate being dialed lights its chevrons in step and clunks with them. At its first chevron it sounds an alarm and shows and speaks "Incoming wormhole". Its seventh chevron locks when the connection opens. It does so only if it is free when the dial starts. If another gate on its planet becomes the primary gate during the dial, the lock still goes to that one.

### Rules of the network

The network follows the Stargate shows and is shared by every force.

- **One active gate per planet:** while any gate on a planet holds a connection, dialing or receiving, no other gate on that planet can dial or be reached.
- **The primary gate:** a dial to a planet reaches its oldest gate with the **Primary** signal above 0 on its circuit input. Without one, it reaches the oldest gate with a **dialing console**, or without one, the planet's **oldest gate** (the one built first), whichever force owns it. A planet with a rail gate and a belt gate can so pick which one receives.
- **Chevron seven will not lock:** a dial that reaches its last chevron fails if the destination has no gate, or if a gate there is already connected. The energy drawn is lost. The gate dials again once it is recharged, as long as it keeps its destination.
- **Races:** the first dial to lock its last chevron wins. A connection that locks onto a planet cancels any dial in progress there. When two dials lock at the same moment, the older dialing gate wins.
- **One-way travel:** only the dialing gate sends. Characters, vehicles, and wildlife that enter the receiving gate's veil from the front are **destroyed**, except a traveller that has just come out of it. A train driven into a receiving gate stops behind the ring.
- **The 38-minute limit:** a connection must close before **38 minutes**. From 35 minutes the dialing gate warns its force with an alert, and its status counts down. At 38 minutes the dialing gate goes **critical**: for **2 minutes** nothing can stop it. It cannot be switched off, mined, or destroyed, and its connection stays open. Its ring glows hotter and pulses faster, its hoses and conduits glow with heat and its glyphs show, and its status counts down. Then it **explodes**, with a blast half as large again as a nuclear reactor meltdown, and is destroyed. The receiving gate survives.
- **Closing:** only the dialing gate closes a connection: by switching it off, by its circuit condition, by changing its destination, or by running out of charge. Destroying either gate also ends it. A gate cannot dial its own planet.

![A connection held past its limit, shortened for the picture to 10 s and a 6 s critical phase: the ring glows hotter and pulses faster, then the gate explodes and leaves a crater](docs/overload.gif)

**Tip:** Without a circuit, a gate keeps dialing its destination: as soon as one connection closes, it recharges and dials again.

### Dialing console

A **dialing console** is a 2×2 drum built beside a gate, with the glyph keys on its dial. It links to the nearest gate of its force within **6 tiles** of the gate's footprint that has no dialing console yet. A second dialing console near the same gate stays unlinked until that gate loses its dialing console. Its status shows which gate it is linked to.

![The Nauvis gate dialing Vulcanus from a dialing console beside it, seven chevrons in 5.25 s, then the kawoosh](docs/dhd.gif)

| | With a dialing console | Dialing computer (no dialing console) |
| --- | --- | --- |
| **Seven chevrons** | 0.75 s each, 5.25 s in all | 2.5 s each, 17.5 s in all |
| **Energy** | 7.3 GJ (73 % of the bank) | 8 GJ (80 % of the bank) |
| **Busy or empty destination** | Refused before dialing, at no cost | Fails at chevron seven, losing the energy drawn |
| **Primary gate** | Yes, before older gates without one | Only as the oldest gate |

Selecting a dialing console opens its keypad:

- The **top line** shows the gate's call-out while it dials, and its status otherwise. A frozen console shows the freezing instead.
- Below it are the linked gate, its planet's **address**, and its destination.
- Six **slots** show the glyphs entered so far, followed by the planet's point of origin, which every dial from there ends with.
- The **glyph keys** press glyphs one by one, six at most and none twice.
- The **address book** lists the planets the force knows, each with its icon and the address that dials it from there. Clicking one presses its six glyphs. The planet itself is listed first, with its own address; it cannot be dialed.
- The **Dial** button, the dialing console's dome, sets the entered address as the gate's destination. **Disengage** clears the destination, which closes the connection. **Clear** empties the slots.

A wired gate's circuit input overrides the keypad, as it overrides the gate window; the keypad then shows the destination set by the circuit.

**Lights:** as its gate dials, the console lights a rim lens with each chevron, in the gate's own order. On its own gate's dial it also lights the key of each glyph of the address as that glyph's chevron encodes, and its centre lens at "Chevron seven locked". Its cyan lamp comes on with the first chevron. Everything goes dark when the connection closes.

**Heat:** a dialing console has a **heat port** in each side, as the gate has twelve. Heat pipes there keep it warm: it is warm at **30 °C**, and one nuclear reactor at full power brings a frozen console there in about 6 s. Warm, it draws **50 kW**, and heats the buildings beside it as a heat pipe does. Like any building, it is also kept warm by a warm gate or heat pipe right beside it, so a console built against its warm gate never freezes. A console port that meets one of the gate's heat ports connects to it, and fills the console's own store from the gate. It holds up to 1,000 °C, and from 350 °C its hose and glyph keys glow as a heated pipe does, fully at 1,000 °C. A dialing console frozen on Aquilo works like no dialing console: the gate dials with its computer, is not primary, and the console stays dark. Its keypad shows that it is frozen. The glyph keys, the address book, Dial, and Disengage do nothing until it is warm again. Clear still empties the slots, and the gate window still sets and clears the destination.

| Recipe | Made in | Time | Ingredients |
| --- | --- | --- | --- |
| <img src="../docs/icons/bte-sgn-control-crystal.png" width="24" height="24" alt=""> Control Crystal | Electromagnetic Plant | 10 s | <img src="../docs/icons/holmium-plate.png" width="24" height="24" alt=""> 5 Holmium Plates, <img src="../docs/icons/quantum-processor.png" width="24" height="24" alt=""> 1 Quantum Processor |
| <img src="../docs/icons/bte-sgn-dhd.png" width="24" height="24" alt=""> Dialing console | Assembling machine | 30 s | <img src="../docs/icons/bte-sgn-control-crystal.png" width="24" height="24" alt=""> 8 Control Crystals, <img src="../docs/icons/supercapacitor.png" width="24" height="24" alt=""> 10 Supercapacitors, <img src="../docs/icons/refined-concrete.png" width="24" height="24" alt=""> 50 Refined Concrete, <img src="../docs/icons/tungsten-plate.png" width="24" height="24" alt=""> 20 Tungsten Plates |

### Dialing by circuit

A finished gate has two **circuit units**, one on each side by its front, each with two posts: a red-capped post at its back and a green-capped post at its front. Wires connect at a post's cap, and every post takes both colours. Wires connect only at the posts, not to the rest of the gate.

| Unit | Red post | Green post |
| --- | --- | --- |
| West | **Control:** what the gate reads | **Status:** what the gate reports |
| East | **Transmit:** sent through the wormhole | **Receive:** what the far gate transmits |

A gate wired at its Control post reads its circuit input before its window:

- A **planet signal** (from the signal picker's planet tab) dials that planet. With several, the strongest positive one wins.
- **Primary** above 0 makes the gate its planet's primary gate, the one incoming wormholes reach (see [Rules of the network](#rules-of-the-network)).
- Six **glyph signals**, each valued 1 to 6 by its chevron, dial the planet whose address they spell.
- A circuit can dial any planet with an address, even one that is not in the address book.
- Without either, the gate dials the destination chosen in its window.

Changing the planet on the circuit input closes the connection, and the gate dials the new planet.

Both gates of a connection output the **time it has been open**, in ticks, at their Status post. A circuit can close the gate before the limit with it, for example with the gate's **Engage when** condition on that signal being below 130,000, with a wire from the Status post to the Control post so the condition sees it. Closing the gate cuts any train passing through, so a circuit that closes it should first wait for **Train passing** to read 0. With the two posts joined, a condition on **Anything** also sees this signal and the state signals below, so it stays true while the gate is busy. Factorio's circuits cannot read a train's next stop, so trains are dialed for by holding stops for each destination, by their cargo, or by their train ID.

Each gate also outputs its state at the Status post, on both colours:

| Signal | Value |
| --- | --- |
| **Time left of the kawoosh** | In ticks, 0 when there is none |
| **Chevrons locked** | The chevrons lit, 0 to 7, at the dialing gate and at the gate it dials |
| **Dialing** | 1 while the gate dials out |
| **Connected** | 1 while the gate holds a connection, at either end |
| **Receiving** | 1 while the gate is the receiving end |
| **Train passing** | 1 while a train is being sent through the gate, at either end |
| **Iris closed** | 1 while the gate's iris is not fully open |
| **IDC** | At the receiving gate, the IDC its dialing gate's circuit sends |

**Tip:** Wait until **Connected** is 1 and **Time left of the kawoosh** reads 0 before sending anything into the zone: robots to rebuild what it destroyed, trains held at a chain signal, or belts. The kawoosh signal alone also reads 0 throughout the dial, before the kawoosh.

**Tip:** Cutting a roboport's power does not keep its robots out of the zone: an unpowered roboport still sends them out. Keep the replacement materials out of the network instead. Give the gate's area a small logistic network of its own, and let circuit-controlled inserters empty its storage chest while **Chevrons locked** is above 0 and **Connected** is 0, or while **Time left of the kawoosh** is above 0, and refill it otherwise. Robots then wait, and rebuild once the kawoosh is over.

### Radio

While a connection is open, signals pass through it both ways, as radio does in the Stargate shows. Whatever is wired into one gate's **Transmit** post appears at the other gate's **Receive** post a tick later. It passes a closed iris too. When the connection closes, Receive clears.

**Tip:** A planet that dials several others in turn can ask each one to dial back: it transmits a signal while connected, the far planet latches it from its Receive post, and dials back once its gate is free. The planet that dialed first waits until that return connection has come and gone before it dials the next one, so no two dials race.

### Iris

An iris is a shield of interlocking tungsten blades that closes over the ring's opening. Once **Stargate Iris** is researched, a gate's window offers **Build iris**:

1. The button places an **iris fitting site** behind the gate's back edge. It needs room there.
2. The iris's materials are delivered to the site, by hand or by inserter: <img src="../docs/icons/tungsten-plate.png" width="24" height="24" alt=""> 200 Tungsten Plates, <img src="../docs/icons/holmium-plate.png" width="24" height="24" alt=""> 100 Holmium Plates, <img src="../docs/icons/superconductor.png" width="24" height="24" alt=""> 50 Superconductors, and <img src="../docs/icons/quantum-processor.png" width="24" height="24" alt=""> 10 Quantum Processors.
3. Once everything is in, the materials are used up and the iris is built over **60 s**. Anything beyond the bill is returned beside the site. The iris then stays in the gate permanently, and is lost with it. Mining the site before then cancels the build and returns what was delivered. The site cannot be destroyed, only mined. A site still holding materials when its gate is lost stays standing, and the next gate built there takes it over. A gate lost during the 60 s build loses the materials already used.

![A closed iris at Nauvis blocks the kawoosh and its engineer survives, while Vulcanus, with no iris, kawooshes; then the iris opens onto the veil](docs/iris.gif)

The iris closes or opens in **1.5 s**. It closes while its window's **Iris closed** switch is on, or while the gate's circuit input carries the **Iris** signal above 0.

- **The kawoosh:** a gate whose iris is fully closed as its connection locks keeps its kawoosh behind the iris. Nothing in front of it is destroyed: trains at its entry signal, rails, belts, or buildings. The kawoosh still runs its 1.5 s there, and the iris cannot open until it is over. **Time left of the kawoosh** counts it down as usual.
- **Sending:** a dialing gate whose iris is not fully open stays connected, keeps its veil, and still draws its upkeep, but sends nothing. Its status line says so. A train already going in when its own iris closes still goes through.
- **Arriving:** whatever arrives through a receiving gate's iris that is not fully open hits it and is destroyed. The dialing gate's status line says the far iris is closed.
  - Automatic trains wait. The entry signal stays red, and a train already past it is held at the gate's edge.
  - A train driven by hand goes, and is destroyed carriage by carriage.
  - Once one carriage has hit the iris, the rest of its train follows, even if the iris opens again meanwhile.
- **IDC:** the dialing gate's circuit input can carry an **IDC** signal, a code. The receiving gate outputs that IDC at its Status post, so circuits there can decide whether to open the iris.

**Tip:** Close a gate's iris for the dial and open it once **Time left of the kawoosh** reads 0 and **Connected** reads 1. Trains can then wait right at the entry signal.

### Belts

A gate carries items on belts as well as travellers. It has six **belt slots**, one tile wide each, across the middle of its front, the six tiles its two rail lanes would take.

![Six turbo belts run into the Nauvis gate and out of the Vulcanus gate, both irises closed for the dial and opened once it locks](docs/belts.gif)

- **Setting a slot up:** a belt or underground belt on the tile just outside a slot, at the gate's front edge, sets it up. The gate then runs a belt of the same tier from its edge to the ring. A splitter, two tiles wide, sets up nothing.
  - **Sending:** a belt pointing into the gate, or an underground belt's exit pointing in.
  - **Receiving:** a belt leading away from it, or an underground belt's entrance leading away.
  - **Speed:** the slot runs at the speed of that belt, from the transport belt to the turbo transport belt. An underground belt counts as the belt of its speed.
  - **Look:** inside the gate the belt is the gate's own conveyor, dark steel slats with a cyan chevron every tile showing the way it runs, between studded edge strips. It looks the same for every tier and moves at the speed of the belt that feeds the slot.
  - **Turning the belt round** turns the slot round. What was on the slot's run is spilled beside the gate's front corner.
- **Carrying items:** while a connection is open, each sending slot of the dialing gate feeds the mirrored slot on the far gate, as someone walking through would see it: the westmost slot feeds the far gate's eastmost slot, and each belt's left lane stays its left lane. Travel is one way, so the receiving gate's sending slots carry nothing.
- **Backing up:** a slot with nothing opposite it, a closed connection, and an iris that is not fully open at either gate all stop the items, and the belt backs up. Nothing is lost.
- **Frost:** on a frozen gate, frost covers the belts in its slots too.
- **Rails:** the rails of station mode take slots. One lane in the middle leaves four slots, two on each side. Two lanes leave the two slots between them.
- **The kawoosh:** belts in front of a gate lie in its zone and are destroyed at every lock, with the items on them, unless the gate's iris is closed. A slot keeps its setting while its belt waits as a ghost for robots to rebuild it. Mining the belt, or removing its ghost, clears the slot, and what was on its run is spilled beside the gate's front corner, clear of the kawoosh.

**Example:** a Nauvis gate with six turbo belts into it, connected to a Vulcanus gate with six turbo belts out of it, moves 360 items a second. With fast belts out of the Vulcanus gate instead, the slots carry 30 items a second each, 180 in all.

### Characters, vehicles, and wildlife

![An engineer walks and a car drives into the open Nauvis gate, and both come out at Vulcanus](docs/travel.gif)

Everything comes out mirrored, as someone walking through would see it: what goes in on the east side of the ring comes out on the west side of the far one.

- **On foot:** The jump takes about 3 seconds, during which the camera follows the character to the destination. The character then walks five tiles south, clear of the gate. Cancelling the cutscene skips the wait.
- **Vehicles:** Cars, tanks, and Spidertrons jump once their center enters the ring. This works with a crew, with passengers, with no one aboard, or with a remote driver. Crew, cargo, fuel, ammunition, and equipment grids travel with the vehicle.
  - Remote drivers return to normal view on the origin surface when the vehicle enters.
  - Arriving vehicles face south and drive five tiles clear. Spidertron autopilot queues are cleared.
  - An arriving car or tank hits what stands in its path, as it would anywhere. A car arriving behind a character still standing in front of the ring runs the character over.
  - Vehicles that cannot exist on the destination surface stay at the origin ring.
  - An arriving Spidertron cannot re-enter the gate it came out of for **1 s** while it walks clear. Other gates, vehicles, and characters are not affected.
- **Hostile wildlife:** Biters, spitters, and pentapods that wander into the front of a dialing gate cross to the receiving gate as well. They emerge south of the destination ring. Gates near active nests need defending.

### Heat and freezing

A finished gate has **twelve heat ports** on every planet, as a nuclear reactor does: four along each side, and one near each end of its back and front. Heat pipes connect to the gate only there.

- **Heat store:** the gate holds heat up to 1,000 °C, as a reactor does, and passes it on through its ports to pipes that run cooler. A hot gate is a large heat buffer for the base. On any planet, a gate joined to a heat network also takes heat from it.
- **A lot of mass:** one nuclear reactor beside the gate, heating nothing else, takes **10 minutes** to warm it from 15 °C to 30 °C.
- **Upkeep:** a gate above 15 °C loses **5 MW** of heat, an eighth of a reactor.
- **Glow:** from 350 °C the gate's hoses, conduits, feed cables, and vents glow as heat pipes do, and the address glyphs engraved in its ring's inner track glow too. Both are at full strength at 1,000 °C.

![A gate on Nauvis at night, ringed by heat pipes and heated from cold to 1,000 °C: its hoses and conduits glow and so do the address glyphs on the ring](docs/heat.gif)

On surfaces that require heating, such as Aquilo, the gate is **warm at 30 °C**, like any other Aquilo building. Below that, it is frozen. A gate heated far above 30 °C stays warm for a long time after its heat is cut: filled to 1,000 °C, about 75 hours.

![A frozen gate on Aquilo warmed through its east heat ports until it thaws and its ports glow (a timelapse)](docs/freeze.gif)

Without heat, the gate freezes:
- Ice covers the gate and its status lights go dark.
- Charging stops, and the stored charge leaks away.
- The gate cannot open to send travellers.

A frozen gate still **receives** travellers and trains from a warm dialing gate. Construction Sites and Assembling Stargates keep accepting materials and assembling in the cold. They have the finished gate's heat store and ports from the start, so heat piped in while the gate is built stays in the finished gate. They show frost while that store is below 30 °C.

## Addresses

Every planet has an **address** of seven glyphs from the Fulgoran script. Six **coordinate glyphs** fix the planet. The seventh, the **point of origin**, is a glyph of the planet's own. A gate dials the destination's six coordinates and then its own planet's point of origin, as in the Stargate shows. Space platforms and surfaces that are not planets have no address.

The addresses are for players to discover. A gate's window shows its own planet's address, and the address book fills as the force reaches new planets. Each Space Age address describes its planet in words of the Fulgoran script, so a reader of the script can work out the rest.

A planet added by another mod gets an address and a point of origin derived from its name. It is the same in every save with the same mods.

- The gate window shows its planet's address. Hovering over it lists what each glyph means.
- Each glyph is also a **virtual signal**, under the signals tab: 32 coordinate glyphs, and one point of origin for each planet.
- Each force keeps an **address book** of the planets it knows. A planet joins it when a player of the force arrives there (looking at it in remote view does not count), or when the force builds a gate there. When the mod is added to an existing save, planets whose landing area the force has explored count too. The gate window's **Destination** list shows it.

## Power consumption

Each gate has its own **10 GJ superconducting capacitor bank** instead of drawing a fixed wattage. The bank powers only its own gate. It never discharges back into the grid and does not count as accumulator capacity.

| Gate state | Capacitor behavior | Network power draw |
| --- | --- | --- |
| **Disengaged (idle)** | Self-discharges at 0.5% per second (50 MW when full; drops to 37% in 200 s) | 0 W (50 MW if **Keep charged when disengaged** is ticked) |
| **Charging (closed)** | Fills 0 → 10 GJ (~10 s on ample surplus power) | Up to 1.05 GW (1 GW charge + 50 MW leak) |
| **Dialing and forming** | The dialing computer draws 8 GJ over 17.5 s, seven chevrons, then the veil forms for 2 s | About 1.5 GJ retained, after the leak during the dial |
| **Open (refilling)** | Sustains 1 GW wormhole upkeep while refilling 8.5 GJ (~42 s) | Up to 1.25 GW (1 GW upkeep + 50 MW leak + 200 MW refill) |
| **Open (full)** | Holds 10 GJ steady | 1.05 GW (1 GW upkeep + 50 MW leak) |

The bank protects factory production:
- It raises its demand gradually while the grid is **100%** satisfied.
- It backs off at once when generation falls short.
- Several gates on one grid share the surplus automatically.

Accumulators on the grid still discharge into an open gate if generators fall behind. If the bank drains to **0 J**, the gate closes and must recharge to the full **10 GJ** before it can reopen.

Status lights are cyan in normal operation. They turn yellow during activation and veil formation, and back to cyan once the gate is open. They turn red while charging, or when an open gate receives less than **1 GW**. A closed gate with no power reaching it (off the grid, or on a network with no generation) stays unlit.

Formulas, decay curves, and sharing charts: [Power bank mechanics](../docs/power.md). That page describes Stargate's one-second activation; here the same 80 % is spread over the dial.

### Lightning

A finished gate catches lightning, as a lightning collector does. In the Stargate shows a gate takes in electrical energy, and one was once dialed on the power of a lightning bolt.

- **Strikes:** a strike that falls near the gate is drawn to its top chevron. It spares the buildings around the gate, and the gate itself takes no electric damage.
- **Charge:** each strike adds its whole 1 GJ to the capacitor bank, a tenth of its 10 GJ. Ten strikes fill an empty bank. A full bank takes no more.
- **Off the grid:** lightning charges a gate with no power connection too. That charge leaks at the usual 0.5 % a second.

Lightning comes only on planets that have it, such as Fulgora in a storm. It does not replace the grid: an open gate needs 1 GW without a break.

![A gate on Fulgora at night: two strikes, one beside it and one on its front, are drawn to its top chevron](docs/lightning.gif)

## Train station mode

Researching **Stargate Rail Transit** enables the **Train station** selector in the gate window. Each layout places ramped tracks through the gate. It also adds a hidden train stop named after the gate, which trains drive towards but never stop at.

![A train from Nauvis to Vulcanus: it waits at the entry signal while both irises hold the kawoosh, then goes in carriage by carriage on the east lane and drives out on Vulcanus's west lane](docs/train.gif)

The gate's 14-tile width is split into 4 tiles of side platform, a 2-tile rail lane, a 2-tile center median, a second 2-tile rail lane, and 4 tiles of side platform. All build stages snap to the 2×2 rail grid, so player rails line up with the gate's tracks at its south edge.

- **Single track, bidirectional:** One central lane carries both departures (northbound) and arrivals (southbound). It is simple to connect. However, a train cannot enter while another train is on the receiving gate's track.
- **Double track, right-hand or left-hand running:** Separate departure and arrival lanes, each two tiles from the center line (4 tiles apart). The setting picks which lane the gate's own trains go in by. Travel is one way, so a connection carries trains in one direction at a time; the other lane takes trains when the far gate dials back.

A train comes out of the far gate at the mirror image of the lane it went in by, as everything that goes through does: a train going in on a gate's east lane comes out on the far gate's west lane. The far gate's setting does not move it. What happens there depends on what the far gate has on that lane:

| Far gate's lane | Result |
| --- | --- |
| Its arrival lane | The train drives out, as intended. |
| Its departure lane | The train drives out against that lane's direction, and the signals beyond decide where it can go. |
| No rail (a belt slot, the median, or a gate that is not a station) | Each carriage is wrecked in front of the ring. Its driver survives. |

Worked example: two right-hand gates match, since one's east departure lane mirrors onto the other's west arrival lane. A right-hand gate connected to a single-track gate does not: its trains would come out two tiles west of the single track. Automatic trains therefore wait at the entry signal while the far gate has no rail on the mirrored lane, as they do for a closed far iris, and the gate window says so. A train driven by hand into the gate goes in anyway and is wrecked.

A single-track gate keeps four belt slots beside its rail, so one connection carries a train and four belts at once:

![A single-track gate on Nauvis sends a train and four belts of plates to Vulcanus through one connection](docs/station.gif)

Clicking a station gate, or its station on the map, opens the Stargate window. Renaming the gate renames its station.

Characters, vehicles, and units can still use a station gate. They emerge along the center median on double-track gates, or beside the rail on single-track gates, on the side opposite to the one they went in on.

### Cross-planet train schedules

Trains cannot find a path to a station on another planet. To cross between planets, a schedule lists the gate's station as a stop before the stations on the far side. Trains drive into the gate's station without stopping, come out of the gate it is connected to, and continue to the next stop. The gate does not check where a train is going: a train that reaches an open gate goes to whatever planet it is connected to. Dialing the right planet before a train arrives is the job of the player's circuits ([Dialing by circuit](#dialing-by-circuit)).

The train schedule window only lists stations on the train's current planet. However, it keeps stops that were added on another planet. A two-planet route is therefore built in two steps:

1. On the first planet, add the local stations and then the gate leading to the second planet.
2. Send the train through the gate, either automatically or by driving it manually. On the second planet, add the stations there, followed by the gate leading back.

Worked example: a station gate named "Nauvis Gate" on Nauvis and another named "Vulcanus Gate" on Vulcanus, each its planet's primary gate. Each dials the other planet in turn, for example by a circuit that switches between them on a timer.

| Stop | Planet | Action |
| --- | --- | --- |
| Iron Plate Pickup | Nauvis | Load iron plates. |
| Nauvis Gate | Nauvis | Pass through to Vulcanus. |
| Iron Plate Drop | Vulcanus | Unload iron plates. |
| Vulcanus Gate | Vulcanus | Pass through to Nauvis. |

With one active gate per planet, a train going out and a train coming back cannot pass at the same time: Vulcanus Gate can only dial Nauvis once Nauvis Gate has closed its connection.

**Tip:** A train sent to a station on another planet without a gate stop before it reports "No path". Manually driving the train through the gate also gets it moving again, but the schedule still needs the gate stop for the next trip.

### Signaling and transit rules

1. **Built-in entry signal:** Each gate has its own rail signal at the entrance of the departure lane. It shows whether a train can go through now. It turns green when all of these are true:
   - The gate is dialing out and open, and its own iris, if it has one, is fully open.
   - The receiving gate is in station mode, with no other train emerging.
   - The rail block just past the receiving gate's south exit is clear.
   - The receiving gate's exit track continues unbroken past its kawoosh's reach, 8 tiles past its south edge.
   - The receiving gate's iris, if it has one, is fully open.

   A receiving gate's entry signal stays red: travel is one way.

   Otherwise the signal is red. Automatic trains wait at the entrance as usual, without "No path" alerts. Player signals cannot be placed inside the gate.

   A train waiting at the entry signal stands in the kawoosh's zone, and is destroyed whenever a connection locks at the gate, as the dialing or the receiving gate. Hold trains back with a **chain signal at least 8 tiles past the gate's south edge**. The kawoosh also destroys the rails between the gate and that signal, so construction robots must rebuild them before the train can go on. The kawoosh at the receiving gate destroys its exit rails too, and its entry signal stays red until they are rebuilt. The gate's status line then reads "Connected to Vulcanus, but trains wait: no track out of its gate yet". A train driven by hand still goes, and is wrecked. The entry signal turns green only once the veil has formed, after the kawoosh, and a train waiting at the chain signal drives through once its rails are back.
2. **Entering:** Trains head for the gate's hidden stop behind the ring. They are captured at full speed when the front crosses the south edge. An automatic train that has reserved a green entry signal continues as at any rail signal, but if the gate closes before it arrives, it waits at the closed gate's edge. Manually driven trains ignore red signals and enter any open dialing gate. A train driven by hand into a receiving gate stops behind the ring. One driven into a closed gate stops behind the ring too and leaves once it opens, but it stands in the kawoosh's zone, and the next lock destroys it.
3. **Transfer and arrival:** Each locomotive or wagon disappears into the veil one at a time. It emerges southbound from the receiving gate, coupled to the carriage ahead. Each carriage keeps its cargo, fluid temperature, fuel, equipment grid, quality, health, color, train group, interrupts, and seated drivers. Remote drivers are ejected, as with vehicles. An automatic train drives on to its next stop from its first carriage and takes branches normally while the rest keep emerging, even when it comes out wagons first, pushed by a rear locomotive.
4. **No chained gates:** A train cannot drive from one connection straight into another. The gate it comes out of holds its planet's one connection, so no other gate there can be open.
5. **The cut:** A connection closes at once, as when the dialing gate is switched off, loses power, freezes, or its circuit or destination changes. A train passing through is cut. Carriages already through arrive and drive on. The carriage crossing the horizon is destroyed with its cargo and anyone riding in it. Carriages behind it stay at the dialing gate, stopped, with their schedule back. They stand in the kawoosh's zone, so the next lock destroys them unless they are driven out first. Circuits that close a gate should wait until its **Train passing** signal reads 0.
6. **Blocked exits and collisions:** If the emerging train slows or stops before its tail clears the ring (a red signal, parked train, station, or dead end), the gate pushes it straight forward until every carriage is clear. If the front hits something that cannot move, any carriages still in the ring or not yet emerged collide and are destroyed with their cargo. Seated drivers are thrown clear onto the platform.

**Tip:** On the arrival side, place the first rail signal at least one longest-train length plus 8 tiles past the gate, so a train waiting at it stays clear of the kawoosh's zone. The track between the gate and that signal then always has room for an arriving train. Place junctions and stations after it.

## Compatibility and technical details

- **Dependencies:** `base >= 2.1.0` and `space-age >= 2.1.0`. Gates use Space Age materials and science, freeze on Aquilo, and cannot be built without gravity. Stargate Network cannot be used together with Stargate.
- **Other mods:** overhaul mods can replace the construction site's materials in their data or data-updates stage, through `data.raw["mod-data"]["bte-sgn-construction-bill"].data.requirements`, a list of `{name = <item>, amount = <count>}`. Amounts are rounded up to whole stacks. The kit recipe (`bte-sgn-construction-kit`) and the three technologies are ordinary prototypes, so their ingredients, science packs, and prerequisites can be edited like any other from a mod that loads after Stargate Network. Their names must stay the same.
- **Existing saves:** The mod can be added to a running late-game save. It cannot be added to a save that uses Stargate, and Stargate gates are not converted.
- **Technical references:**
  - [Stargate architecture and grid geometry](docs/architecture.md): in-game appearance, rail grid alignment, exact-stack construction slots, ground artwork and elevated arch, collision barriers, and Aquilo frost.
  - [Portal transit](docs/portal-transit.md): cross-surface cutscenes, and vehicle and unit transfer.
  - [Stargate railway mechanics](docs/railway.md): stop braking geometry, carriage cloning, coupling guards at high speed, chaining several gates, curved-approach rendering quirks, and a comparison with RiftRail and the Space Exploration space elevator.
  - [Power bank mechanics](../docs/power.md): shared capacitor model, self-discharge, and surplus sharing.
  - [Plan](PLAN.md): the agreed show-accurate design and what is still open.
- **Asset attribution:** All construction stages, ring and track sprites, the velarium asteroid chunk, remnants, map markers, GUI track diagrams, item and technology icons, and gate, dial, dialing console, and train sounds are original assets generated by scripts in this repository. The glyph signal icons are rendered from the Noto Sans Tifinagh and Noto Sans Carian fonts (SIL Open Font License 1.1). The velarium plate's icon is the base game's iron plate icon, recoloured by a script in this repository; Factorio's terms allow works derived from its assets in a mod, and Wube keeps its rights to them. The call-out voice is generated with [Piper](https://github.com/OHF-Voice/piper1-gpl) and its en_US John voice (MIT), which was trained on public-domain LibriVox recordings.
