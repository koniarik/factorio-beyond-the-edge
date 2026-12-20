-- The gate run by circuits alone (stargate-network/PLAN.md, "Automation"), each scenario built as a
-- player would build it, from vanilla parts and the gate's own outputs. Fails loudly on the first
-- deviation. With a 10-second limit and a 3.5 s dial (data-final-fixes.lua).
--   1. Timeout: the gate's Engage when condition on its open-ticks output closes it before the limit,
--      every time, so it never goes critical.
--   2. Rebuilding after the kawoosh, without an iris: the gate's own small logistic network holds its
--      building materials only while the gate is safe. Bulk inserters, run by a decider combinator on
--      the gate's outputs, empty its storage chest from the first chevron until the kawoosh is over,
--      so no robot sets out into the zone; robots then rebuild what it destroyed. Cutting the
--      roboport's power is not enough: an unpowered roboport still sends robots out on its stored
--      energy (seen in this test).
--   3. With an iris: both gates close their iris for the dial and the kawoosh, from their outputs, so
--      opening destroys nothing; belts then flow, and stop when the gate closes.
--   4. Two gates on each planet, a belt gate and a rail gate: the far planet picks its receiving gate
--      with the Primary signal, so Nauvis's belt gate reaches Vulcanus's belt gate, and once it has
--      closed, Nauvis's rail gate reaches Vulcanus's rail gate.
local GATE = "bte-sgn-gate"
local RED, GREEN = defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green
local function signal(name) return {type = "virtual", name = "bte-sgn-" .. name} end
local OPEN_TICKS, KAWOOSH, CHEVRONS, CONNECTED = signal("open-ticks"), signal("kawoosh-ticks"), signal("chevrons"), signal("connected")
local IRIS = signal("iris")
local CHECK = {type = "virtual", name = "signal-check"}
-- Slot x positions on a gate at {0, 0} (centre {1, 1}), and the tile just outside its front.
local SLOT_X, OUTSIDE_Y, FAR_Y = 0.5, 8.5, 30.5
-- In the kawoosh's zone in front of a gate at {0, 0} (x -2 to 4, 3 tiles either side of its centre), clear of the slot's belts.
local IN_ZONE = {{-1.5, 11.5}, {2.5, 11.5}}

local function fail(message)
  error("STARGATE_AUTOMATION_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
end

local function expect(label, actual, expected)
  local a, e = serpent.line(actual), serpent.line(expected)
  if a ~= e then
    fail(label .. ": expected " .. e .. ", got " .. a)
  end
end

local function test(name, ...)
  return remote.call("bte-sgn-test", name, ...)
end

local function floor(surface)
  surface.request_to_generate_chunks({0, 0}, 4)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -40, 70 do
    for y = -40, 40 do
      tiles[#tiles + 1] = {name = "lab-dark-1", position = {x, y}}
    end
  end
  surface.set_tiles(tiles)
  for _, entity in pairs(surface.find_entities_filtered({area = {{-40, -40}, {70, 40}}})) do
    if entity.valid and entity.type ~= "character" then
      entity.destroy()
    end
  end
  return surface
end

local function out(gate, which)
  return gate.get_signal(which, RED)
end

local function wire(a, a_id, b, b_id)
  a.get_wire_connector(a_id, true).connect_to(b.get_wire_connector(b_id, true), false)
end

-- A decider combinator beside `gate` reading its red outputs and sending `output` (1) while
-- `conditions` hold; its output wire of `colour` goes to `target`'s connector `target_id`.
local function decider(gate, position, conditions, output, target, target_id, colour)
  local combinator = gate.surface.create_entity({name = "decider-combinator", position = position, force = "player"})
  combinator.get_or_create_control_behavior().parameters = {conditions = conditions,
    outputs = {{signal = output, constant = 1, copy_count_from_input = false}}}
  wire(gate, RED, combinator, defines.wire_connector_id.combinator_input_red)
  local output_id = colour == GREEN and defines.wire_connector_id.combinator_output_green or defines.wire_connector_id.combinator_output_red
  wire(combinator, output_id, target, target_id)
  return combinator
end

local function condition(first, comparator, constant, compare_type)
  return {first_signal = first, comparator = comparator, constant = constant, compare_type = compare_type,
    first_signal_networks = {red = true, green = false}}
end

-- While a gate dials or is dialed, and while its kawoosh lasts: some chevrons and no connection yet,
-- or kawoosh ticks left. The circuit a player builds to keep things out of the zone.
local DANGER = {
  condition(CHEVRONS, ">", 0), condition(CONNECTED, "=", 0, "and"),
  condition(KAWOOSH, ">", 0, "or")}
-- The opposite: safe while no chevron is lit and no kawoosh is left, or connected with none left.
local SAFE = {
  condition(CHEVRONS, "=", 0), condition(KAWOOSH, "=", 0, "and"),
  condition(CONNECTED, "=", 1, "or"), condition(KAWOOSH, "=", 0, "and")}

-- Power beside a gate at {0, 0}: a source and two substations, the second reaching the circuits by
-- its front (an unpowered decider outputs nothing).
local function power(surface, dx)
  dx = dx or 0
  surface.create_entity({name = "substation", position = {dx - 8, -6}, force = "player"})
  surface.create_entity({name = "substation", position = {dx - 8, 4}, force = "player"})
  local source = surface.create_entity({name = "bte-sgn-test-automation-power", position = {dx - 10, -6}, force = "player"})
  source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
end

local function remove_gates()
  for _, surface in pairs(game.surfaces) do
    for _, gate in pairs(surface.find_entities_filtered({name = GATE})) do
      gate.destroy({raise_destroy = true})
    end
  end
end

local function count_at(surface, name, position)
  return #surface.find_entities_filtered({name = name, position = position, radius = 0.6})
end

-- A straight line of belts at x from the gate's front to FAR_Y, and the items on it.
local function line(surface, x, direction)
  local belts = {}
  for y = OUTSIDE_Y, FAR_Y do
    belts[#belts + 1] = surface.create_entity({name = "transport-belt", position = {x, y}, direction = direction,
      force = "player", raise_built = true})
  end
  return belts
end
local function items(surface, x)
  local n = 0
  for _, belt in pairs(surface.find_entities_filtered({type = "transport-belt", area = {{x - 0.4, OUTSIDE_Y - 0.4}, {x + 0.4, FAR_Y + 0.4}}})) do
    for l = 1, 2 do
      n = n + #belt.get_transport_line(l)
    end
  end
  return n
end

local steps = {
  -- Shared power for the Nauvis gates' capacitors, far from the robots' network.
  {1, function()
    storage.phase = "setup"
    game.forces.player.technologies["construction-robotics"].researched = true
    -- Bulk inserters move a stack a swing, as after their capacity research: the test's dial is
    -- 3.5 s, a real one 17.5 s.
    game.forces.player.bulk_inserter_capacity_bonus = 11
    local nauvis = floor(game.surfaces.nauvis)
    for _, name in pairs({"vulcanus", "gleba", "fulgora"}) do
      floor(game.planets[name].create_surface())
    end
    power(nauvis)
  end},

  -- 1. Timeout: Engage when open ticks < 400, read from the gate's own output through a red wire
  -- to a pole, closes the connection at 400 ticks, well before the 600-tick limit, and the gate
  -- dials again once its open ticks read 0.
  {1, function()
    storage.phase = "timeout"
    local nauvis = game.surfaces.nauvis
    local a = nauvis.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    game.planets.vulcanus.surface.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    local pole = nauvis.create_entity({name = "small-electric-pole", position = {-6.5, 9.5}, force = "player"})
    wire(a, RED, pole, RED)
    local behavior = a.get_or_create_control_behavior()
    behavior.circuit_enable_disable = true
    behavior.circuit_condition = {first_signal = OPEN_TICKS, comparator = "<", constant = 400}
    test("set_target", a.unit_number, "vulcanus")
    storage.a = a
  end},
  {1, function()
    storage.connected = game.tick
  end, ready = function() return test("state", storage.a.unit_number).partner ~= nil end},
  {360, function()
    expect("before the condition's 400 ticks the gate is still connected", test("state", storage.a.unit_number).partner ~= nil, true)
  end},
  {1, function()
    local held = game.tick - storage.connected
    if held < 395 or held > 440 then
      fail("the circuit closes the gate at 400 open ticks: closed after " .. held)
    end
    expect("closed by its circuit, it never went critical", test("state", storage.a.unit_number).critical, nil)
  end, ready = function() return test("state", storage.a.unit_number).partner == nil end},
  {1, function()
    storage.connected = game.tick
  end, ready = function() return test("state", storage.a.unit_number).partner ~= nil end},
  {1, function()
    expect("and the next time too", test("state", storage.a.unit_number).critical, nil)
    remove_gates()
  end, ready = function() return test("state", storage.a.unit_number).partner == nil end},

  -- 2. Rebuilding without an iris: the gate's network keeps its materials in a plain chest, and a
  -- decider combinator, true while the gate is safe, runs two bulk inserters: one fills the storage
  -- chest while safe, the other empties it into a second plain chest while not. A ghost placed once
  -- the dial is under way (its fourth chevron: the test's dial is 3.5 s, a real one 17.5 s) waits; the kawoosh destroys a chest in its zone; once it is over, robots
  -- rebuild both, and none is lost.
  {1, function()
    storage.phase = "robots"
    local nauvis = game.surfaces.nauvis
    local a = nauvis.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    game.planets.gleba.surface.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    nauvis.create_entity({name = "wooden-chest", position = IN_ZONE[1], force = "player"})
    -- The network's own power, a roboport, and its chests.
    local source = nauvis.create_entity({name = "bte-sgn-test-automation-power", position = {44, 8}, force = "player"})
    source.power_production, source.electric_buffer_size, source.energy = 1e8, 1e9, 1e9
    nauvis.create_entity({name = "substation", position = {38, 10}, force = "player"})
    local roboport = nauvis.create_entity({name = "roboport", position = {40, 16}, force = "player"})
    roboport.insert({name = "construction-robot", count = 10})
    -- West to east: the materials, the filling inserter, the storage chest, the emptying inserter,
    -- and the chest it empties into. An inserter facing west picks up from the west (seen in this test).
    -- The base's supply, endless here: in a real build the emptied chest feeds back into it.
    local stock = nauvis.create_entity({name = "infinity-chest", position = {33.5, 12.5}, force = "player"})
    stock.set_infinity_container_filter(1, {name = "wooden-chest", count = 10, mode = "exactly"})
    local fill = nauvis.create_entity({name = "bulk-inserter", position = {34.5, 12.5}, direction = defines.direction.west, force = "player"})
    -- Filled while the gate stood safe, before this dial.
    local store = nauvis.create_entity({name = "storage-chest", position = {35.5, 12.5}, force = "player"})
    store.insert({name = "wooden-chest", count = 5})
    local empty = nauvis.create_entity({name = "bulk-inserter", position = {36.5, 12.5}, direction = defines.direction.west, force = "player"})
    if not nauvis.create_entity({name = "wooden-chest", position = {37.5, 12.5}, force = "player"}) then
      fail("the chest the storage is emptied into could not be placed")
    end
    local check = decider(a, {-6.5, 9.5}, SAFE, CHECK, fill, RED, RED)
    wire(check, defines.wire_connector_id.combinator_output_red, empty, RED)
    for inserter, comparator in pairs({[fill] = ">", [empty] = "="}) do
      local behavior = inserter.get_or_create_control_behavior()
      behavior.circuit_enable_disable = true
      behavior.circuit_condition = {first_signal = CHECK, comparator = comparator, constant = 0}
    end
    storage.a, storage.roboport, storage.store = a, roboport, store
    test("set_target", a.unit_number, "gleba")
  end},
  {1, function()
    expect("by the fourth chevron its storage chest is empty", storage.store.get_item_count("wooden-chest"), 0)
    game.surfaces.nauvis.create_entity({name = "entity-ghost", inner_name = "wooden-chest", position = IN_ZONE[2], force = "player"})
    storage.robots = storage.roboport.logistic_network.all_construction_robots
    expect("the network has its robots", storage.robots, 10)
  end, ready = function() return out(storage.a, CHEVRONS) >= 4 end},
  {1, function()
    expect("no robot set out for the ghost in the zone while the gate dials", storage.roboport.logistic_network.available_construction_robots, 10)
  end, ready = function() return out(storage.a, KAWOOSH) > 0 end},
  {1, function()
    local nauvis = game.surfaces.nauvis
    expect("the kawoosh destroyed the chest in its zone", count_at(nauvis, "wooden-chest", IN_ZONE[1]), 0)
    expect("and left a ghost of it", count_at(nauvis, "entity-ghost", IN_ZONE[1]), 1)
    -- Switched off, before the 10-second limit would send it critical.
    test("set_enabled", storage.a.unit_number, false)
  end, ready = function() return out(storage.a, KAWOOSH) == 0 and out(storage.a, CONNECTED) == 1 end},
  {1, function()
    expect("no robot was lost", storage.roboport.logistic_network.all_construction_robots, storage.robots)
  end, ready = function()
    local nauvis = game.surfaces.nauvis
    return count_at(nauvis, "wooden-chest", IN_ZONE[1]) == 1 and count_at(nauvis, "wooden-chest", IN_ZONE[2]) == 1
  end},
  {60, function()
    remove_gates()
  end},

  -- 3. With an iris at both ends: each gate's decider closes its iris (the Iris signal on its green
  -- input) while it dials or is dialed and while its kawoosh lasts. Nothing in either zone is
  -- destroyed, the irises open once the kawoosh is over, items flow from Nauvis's sending slot to
  -- Fulgora's receiving one, and they stop when the gate's condition closes it at 400 ticks.
  {1, function()
    storage.phase = "iris"
    local nauvis, fulgora = game.surfaces.nauvis, game.planets.fulgora.surface
    for _, surface in pairs({nauvis, fulgora}) do
      for _, entity in pairs(surface.find_entities_filtered({name = {"wooden-chest", "entity-ghost"}, area = {{-8, 8}, {10, 20}}})) do
        entity.destroy()
      end
    end
    local a = nauvis.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    local b = fulgora.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    power(fulgora)
    for _, gate in pairs({a, b}) do
      test("fit_iris", gate.unit_number)
      gate.surface.create_entity({name = "wooden-chest", position = IN_ZONE[1], force = "player"})
      decider(gate, {-6.5, 9.5}, DANGER, IRIS, gate, GREEN, GREEN)
    end
    local sending = line(nauvis, SLOT_X, defines.direction.north)
    line(fulgora, SLOT_X, defines.direction.south)
    for _, belt in pairs(sending) do
      belt.get_transport_line(1).insert_at_back({name = "iron-plate", count = 1})
      belt.get_transport_line(2).insert_at_back({name = "iron-plate", count = 1})
    end
    local behavior = a.get_or_create_control_behavior()
    behavior.circuit_enable_disable = true
    behavior.circuit_condition = {first_signal = OPEN_TICKS, comparator = "<", constant = 400}
    storage.a, storage.b = a, b
    test("set_target", a.unit_number, "fulgora")
  end},
  {1, function()
    expect("the dialing gate's iris is closed for the lock", test("iris", storage.a.unit_number), 1)
    expect("so is the dialed gate's", test("iris", storage.b.unit_number), 1)
  end, ready = function() return out(storage.a, KAWOOSH) > 0 end},
  {1, function()
    for _, gate in pairs({storage.a, storage.b}) do
      expect("nothing in front of " .. gate.surface.name .. "'s gate was destroyed", count_at(gate.surface, "wooden-chest", IN_ZONE[1]), 1)
      expect("nor its belts", #gate.surface.find_entities_filtered({name = "transport-belt"}), FAR_Y - OUTSIDE_Y + 1)
    end
    storage.connected = game.tick
  end, ready = function()
    return out(storage.a, KAWOOSH) == 0 and test("iris", storage.a.unit_number) == 0 and test("iris", storage.b.unit_number) == 0
  end},
  {1, function()
    storage.arrived = items(game.planets.fulgora.surface, SLOT_X)
  end, ready = function() return items(game.planets.fulgora.surface, SLOT_X) > 0 end},
  -- Closed by its condition, then switched off so it does not dial again. Its sending run under the
  -- floor takes items until it backs up, and items already through roll out on Fulgora's side.
  {1, function()
    test("set_enabled", storage.a.unit_number, false)
  end, ready = function() return test("state", storage.a.unit_number).partner == nil end},
  {240, function()
    storage.left = items(game.surfaces.nauvis, SLOT_X)
    storage.arrived = items(game.planets.fulgora.surface, SLOT_X)
  end},
  {120, function()
    expect("closed, the gate takes nothing more from its sending belt", items(game.surfaces.nauvis, SLOT_X), storage.left)
    expect("and nothing more arrives at the far gate", items(game.planets.fulgora.surface, SLOT_X), storage.arrived)
    expect("and it never went critical", test("state", storage.a.unit_number).critical, nil)
    remove_gates()
  end},

  -- 4. Two gates on each planet. On Vulcanus the rail gate is the older, so without a signal it would
  -- receive; a constant combinator gives the belt gate the Primary signal instead. Nauvis's belt
  -- gate dials with a timeout; once it has closed, the clock (here the test, standing in for a
  -- player's timer) moves the Primary signal to the rail gate and switches Nauvis's rail gate on.
  {1, function()
    storage.phase = "two gates"
    local nauvis, vulcanus = game.surfaces.nauvis, game.planets.vulcanus.surface
    power(nauvis, 32)
    local far_rail = vulcanus.create_entity({name = GATE, position = {32, 0}, force = "player", raise_built = true})
    local far_belt = vulcanus.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    local belt = nauvis.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    local rail = nauvis.create_entity({name = GATE, position = {32, 0}, force = "player", raise_built = true})
    local primary = {}
    for _, gate in pairs({far_belt, far_rail}) do
      local combinator = vulcanus.create_entity({name = "constant-combinator", position = {gate.position.x - 6.5, 9.5}, force = "player"})
      wire(combinator, GREEN, gate, GREEN)
      primary[gate.unit_number] = combinator.get_or_create_control_behavior()
    end
    local function claim(gate, value)
      local behavior = primary[gate.unit_number]
      if behavior.sections_count == 0 then behavior.add_section() end
      behavior.get_section(1).set_slot(1, {value = {type = "virtual", name = "bte-sgn-primary", quality = "normal"}, min = value})
    end
    claim(far_belt, 1)
    claim(far_rail, 0)
    local behavior = belt.get_or_create_control_behavior()
    behavior.circuit_enable_disable = true
    behavior.circuit_condition = {first_signal = OPEN_TICKS, comparator = "<", constant = 300}
    wire(belt, RED, nauvis.create_entity({name = "small-electric-pole", position = {-6.5, 9.5}, force = "player"}), RED)
    test("set_enabled", rail.unit_number, false)
    test("set_target", belt.unit_number, "vulcanus")
    test("set_target", rail.unit_number, "vulcanus")
    storage.gates4 = {belt = belt, rail = rail, far_belt = far_belt, far_rail = far_rail}
    storage.primary4 = {[far_belt.unit_number] = primary[far_belt.unit_number], [far_rail.unit_number] = primary[far_rail.unit_number]}
  end},
  {1, function()
    local g = storage.gates4
    expect("the belt gate reaches the far gate with the Primary signal, not the older one",
      test("state", g.belt.unit_number).partner, g.far_belt.unit_number)
    expect("and the rail gate cannot dial while the belt gate holds the planet's connection",
      test("state", g.rail.unit_number).partner, nil)
  end, ready = function() return test("state", storage.gates4.belt.unit_number).partner ~= nil end},
  {1, function()
    local g = storage.gates4
    test("set_enabled", g.belt.unit_number, false)
    for id, behavior in pairs(storage.primary4) do
      behavior.get_section(1).set_slot(1, {value = {type = "virtual", name = "bte-sgn-primary", quality = "normal"},
        min = id == g.far_rail.unit_number and 1 or 0})
    end
    test("set_enabled", g.rail.unit_number, true)
  end, ready = function() return test("state", storage.gates4.belt.unit_number).partner == nil end},
  {1, function()
    local g = storage.gates4
    expect("then the rail gate reaches the far rail gate", test("state", g.rail.unit_number).partner, g.far_rail.unit_number)
    test("set_enabled", g.rail.unit_number, false)
    log("STARGATE_AUTOMATION_TEST_PASS: a circuit timeout, robots kept out of the kawoosh, an iris that destroys nothing, and the primary gate by circuit")
  end, ready = function() return test("state", storage.gates4.rail.unit_number).partner ~= nil end}
}

script.on_event(defines.events.on_tick, function()
  storage.step = storage.step or 1
  storage.wait = (storage.wait or 0) + 1
  local step = steps[storage.step]
  if not step or storage.wait < step[1] then
    return
  end
  if step.ready and not step.ready() then
    if storage.wait > step[1] + 3600 then
      fail("waiting at step " .. storage.step)
    end
    return
  end
  step[2]()
  storage.step, storage.wait = storage.step + 1, 0
end)
