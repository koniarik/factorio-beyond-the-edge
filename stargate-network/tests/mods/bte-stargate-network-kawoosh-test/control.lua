-- The kawoosh and trains (stargate-network/README.md, "Signaling and transit rules"): an automatic
-- train waiting at a gate's built-in entry signal stands in the kawoosh's zone and is destroyed at the
-- lock, and so are the rails there, leaving ghosts. One held back by the player's own chain signal
-- beyond the zone survives, and once the rails are rebuilt (the test revives the ghosts, as robots
-- would) it goes through. Then the far gate's iris closes: a train driven by hand is destroyed at it,
-- and an automatic one waits at the entry signal until it opens. Fails loudly on the first deviation.
local GATE = "bte-sgn-gate"

local function fail(message)
  error("STARGATE_KAWOOSH_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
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

local function lab(name)
  local surface = game.create_surface(name)
  surface.generate_with_lab_tiles = true
  surface.request_to_generate_chunks({0, 60}, 4)
  surface.force_generate_chunk_requests()
  return surface
end

-- An automatic northbound train of a locomotive and one wagon at y, for the gate's hidden station.
local function train(surface, y, station)
  local loco = surface.create_entity({name = "locomotive", position = {-1, y}, direction = defines.direction.north, force = "player"})
  local wagon = surface.create_entity({name = "cargo-wagon", position = {-1, y + 7}, direction = defines.direction.north, force = "player"})
  loco.insert({name = "nuclear-fuel", count = 2})
  local schedule = loco.train.get_schedule()
  schedule.add_record({station = station, wait_conditions = {}})
  schedule.add_record({station = "bte-test-kawoosh-far", wait_conditions = {{type = "time", ticks = 6000}}})
  schedule.go_to_station(1)
  loco.train.manual_mode = false
  return loco, wagon
end

local steps = {
  {1, function()
    game.forces.player.technologies["bte-sgn-experimental-gates"].researched = true
    -- Ghosts on death come with Construction Robotics, as a player has it by the time of gates.
    game.forces.player.technologies["construction-robotics"].researched = true
    game.forces.player.technologies["bte-sgn-rail-transit"].researched = true
    local ka, kb = lab("bte-test-kawoosh-a"), lab("bte-test-kawoosh-b")
    local a = ka.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    local b = kb.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    ka.create_entity({name = "substation", position = {-10, -6}, force = "player"})
    local source = ka.create_entity({name = "bte-sgn-test-kawoosh-power", position = {-12, -6}, force = "player"})
    source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
    -- In by A's departure lane at x -1, out by its mirror image, B's arrival lane at x 3.
    test("set_station", a.unit_number, "left")
    test("set_station", b.unit_number, "left")
    for y = 9, 99, 2 do
      ka.create_entity({name = "straight-rail", position = {-1, y}, direction = defines.direction.north, force = "player"})
      kb.create_entity({name = "straight-rail", position = {3, y}, direction = defines.direction.north, force = "player"})
    end
    -- The player's chain signal for northbound trains (east of the rail, facing south), at the README's
    -- minimum: 8.5 tiles past the gate's south edge (y 8), just past the kawoosh's zone (to y 15).
    ka.create_entity({name = "rail-chain-signal", position = {0.5, 16.5}, direction = defines.direction.south, force = "player"})
    -- A stop far down the receiving side, so an arriving train drives on, clear of the zone.
    kb.create_entity({name = "train-stop", position = {1, 61}, direction = defines.direction.south, force = "player"}).backer_name = "bte-test-kawoosh-far"
    local station = test("station", a.unit_number).backer_name
    storage.k = {ka = ka, kb = kb, a = a, b = b}
    -- One train reaches the built-in entry signal; the second waits behind it at the chain signal.
    storage.k.doomed, storage.k.doomed_wagon = train(ka, 11, station)
    storage.k.held = train(ka, 32, station)
  end},
  {240, function()
    storage.phase = "waiting"
    local k = storage.k
    expect("the first train waits at the built-in entry signal, inside the zone",
      k.doomed.valid and k.doomed.position.y < 15 and k.doomed.train.speed == 0, true)
    expect("the second waits at the chain signal, beyond it", k.held.valid and k.held.position.y > 16 and k.held.train.speed == 0, true)
    test("pair", k.a.unit_number, k.b.unit_number)
  end},
  {1, function()
    storage.phase = "kawoosh"
  end, ready = function()
    return test("state", storage.k.a.unit_number).partner ~= nil
  end},
  -- The vortex reaches out over its first 0.6 s, so the checks wait for it to be over (90 ticks).
  {92, function()
    local k = storage.k
    expect("the kawoosh destroyed the train at the entry signal", k.doomed.valid, false)
    expect("and its wagon, the whole train", k.doomed_wagon.valid, false)
    expect("the train held beyond the zone survives", k.held.valid, true)
    expect("the rails in the zone are destroyed", k.ka.count_entities_filtered({name = "straight-rail", area = {{-2, 3}, {4, 15}}}), 0)
    expect("leaving ghosts", k.ka.count_entities_filtered({name = "entity-ghost", area = {{-2, 3}, {4, 15}}}) > 0, true)
  end},
  -- Now robots would rebuild the dialing side's rails: the test revives the ghosts there.
  {5, function()
    local k = storage.k
    for _, ghost in pairs(k.ka.find_entities_filtered({name = "entity-ghost", area = {{-2, 3}, {4, 15}}})) do
      ghost.revive()
    end
    expect("the rails are back", k.ka.count_entities_filtered({name = "straight-rail", area = {{-2, 3}, {4, 15}}}) > 0, true)
    -- The receiving gate's kawoosh destroyed its exit rails too.
    expect("the receiving gate's exit rails are ghosts", k.kb.count_entities_filtered({name = "entity-ghost", area = {{-2, 3}, {4, 15}}}) > 0, true)
  end},
  -- While the exit is still missing, even with only its first piece rebuilt, the dialing gate sends
  -- nothing: its entry signal stays red.
  {60, function()
    storage.phase = "exit"
    local k = storage.k
    local ghosts = k.kb.find_entities_filtered({name = "entity-ghost", area = {{-2, 3}, {4, 15}}})
    table.sort(ghosts, function(a, b) return a.position.y < b.position.y end)
    expect("the exit's first piece is a ghost", ghosts[1] and ghosts[1].position.y, 9)
    ghosts[1].revive()
  end},
  {60, function()
    local k = storage.k
    local entry = k.ka.find_entities_filtered({name = "bte-sgn-entry-signal"})[1]
    expect("with the exit only partly rebuilt, the entry signal stays red", entry.signal_state ~= defines.signal_state.open, true)
    expect("and the gate window says why", test("status_key", k.a.unit_number), "bte-sgn-gui.status-open-no-exit")
    expect("and no train is sent", k.kb.count_entities_filtered({type = "locomotive"}), 0)
    expect("the held train still waits", k.held.valid and k.held.surface == k.ka, true)
    for _, ghost in pairs(k.kb.find_entities_filtered({name = "entity-ghost", area = {{-2, 3}, {4, 15}}})) do
      ghost.revive()
    end
  end},
  {1, function()
    storage.phase = "through"
    expect("once rebuilt, the status line no longer says so", test("status_key", storage.k.a.unit_number) ~= "bte-sgn-gui.status-open-no-exit", true)
    expect("the dialing gate output Train passing while it went through", storage.saw_passing, true)
  end, ready = function()
    -- Through once the exit is rebuilt, and out whole: every carriage past the zone (y 15).
    local k = storage.k
    if remote.call("bte-sgn-test", "posts", k.a.unit_number).status.get_signal({type = "virtual", name = "bte-sgn-train-passing"}, defines.wire_connector_id.circuit_red) == 1 then
      storage.saw_passing = true
    end
    local loco = k.kb.find_entities_filtered({type = "locomotive"})[1]
    if not (loco and #loco.train.carriages == 2) then
      return false
    end
    for _, carriage in pairs(loco.train.carriages) do
      if carriage.position.y < 16 then
        return false
      end
    end
    return true
  end},
  {30, function()
    expect("and stopped once it was through", remote.call("bte-sgn-test", "posts", storage.k.a.unit_number).status.get_signal({type = "virtual", name = "bte-sgn-train-passing"},
      defines.wire_connector_id.circuit_red), 0)
    -- The far gate's iris closes.
    storage.phase = "far iris"
    local k = storage.k
    game.forces.player.technologies["bte-sgn-iris"].researched = true
    -- The arrived train leaves the far side's one rail block, so only the iris can hold the next.
    for _, carriage in pairs(k.kb.find_entities_filtered({type = {"locomotive", "cargo-wagon"}})) do
      carriage.destroy()
    end
    test("fit_iris", k.b.unit_number)
    test("set_iris", k.b.unit_number, true)
  end},
  {100, function()
    local k = storage.k
    expect("the far iris is closed", test("iris", k.b.unit_number), 1)
    -- A train driven by hand ignores the red entry signal and goes, and is destroyed at the iris.
    k.manual, k.manual_wagon = train(k.ka, 30, test("station", k.a.unit_number).backer_name)
    k.manual.train.manual_mode = true
    k.manual.train.speed = 0.4
  end},
  {1, function()
    local k = storage.k
    expect("the far side gained no train", k.kb.count_entities_filtered({type = "locomotive"}), 0)
    -- An automatic one waits at the entry signal.
    k.waiting = train(k.ka, 30, test("station", k.a.unit_number).backer_name)
  end, ready = function()
    return not (storage.k.manual.valid or storage.k.manual_wagon.valid)
  end},
  {400, function()
    local k = storage.k
    local entry = k.ka.find_entities_filtered({name = "bte-sgn-entry-signal"})[1]
    expect("the entry signal is red for a closed far iris", entry.signal_state ~= defines.signal_state.open, true)
    expect("an automatic train waits", k.waiting.valid and k.waiting.surface == k.ka and k.waiting.train.speed == 0, true)
    expect("and the window says why", test("status_key", k.a.unit_number), "bte-sgn-gui.status-open-far-iris-trains")
    test("set_iris", k.b.unit_number, false)
  end},
  {1, function()
    log("STARGATE_KAWOOSH_TEST_PASS: the kawoosh destroys a train at the entry signal and spares one held beyond it; a closed far iris holds automatic trains and destroys one driven by hand")
  end, ready = function()
    -- Once the iris opens, it goes through.
    return storage.k.kb.count_entities_filtered({type = "locomotive"}) == 1
  end},
}

-- Runs the steps in order: each waits its ticks, then for its `ready` check if it has one (up to
-- 1800 ticks more), then runs.
script.on_event(defines.events.on_tick, function()
  storage.step = storage.step or 1
  local step = steps[storage.step]
  if not step then
    return
  end
  storage.due = storage.due or game.tick + step[1]
  if game.tick < storage.due then
    return
  end
  if step.ready and not step.ready() then
    if game.tick > storage.due + 1800 then
      fail("step " .. storage.step .. " was never ready")
    end
    return
  end
  step[2]()
  storage.step, storage.due = storage.step + 1, nil
end)
