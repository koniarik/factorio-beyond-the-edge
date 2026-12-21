-- Checks dialing between planets in a headless save (stargate-network/scripts/gate.lua, PLAN.md
-- "One Active Gate per Planet" and "Dialing"): the chevron sequence and its energy, the primary gate,
-- busy planets, a failed lock, one-way travel and the deadly receiving gate (with its arrival guard and
-- the harmless back of the ring), an incoming connection cancelling a dial, the older gate winning a
-- same-tick race, dialing by circuit, a rebuild mid-connection, another force's gate, a dial cancelled
-- part way, a planet with no gate, the primary gate moving on, the DHD (linking, primary, its checks,
-- speed, and energy, and the dome), and a gate refusing its own planet. Fails loudly on the first deviation.
local GATE = "bte-sgn-gate"
local CHEVRON_TICKS, CHEVRONS = 150, 7
local DIAL_TICKS = CHEVRON_TICKS * CHEVRONS
-- How much longer than its ticks a step with a `ready` check may wait for it.
local GRACE_TICKS = 1800

local function fail(message)
  error("STARGATE_DIALING_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
end

local function expect(label, actual, expected)
  local a, e = serpent.line(actual), serpent.line(expected)
  if a ~= e then
    fail(label .. ": expected " .. e .. ", got " .. a)
  end
end

local function near(label, actual, expected, tolerance)
  if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
    fail(label .. ": expected " .. expected .. " +- " .. tolerance .. ", got " .. tostring(actual))
  end
end

local function test(name, ...)
  return remote.call("bte-sgn-test", name, ...)
end

-- A gate's state signals on its red wire (scripts/gate.lua, write_outputs), as one line.
local function outputs(gate)
  local values = {}
  for _, name in ipairs({"kawoosh-ticks", "chevrons", "dialing", "connected", "receiving"}) do
    values[#values + 1] = name .. "=" .. remote.call("bte-sgn-test", "posts", gate.unit_number).status.get_signal({type = "virtual", name = "bte-sgn-" .. name}, defines.wire_connector_id.circuit_red)
  end
  return table.concat(values, " ")
end

local function state(gate)
  return test("state", gate.unit_number)
end

-- A planet's surface with a flat lab floor around x = 0 and x = 40.
local function planet_surface(name)
  local surface = name == "nauvis" and game.surfaces.nauvis or game.planets[name].create_surface()
  surface.request_to_generate_chunks({20, 0}, 3)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -24, 64 do
    for y = -24, 24 do
      tiles[#tiles + 1] = {name = "lab-dark-1", position = {x, y}}
    end
  end
  surface.set_tiles(tiles)
  for _, entity in pairs(surface.find_entities_filtered({area = {{-24, -24}, {64, 24}}})) do
    if entity.valid and entity.type ~= "character" then
      entity.destroy()
    end
  end
  return surface
end

-- A gate at x, with a generous supply of its own when `powered`.
local function gate(surface, x, powered)
  local entity = surface.create_entity({name = GATE, position = {x, 0}, force = "player", raise_built = true})
  if not entity then
    fail("could not build a gate on " .. surface.name .. " at " .. x)
  end
  if powered then
    surface.create_entity({name = "substation", position = {x - 8, -6}, force = "player"})
    local source = surface.create_entity({name = "bte-sgn-test-dial-power", position = {x - 10, -6}, force = "player"})
    source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
  end
  return entity
end

-- Puts `entity` at dy tiles from `target`'s ring plane (positive in front), on the portal's centre line.
local function place(entity, target, dy)
  entity.teleport({target.position.x + 1, target.position.y + 3 + dy})
end

-- Whether a gate is full, so "does not dial" cannot mean "still charging".
local function full(gate)
  return test("charge", gate.unit_number) >= 0.999
end

-- A constant combinator wired to `target`'s circuit terminal, holding `slots` ({type, name, count}).
local function signals(target, slots)
  local combinator = storage.combinator
  if not (combinator and combinator.valid) then
    combinator = target.surface.create_entity({name = "constant-combinator", position = {target.position.x - 4, 8}, force = "player"})
    combinator.get_wire_connector(defines.wire_connector_id.circuit_red, true)
      .connect_to(remote.call("bte-sgn-test", "posts", target.unit_number).control.get_wire_connector(defines.wire_connector_id.circuit_red, true))
    storage.combinator = combinator
  end
  local behavior = combinator.get_or_create_control_behavior()
  local section = behavior.get_section(1) or behavior.add_section()
  for i = 1, 10 do
    section.clear_slot(i)
  end
  for i, slot in ipairs(slots) do
    section.set_slot(i, {value = {type = slot[1], name = slot[2], quality = "normal"}, min = slot[3]})
  end
end

local function g()
  return storage.g
end

-- The store's fraction after `ticks` of a dial from full: the dialing computer draws 80 % of it evenly
-- over the dial while it leaks 0.5 % of what it holds a second (docs/power.md).
local function after_dial(ticks, start, share, dial_ticks)
  local k, rate = 0.005, (share or 0.8) / ((dial_ticks or DIAL_TICKS) / 60)
  local t = ticks / 60
  return ((start or 1) + rate / k) * math.exp(-k * t) - rate / k
end
-- A DHD dial: 7 chevrons of 45 ticks, 10 % cheaper than the computer's 80 %.
local DHD_TICKS, DHD_SHARE = 45 * CHEVRONS, 0.8 / 1.1

-- {ticks after the previous step, function, ready = function}
local steps = {
  {1, function()
    storage.phase = "setup"
    -- Ghosts on death come with Construction Robotics, as a player has it by the time of gates.
    game.forces.player.technologies["construction-robotics"].researched = true
    game.forces.player.technologies["bte-sgn-experimental-gates"].researched = true
    local nauvis, vulcanus, gleba, fulgora = planet_surface("nauvis"), planet_surface("vulcanus"),
      planet_surface("gleba"), planet_surface("fulgora")
    -- Built in this order, so unit numbers (age) run N1 < V1 < V2 < G1 < N2 < F1.
    storage.g = {
      n1 = gate(nauvis, 0, true), v1 = gate(vulcanus, 0, false), v2 = gate(vulcanus, 40, true),
      g1 = gate(gleba, 0, true), n2 = gate(nauvis, 40, true), f1 = gate(fulgora, 0, false)
    }
    expect("the oldest gate on Vulcanus is its primary", test("primary", "vulcanus"), g().v1.unit_number)
    expect("a gate with no destination stays idle", state(g().n1).dial_planet, nil)
    -- Every sound the dial and the DHD play (headless runs cannot hear them, but can resolve them).
    for _, name in pairs({"dial-spin-short", "dial-spin-long", "dial-chevron", "dial-lock", "dial-fail",
        "dial-rumble-short-1", "dial-rumble-short-2", "dial-rumble-short-3", "dial-rumble-long-1",
        "dial-rumble-long-2", "dial-rumble-long-3", "dial-incoming", "dhd-key", "dhd-dome", "voice-encoded-1",
        "voice-encoded-2", "voice-encoded-3", "voice-encoded-4", "voice-encoded-5", "voice-encoded-6",
        "voice-locked-7", "voice-will-not-lock", "voice-incoming"}) do
      expect("the sound bte-sgn-" .. name .. " exists", helpers.is_valid_sound_path("bte-sgn-" .. name), true)
    end
    test("record_sounds")
    -- In the kawoosh's zone at both gates of the first dial (12 tiles south of the ring plane at y 3,
    -- x -2 to 4), and just outside it.
    storage.doomed = {
      nauvis.create_entity({name = "character", position = {1, 6}, force = "player"}),
      nauvis.create_entity({name = "car", position = {1, 10}, force = "player"}),
      nauvis.create_entity({name = "item-on-ground", position = {0, 12}, stack = {name = "iron-plate", count = 5}}),
      vulcanus.create_entity({name = "character", position = {1, 8}, force = "player"}),
      vulcanus.create_entity({name = "small-biter", position = {1, 13}, force = "enemy"}),
      -- Buildings too.
      nauvis.create_entity({name = "transport-belt", position = {2.5, 12.5}, direction = defines.direction.north, force = "player"}),
      nauvis.create_entity({name = "stone-wall", position = {-1.5, 13.5}, force = "player"}),
      -- A landmine (not a building to the engine) and a rock (no item, but wild) die as well.
      nauvis.create_entity({name = "land-mine", position = {3.5, 5.5}, force = "player"}),
      nauvis.create_entity({name = "big-rock", position = {-1, 9}}),
    }
    storage.doomed[2].set_driver(nauvis.create_entity({name = "character", position = {1, 10}, force = "player"}))
    storage.doomed[#storage.doomed + 1] = storage.doomed[2].get_driver()
    storage.doomed[5].disabled_by_script = true
    storage.spared = {
      nauvis.create_entity({name = "character", position = {1, 16}, force = "player"}),
      nauvis.create_entity({name = "character", position = {6.5, 8}, force = "player"}),
      nauvis.create_entity({name = "transport-belt", position = {2.5, 16.5}, direction = defines.direction.north, force = "player"}),
      -- A building placed by no item, like another mod's hidden part: spared, as nothing could rebuild it.
      nauvis.create_entity({name = "bte-test-hidden-helper", position = {3, 7}, force = "player"}),
    }
    for _, entity in pairs(storage.doomed) do
      if not (entity and entity.valid) then
        fail("could not place a kawoosh victim")
      end
    end
    test("set_target", g().n1.unit_number, "vulcanus")
  end},

  -- The chevron sequence: seven chevrons of 2.5 s, drawing the activation energy as they encode.
  {1, function()
    storage.phase = "dial"
    storage.dial_start = game.tick
    expect("the dial starts at chevron one", state(g().n1).chevron, 1)
  end, ready = function()
    return state(g().n1).dial_planet == "vulcanus"
  end},
  {DIAL_TICKS / 2, function()
    expect("halfway through, chevron four is encoding", state(g().n1).chevron, 4)
    expect("three chevrons are lit on the dialing gate", test("chevrons", g().n1.unit_number), 3)
    expect("and on the gate it is dialing, in step", test("chevrons", g().v1.unit_number), 3)
    expect("but not on another gate there", test("chevrons", g().v2.unit_number), 0)
    expect("the dialing gate outputs its dial", outputs(g().n1), "kawoosh-ticks=0 chevrons=3 dialing=1 connected=0 receiving=0")
    expect("the gate it dials outputs its chevrons", outputs(g().v1), "kawoosh-ticks=0 chevrons=3 dialing=0 connected=0 receiving=0")
    near("half the activation energy is drawn", test("charge", g().n1.unit_number), after_dial(DIAL_TICKS / 2), 0.01)
  end},
  {1, function()
    storage.phase = "lock"
    local n1, v1 = state(g().n1), state(g().v1)
    expect("chevron seven locks onto Vulcanus's primary gate", n1.partner, g().v1.unit_number)
    expect("the primary gate receives", v1.incoming, g().n1.unit_number)
    expect("the younger gate on Vulcanus is untouched", state(g().v2).incoming, nil)
    near("the computer dial spent 80 % of the store, besides its leak", test("charge", g().n1.unit_number), after_dial(DIAL_TICKS), 0.01)
    near("the lock came after seven chevrons", game.tick - storage.dial_start, DIAL_TICKS, 6)
    -- On the lock tick the kawoosh has just begun: its 90 ticks count down on the output.
    local kawoosh = remote.call("bte-sgn-test", "posts", g().n1.unit_number).status.get_signal({type = "virtual", name = "bte-sgn-kawoosh-ticks"}, defines.wire_connector_id.circuit_red)
    expect("the kawoosh's ticks left are on the output", kawoosh >= 85 and kawoosh <= 90, true)
  end, ready = function()
    return state(g().n1).partner ~= nil
  end},
  {125, function()
    expect("the dialing gate opens once its veil formed", test("is_open", g().n1.unit_number), true)
    expect("the receiving gate shows its horizon", state(g().v1).receiving, true)
    expect("the receiving gate does not send", test("is_open", g().v1.unit_number), false)
    expect("all seven chevrons are lit at both ends", test("chevrons", g().n1.unit_number) .. test("chevrons", g().v1.unit_number), "77")
    expect("the connected dialing gate's outputs, the kawoosh over", outputs(g().n1), "kawoosh-ticks=0 chevrons=7 dialing=0 connected=1 receiving=0")
    expect("and the receiving gate's", outputs(g().v1), "kawoosh-ticks=0 chevrons=7 dialing=0 connected=1 receiving=1")
    -- The kawoosh at both gates destroyed everything in its zone, the car's driver too, and spared
    -- what stood past its reach or beside it.
    for index, entity in pairs(storage.doomed) do
      expect("the kawoosh destroyed victim " .. index, entity.valid, false)
    end
    for index, entity in pairs(storage.spared) do
      expect("the kawoosh spared bystander " .. index, entity.valid, true)
    end
    local ghosts = {}
    for _, ghost in pairs(g().n1.surface.find_entities_filtered({name = "entity-ghost", area = {{-2, 3}, {4, 15}}})) do
      ghosts[ghost.ghost_name] = true
    end
    expect("the buildings it destroyed left ghosts for robots to rebuild", ghosts["transport-belt"] and ghosts["stone-wall"], true)
    expect("but not the gate", g().n1.valid, true)
    for _, entity in pairs(storage.spared) do
      entity.destroy()
    end
    -- The dial's sounds, in order (docs/architecture.md, "Dial sounds"): a dialing-computer dial
    -- speaks every chevron, and the gate it reaches clunks in step and locks with the connection.
    local heard, chevron_ticks = {n1 = {}, v1 = {}}, {}
    for _, entry in pairs(test("sounds")) do
      for key, gate in pairs({n1 = g().n1, v1 = g().v1}) do
        if entry.gate == gate.unit_number and entry.sound ~= "open" and entry.sound ~= "close" then
          heard[key][#heard[key] + 1] = entry.sound
          if key == "n1" and entry.sound == "dial-chevron" then
            chevron_ticks[#chevron_ticks + 1] = entry.tick - storage.dial_start
          end
        end
      end
    end
    local dialer = {"dial-spin-long"}
    for k = 1, 6 do
      for _, name in ipairs({"dial-chevron", "voice-encoded-" .. k, "dial-spin-long"}) do
        dialer[#dialer + 1] = name
      end
      if k >= 4 then
        dialer[#dialer + 1] = "dial-rumble-long-" .. (k - 3)
      end
    end
    dialer[#dialer + 1], dialer[#dialer + 2] = "dial-lock", "voice-locked-7"
    expect("the dialing gate's sounds", table.concat(heard.n1, " "), table.concat(dialer, " "))
    expect("the receiving gate's sounds", table.concat(heard.v1, " "), "dial-chevron dial-incoming voice-incoming"
      .. string.rep(" dial-chevron", 5) .. " dial-lock")
    for k, tick in ipairs(chevron_ticks) do
      near("chevron " .. k .. " clunks as it encodes", tick, k * CHEVRON_TICKS, 4)
    end

    storage.phase = "busy planets"
    test("set_target", g().v2.unit_number, "nauvis")
    test("set_target", g().n2.unit_number, "gleba")
    test("set_target", g().g1.unit_number, "vulcanus")
    storage.walker = g().n1.surface.create_entity({name = "character", position = {1, 3}, force = "player"})
    storage.intruder = g().v1.surface.create_entity({name = "character", position = {1, 3}, force = "player"})
  end},

  -- One-way travel: the receiving gate destroys what enters it, the dialing gate sends.
  {60, function()
    storage.phase = "one way"
    expect("whatever enters the receiving gate is destroyed", storage.intruder.valid and storage.intruder.health, false)
    expect("V2 and N2 are full", full(g().v2) and full(g().n2), true)
    expect("a gate on a planet with an active gate does not dial", state(g().v2).dial_planet, nil)
    expect("nor does the other gate on the dialing planet", state(g().n2).dial_planet, nil)
    expect("a gate on a free planet dials a busy one", state(g().g1).dial_planet, "vulcanus")
  end},
  {1, function()
    local walker = storage.walker
    expect("the traveller arrives in front of the receiving gate",
      walker.surface == g().v1.surface and walker.position.y > g().v1.position.y + 4.5, true)
    -- Just out of the receiving gate, it is safe from its horizon for a moment.
    place(walker, g().v1, 0.5)
    -- Back of the ring: seen behind, then in the portal in front of the plane.
    storage.backer = g().n1.surface.create_entity({name = "character", position = {1, 0}, force = "player"})
    storage.back_v = g().v1.surface.create_entity({name = "character", position = {1, 0}, force = "player"})
    -- Fast from the front: seen in front of the portal, then already behind the plane inside it.
    storage.fast = g().n1.surface.create_entity({name = "character", position = {1, 7}, force = "player"})
  end, ready = function()
    return storage.walker.valid and storage.walker.surface == g().v1.surface
  end},
  {6, function()
    storage.phase = "sides"
    expect("a traveller just out of the receiving gate is not destroyed", storage.walker.valid, true)
    place(storage.backer, g().n1, 0.5)
    place(storage.back_v, g().v1, 0.5)
    place(storage.fast, g().n1, -0.5)
  end},
  {6, function()
    expect("coming through the back of the dialing gate does not travel", storage.backer.valid and storage.backer.surface.name, "nauvis")
    expect("coming through the back of the receiving gate is harmless", storage.back_v.valid, true)
    expect("a fast traveller from the front still travels",
      storage.fast.valid and storage.fast.surface.name ~= "nauvis", true)
    storage.backer.destroy()
    storage.back_v.destroy()
  end},
  {200, function()
    place(storage.walker, g().v1, 0.5)
  end},
  {6, function()
    expect("once out of its guard, entering the receiving gate destroys it", storage.walker.valid, false)
    if storage.fast.valid then
      storage.fast.destroy()
    end
  end},
  {1, function()
    storage.phase = "will not lock"
    expect("a dial to a busy planet fails at chevron seven", state(g().g1).failure, "busy")
    expect("and its chevrons go dark", test("chevrons", g().g1.unit_number), 0)
    expect("it is not connected", state(g().g1).partner, nil)
    near("and the energy it drew is lost", test("charge", g().g1.unit_number), after_dial(DIAL_TICKS), 0.01)
    test("set_target", g().g1.unit_number, nil)
  end, ready = function()
    return state(g().g1).failure ~= nil
  end},

  -- Closing N1 frees both planets. V2 (dialing Nauvis) and N2 (dialing Gleba) start together; V2 is
  -- older, so it locks first, and its incoming connection cancels N2's dial on Nauvis.
  {1, function()
    storage.phase = "incoming cancels"
    test("set_enabled", g().n1.unit_number, false)
    expect("switching the dialing gate off closes the connection", state(g().n1).partner, nil)
    expect("its chevrons go dark", test("chevrons", g().n1.unit_number), 0)
    expect("and frees the receiving gate", state(g().v1).incoming, nil)
  end},
  -- A combinator's output reaches the circuit network a tick later.
  {1, function()
    expect("and its outputs clear", outputs(g().n1), "kawoosh-ticks=0 chevrons=0 dialing=0 connected=0 receiving=0")
  end},
  {1, function()
    local v2, n2 = state(g().v2), state(g().n2)
    expect("V2 reaches Nauvis's primary gate", v2.partner, g().n1.unit_number)
    expect("N2's dial was cancelled by the incoming connection", n2.failure, "incoming")
    expect("N2 is not connected", n2.partner, nil)
  end, ready = function()
    return state(g().v2).partner ~= nil
  end},

  -- A same-tick race: G1 (older) and N2 both dial Vulcanus from the same tick. The older gate wins.
  {1, function()
    storage.phase = "race"
    test("set_enabled", g().v2.unit_number, false)
    test("set_target", g().v2.unit_number, nil)
    for _, key in pairs({"g1", "n2"}) do
      local id = g()[key].unit_number
      test("set_enabled", id, false)
      test("set_charge", id, 0.3e9)
      test("set_target", id, "vulcanus")
    end
    test("set_enabled", g().g1.unit_number, true)
    test("set_enabled", g().n2.unit_number, true)
    expect("both dials start on the same tick", state(g().g1).dial_planet .. state(g().n2).dial_planet, "vulcanusvulcanus")
  end},
  {1, function()
    expect("the older gate wins the race", state(g().g1).partner, g().v1.unit_number)
    expect("the younger gate's dial will not lock", state(g().n2).failure, "busy")
  end, ready = function()
    return state(g().g1).partner ~= nil or state(g().n2).partner ~= nil
  end},

  -- Dialing by circuit: a planet signal, then six glyph signals valued 1 to 6 in chevron order.
  {1, function()
    storage.phase = "circuit"
    test("set_enabled", g().g1.unit_number, false)
    test("set_target", g().g1.unit_number, nil)
    test("set_target", g().n2.unit_number, nil)
    signals(g().n2, {{"space-location", "fulgora", 1}})
  end},
  {1, function()
    expect("a planet signal dials that planet", state(g().n2).partner, g().f1.unit_number)
    -- Vulcanus's address: world, flow, core, radiate, within, strike.
    local glyphs = {}
    for chevron, number in ipairs({18, 12, 3, 6, 19, 8}) do
      glyphs[chevron] = {"virtual", string.format("bte-sgn-glyph-%02d", number), chevron}
    end
    signals(g().n2, glyphs)
  end, ready = function()
    return state(g().n2).partner ~= nil
  end},
  {1, function()
    expect("glyph signals dial the planet they spell", state(g().n2).partner, g().v1.unit_number)
    expect("changing the destination closed the old connection", state(g().f1).incoming, nil)
  end, ready = function()
    return state(g().n2).partner == g().v1.unit_number
  end},

  -- A configuration change keeps the connection.
  {1, function()
    storage.phase = "rebuild"
    test("rebuild")
    expect("a rebuild keeps the dialing side", state(g().n2).partner, g().v1.unit_number)
    expect("and the receiving side", state(g().v1).incoming, g().n2.unit_number)
    -- A gate of another force dials Gleba, whose primary gate is the player's: the network is shared.
    signals(g().n2, {})
    test("set_enabled", g().n2.unit_number, false)
    storage.other = game.create_force("bte-sgn-dial-other")
    storage.o1 = g().f1.surface.create_entity({name = GATE, position = {40, 0}, force = storage.other, raise_built = true})
    g().f1.surface.create_entity({name = "substation", position = {32, -6}, force = storage.other})
    local source = g().f1.surface.create_entity({name = "bte-sgn-test-dial-power", position = {30, -6}, force = storage.other})
    source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
    test("set_target", storage.o1.unit_number, "gleba")
  end},
  {1, function()
    storage.phase = "forces"
    expect("another force's gate reaches the player's primary gate", state(storage.o1).partner, g().g1.unit_number)
    test("set_enabled", storage.o1.unit_number, false)
    -- A dial cancelled part way keeps the energy it has not drawn yet. N2 charges itself: forcing its
    -- store would upset the power bank's accounting of a gate in direct mode.
    test("set_target", g().n2.unit_number, "gleba")
    test("set_enabled", g().n2.unit_number, true)
  end, ready = function()
    return state(storage.o1).partner ~= nil
  end},
  {1, function()
    storage.start_charge = test("charge", g().n2.unit_number)
  end, ready = function()
    return state(g().n2).dial_planet == "gleba"
  end},
  {CHEVRON_TICKS * 3, function()
    storage.phase = "cancel"
    expect("N2 is dialing Gleba", state(g().n2).chevron, 4)
    expect("the switched-off gate it dials lights in step", test("chevrons", g().g1.unit_number), 3)
    test("set_enabled", g().n2.unit_number, false)
    storage.cancelled_charge = test("charge", g().n2.unit_number)
    near("the energy drawn so far is spent", storage.cancelled_charge, after_dial(CHEVRON_TICKS * 3, storage.start_charge), 0.01)
    expect("switching off cancels the dial", state(g().n2).dial_planet, nil)
    expect("without a failure", state(g().n2).failure, nil)
    expect("and the switched-off gate it dialed goes dark", test("chevrons", g().g1.unit_number), 0)
    test("record_sounds")
  end},
  {120, function()
    -- A cancelled dial falls quiet: no new spin, clunk, voice, or rumble on either gate.
    local heard = {}
    for _, entry in pairs(test("sounds")) do
      if entry.gate == g().n2.unit_number or entry.gate == g().g1.unit_number then
        heard[#heard + 1] = entry.sound
      end
    end
    expect("a cancelled dial plays nothing more", table.concat(heard, " "), "")
    -- Only the leak, 0.5 % a second, after the cancel.
    near("the rest stays in the store", test("charge", g().n2.unit_number), storage.cancelled_charge * math.exp(-0.005 * 2), 0.005)
    -- Aquilo has no gate: the dial fails at chevron seven.
    test("record_sounds")
    test("set_target", g().n2.unit_number, "aquilo")
    test("set_enabled", g().n2.unit_number, true)
  end},
  {1, function()
    storage.start_charge = test("charge", g().n2.unit_number)
  end, ready = function()
    return state(g().n2).dial_planet == "aquilo"
  end},
  {1, function()
    storage.phase = "no gate"
    expect("a dial to a planet with no gate will not lock", state(g().n2).failure, "no-gate")
    near("and loses the energy it drew", test("charge", g().n2.unit_number), after_dial(DIAL_TICKS, storage.start_charge), 0.01)
    local last = {}
    for _, entry in pairs(test("sounds")) do
      if entry.gate == g().n2.unit_number then
        last[#last + 1] = entry.sound
      end
    end
    expect("a failed lock slips and says so, without the lock sound",
      table.concat({last[#last - 1], last[#last]}, " ") .. (table.concat(last, " "):find("dial-lock") and " and locked" or ""),
      "dial-fail voice-will-not-lock")
    test("set_target", g().n2.unit_number, nil)
    -- The primary gate moves on when the oldest gate goes.
    g().v1.destroy()
    expect("the next oldest gate on Vulcanus becomes its primary", test("primary", "vulcanus"), g().v2.unit_number)
  end, ready = function()
    return state(g().n2).failure ~= nil
  end},

  -- The DHD: two beside N2, the first links and makes N2 Nauvis's primary gate, the second stays unlinked.
  {1, function()
    storage.phase = "dhd"
    local nauvis = g().n2.surface
    storage.dhd1 = nauvis.create_entity({name = "bte-sgn-dhd", position = {44, 10}, force = "player", raise_built = true})
    storage.dhd2 = nauvis.create_entity({name = "bte-sgn-dhd", position = {36, 10}, force = "player", raise_built = true})
    expect("a DHD links to the nearest gate", test("dhd", storage.dhd1.unit_number).gate, g().n2.unit_number)
    expect("its status says so", test("dhd", storage.dhd1.unit_number).status, "bte-sgn-dhd.linked")
    expect("a second DHD near the same gate stays unlinked", test("dhd", storage.dhd2.unit_number).gate, nil)
    expect("and says so", test("dhd", storage.dhd2.unit_number).status, "bte-sgn-dhd.unlinked")
    expect("a gate with a DHD is its planet's primary gate, before an older one", test("primary", "nauvis"), g().n2.unit_number)
    -- Gleba goes busy: G1 dials Fulgora.
    test("set_target", g().g1.unit_number, "fulgora")
    test("set_enabled", g().g1.unit_number, true)
  end},
  {1, function()
    -- The DHD checks first: no dial, no energy spent.
    test("set_target", g().n2.unit_number, "gleba")
    expect("a DHD refuses a busy planet at once", state(g().n2).failure, "dhd-busy")
    expect("without dialing", state(g().n2).dial_planet, nil)
    expect("or spending energy", full(g().n2), true)
    test("set_enabled", g().g1.unit_number, false)
    test("record_sounds")
  end, ready = function()
    return state(g().g1).partner ~= nil and full(g().n2)
  end},
  {1, function()
    storage.start_charge, storage.dial_start = test("charge", g().n2.unit_number), game.tick
    -- What the DHD window's call-out line shows (Dhd.callout_text) through the dial, each change once
    -- (on_tick). The window itself needs a player, which headless runs lack.
    storage.dhd_seen = {}
    -- And the ring's track (scripts/ring.lua): each frame it shows, in order, each change once.
    storage.ring_seen = {}
    -- And the lights on the dialing console (scripts/console_lights.lua): each count of chevrons shown.
    storage.lights_seen = {}
  end, ready = function()
    return state(g().n2).dial_planet == "gleba"
  end},
  {1, function()
    near("a DHD dial locks after seven chevrons of 0.75 s", game.tick - storage.dial_start, DHD_TICKS, 6)
    expect("the DHD window calls out each chevron", serpent.line(storage.dhd_seen),
      serpent.line({"bte-sgn-callout.encoded-1", "bte-sgn-callout.encoded-2", "bte-sgn-callout.encoded-3",
        "bte-sgn-callout.encoded-4", "bte-sgn-callout.encoded-5", "bte-sgn-callout.encoded-6", "bte-sgn-callout.locked-7"}))
    storage.dhd_seen = nil
    -- The track turned through the dial, both ways (a Milky Way gate's ring turns the other way for
    -- each chevron), and came to rest with the origin at the top (frame 0), its halves drawn.
    local frames, up, down = storage.ring_seen, false, false
    for k = 2, #frames do
      local step = (frames[k] - frames[k - 1]) % 66
      if step > 0 and step < 33 then up = true elseif step > 33 then down = true end
    end
    storage.ring_seen = nil
    local ring = test("ring", g().n2.unit_number)
    expect("the ring's track turned through the dial (" .. #frames .. " frames)", #frames > 20, true)
    expect("both ways", up and down, true)
    expect("and rests with the origin at the top", ring and ring.frame, 0)
    expect("no longer turning", ring and ring.turning, false)
    expect("its two halves drawn", ring and ring.drawn.low and ring.drawn.top, true)
    near("and draws 10 % less", test("charge", g().n2.unit_number), after_dial(DHD_TICKS, storage.start_charge, DHD_SHARE, DHD_TICKS), 0.01)
    expect("the connection reaches Gleba's primary gate", state(g().n2).partner, g().g1.unit_number)
    -- The dialing console lit a rim lens with each chevron, the key of each of Gleba's six coordinates
    -- as its chevron encoded, the centre lens at the lock, and its cyan lamps.
    expect("the dialing console lit its chevrons one by one", serpent.line(storage.lights_seen), serpent.line({1, 2, 3, 4, 5, 6, 7}))
    storage.lights_seen = nil
    local lights = test("console_lights", g().n2.unit_number)
    local want = {"bte-sgn-dhd-glow-lights"}
    for k, glyph in ipairs(test("address", "gleba").coordinates) do
      want[#want + 1] = "bte-sgn-dhd-chevron-" .. k
      want[#want + 1] = "bte-sgn-dhd-key-" .. glyph
    end
    want[#want + 1] = "bte-sgn-dhd-chevron-7"
    want[#want + 1] = "bte-sgn-dhd-glow-dome"
    expect("its lights: lamps, each lens, the six keys, and the centre lens", serpent.line(lights and lights.sprites), serpent.line(want))
    -- A DHD dial spins and rumbles for short chevrons and, too fast for the voice, speaks only the lock.
    local heard = {}
    for _, entry in pairs(test("sounds")) do
      if entry.gate == g().n2.unit_number then
        heard[entry.sound] = (heard[entry.sound] or 0) + 1
      end
    end
    expect("a DHD dial's sounds", {heard["dial-spin-short"], heard["dial-spin-long"], heard["dial-chevron"],
      heard["dial-rumble-short-1"], heard["dial-rumble-short-3"], heard["dial-rumble-long-1"], heard["voice-encoded-1"],
      heard["voice-locked-7"]}, {7, nil, 6, 1, 1, nil, nil, 1})
    -- The dome sets the gate's destination from the entered glyphs.
    expect("a glyph sequence that is no address is refused", test("press_dome", storage.dhd1.unit_number, {1, 2, 3, 4, 5, 6}), false)
    expect("the dome dials an address", test("press_dome", storage.dhd1.unit_number, {18, 12, 3, 6, 19, 8}), true)
    -- Twice: the refused press sounds too. The new destination then closes the connection.
    local domes = 0
    for _, entry in pairs(test("sounds")) do
      if entry.sound == "dhd-dome" and entry.dhd == storage.dhd1.unit_number then
        domes = domes + 1
      end
    end
    expect("the dome sounds at its DHD on every press", domes, 2)
    expect("it becomes the destination", state(g().n2).target, "vulcanus")
    -- Without its DHD, N2 takes the second one, still near.
    storage.dhd1.destroy({raise_destroy = true})
  end, ready = function()
    return state(g().n2).partner ~= nil
  end},
  {1, function()
    expect("a freed gate takes the unlinked DHD", test("dhd", storage.dhd2.unit_number).gate, g().n2.unit_number)
    storage.dhd2.destroy({raise_destroy = true})
  end},
  {1, function()
    expect("without a DHD the oldest gate is primary again", test("primary", "nauvis"), g().n1.unit_number)
    test("set_target", g().n2.unit_number, nil)
  end},

  -- A gate cannot dial its own planet.
  {1, function()
    storage.phase = "own planet"
    signals(g().n2, {})
    test("set_enabled", g().n1.unit_number, true)
    test("set_target", g().n1.unit_number, "nauvis")
  end},
  {120, function()
    expect("N1 is full", full(g().n1), true)
    expect("a gate does not dial its own planet", state(g().n1).dial_planet, nil)
    -- An indestructible building in the kawoosh's zone survives it.
    storage.phase = "indestructible"
    storage.wall = g().n1.surface.create_entity({name = "stone-wall", position = {1.5, 6.5}, force = "player"})
    storage.wall.destructible = false
    test("set_target", g().n1.unit_number, "fulgora")
  end},
  {100, function()
    expect("an indestructible building survives the kawoosh", storage.wall.valid, true)
    test("set_target", g().n1.unit_number, nil)
  end, ready = function()
    return state(g().n1).partner ~= nil
  end},
  -- A gate switched off before its first chevron: its outputs clear although it is not polled again.
  {1, function()
    storage.phase = "first chevron"
    test("set_target", g().n1.unit_number, "fulgora")
  end, ready = function()
    return full(g().n1)
  end},
  {1, function()
    expect("the gate is dialing", outputs(g().n1):find("dialing=1") ~= nil, true)
    test("set_enabled", g().n1.unit_number, false)
  end, ready = function()
    return state(g().n1).dial_planet == "fulgora" and remote.call("bte-sgn-test", "posts", g().n1.unit_number).status.get_signal({type = "virtual", name = "bte-sgn-dialing"}, defines.wire_connector_id.circuit_red) == 1
  end},
  {1, function()
    expect("switched off before its first chevron, its outputs clear", outputs(g().n1), "kawoosh-ticks=0 chevrons=0 dialing=0 connected=0 receiving=0")
    log("STARGATE_DIALING_TEST_PASS: chevrons, energy, primary gate, busy planets, one-way travel, cancelling, races, circuit dialing, DHD, and own planet")
  end}
}

script.on_event(defines.events.on_tick, function()
  local counts = storage.lights_seen
  if counts then
    local lights = test("console_lights", g().n2.unit_number)
    local count = lights and lights.count or 0
    if count > 0 and count ~= counts[#counts] then
      counts[#counts + 1] = count
    end
  end
  local frames = storage.ring_seen
  if frames then
    local ring = test("ring", storage.dhd1 and g().n2.unit_number)
    if ring and ring.frame ~= frames[#frames] then
      frames[#frames + 1] = ring.frame
    end
  end
  local seen = storage.dhd_seen
  if seen then
    -- From "Chevron one encoded" on: a call-out from an earlier step may still be floating.
    local callout = test("dhd", storage.dhd1.unit_number).callout
    if callout and callout ~= seen[#seen] and (#seen > 0 or callout == "bte-sgn-callout.encoded-1") then
      seen[#seen + 1] = callout
    end
  end
  storage.step = storage.step or 1
  storage.wait = (storage.wait or 0) + 1
  local step = steps[storage.step]
  if not step or storage.wait < step[1] then
    return
  end
  if step.ready and not step.ready() then
    if storage.wait > step[1] + GRACE_TICKS then
      storage.phase = (storage.phase or "") .. ", waiting at step " .. storage.step
      step[2]()
      fail("its ready check never held")
    end
    return
  end
  step[2]()
  storage.step, storage.wait = storage.step + 1, 0
end)
