-- The iris (stargate-network/README.md, "Iris"): built from materials delivered to its fitting site,
-- then fitted; closed fully at the lock, it blocks its gate's kawoosh; a gate behind its own closed iris
-- sends nothing but stays connected and pays its upkeep; the Iris signal on a gate's circuit input closes it; a traveller arriving through a
-- closed iris dies; and a site holding materials outlasts its gate and is taken over
-- by the next gate built there.
-- Fails loudly on the first deviation.
local GATE = "bte-sgn-gate"
local RED = defines.wire_connector_id.circuit_red

local function fail(message)
  error("STARGATE_IRIS_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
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
  surface.request_to_generate_chunks({0, 0}, 3)
  surface.force_generate_chunk_requests()
  return surface
end

local function signal(gate, name)
  return remote.call("bte-sgn-test", "posts", gate.unit_number).status.get_signal({type = "virtual", name = "bte-sgn-" .. name}, RED)
end

-- A constant combinator beside `gate`, wired red to it, sending `name` = value.
local function send(gate, name, value)
  local combinator = gate.surface.create_entity({name = "constant-combinator", position = {-6, 6}, force = "player"})
  combinator.get_or_create_control_behavior().get_section(1).set_slot(1,
    {value = {type = "virtual", name = "bte-sgn-" .. name, quality = "normal"}, min = value})
  combinator.get_wire_connector(RED, true).connect_to(remote.call("bte-sgn-test", "posts", gate.unit_number).control.get_wire_connector(RED, true))
  return combinator
end

local function fill(site)
  for _, item in pairs({{"tungsten-plate", 200}, {"holmium-plate", 100}, {"superconductor", 50}, {"quantum-processor", 10}}) do
    site.insert({name = item[1], count = item[2]})
  end
end

local steps = {
  {1, function()
    game.forces.player.technologies["bte-sgn-experimental-gates"].researched = true
    game.forces.player.technologies["bte-sgn-iris"].researched = true
    local ia, ib = lab("bte-test-iris-a"), lab("bte-test-iris-b")
    local a = ia.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    local b = ib.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    ia.create_entity({name = "substation", position = {-10, -6}, force = "player"})
    local source = ia.create_entity({name = "bte-sgn-test-iris-power", position = {-12, -6}, force = "player"})
    source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
    storage.i = {ia = ia, ib = ib, a = a, b = b}
    -- The fitting sites, behind each gate; one is filled at once.
    storage.i.site_a = test("start_iris_site", a.unit_number)
    storage.i.site_b = test("start_iris_site", b.unit_number)
    expect("a fitting site stands behind each gate", storage.i.site_a ~= nil and storage.i.site_b ~= nil, true)
    expect("only one site at a time", test("start_iris_site", a.unit_number), nil)
    storage.i.site_a.insert({name = "tungsten-plate", count = 200})
  end},
  {30, function()
    storage.phase = "build"
    local i = storage.i
    expect("a part delivered does not start the build", test("iris_build", i.a.unit_number), nil)
    fill(i.site_a)
    -- Overfilled: what is beyond the bill comes back beside the site when the build starts.
    i.site_b.insert({name = "quantum-processor", count = 90})
    fill(i.site_b)
    i.site_b_position = i.site_b.position
  end},
  {1800, function()
    local i = storage.i
    expect("the full sites are used up", i.site_a.valid or i.site_b.valid, false)
    local returned = 0
    for _, item in pairs(i.ib.find_entities_filtered({name = "item-on-ground", position = i.site_b_position, radius = 4})) do
      returned = returned + (item.stack.name == "quantum-processor" and item.stack.count or 0)
    end
    expect("the surplus is returned beside the site", returned, 90)
    local share = test("iris_build", i.a.unit_number)
    expect("the iris builds over 60 s: halfway now", share ~= nil and share > 0.4 and share < 0.6, true)
    expect("not fitted yet", test("iris", i.a.unit_number), nil)
  end},
  {1900, function()
    local i = storage.i
    expect("built, the iris is fitted, open", test("iris", i.a.unit_number), 0)
    expect("at both gates", test("iris", i.b.unit_number), 0)
    -- Closed from the window: fully closed 90 ticks later.
    storage.phase = "closing"
    test("set_iris", i.a.unit_number, true)
  end},
  {100, function()
    local i = storage.i
    expect("the iris is fully closed after 1.5 s", test("iris", i.a.unit_number), 1)
    expect("and says so on the output", signal(i.a, "iris-closed"), 1)
    -- In front of both gates; A's iris is closed, B's is open.
    storage.phase = "kawoosh"
    i.spared = {i.ia.create_entity({name = "character", position = {1, 8}, force = "player"}),
      i.ia.create_entity({name = "stone-wall", position = {1.5, 11.5}, force = "player"})}
    i.doomed = i.ib.create_entity({name = "character", position = {1, 8}, force = "player"})
    remote.call("bte-sgn-test", "record_sounds")
    test("pair", i.a.unit_number, i.b.unit_number)
  end},
  -- Switched open right at the lock, the iris stays shut while the kawoosh lasts behind it, and the
  -- gate counts the kawoosh down on its output as usual.
  {1, function()
    test("set_iris", storage.i.a.unit_number, false)
  end, ready = function()
    return test("state", storage.i.a.unit_number).partner ~= nil
  end},
  {30, function()
    local i = storage.i
    expect("the iris cannot open while the kawoosh lasts behind it", test("iris", i.a.unit_number), 1)
    local left = signal(i.a, "kawoosh-ticks")
    expect("the kawoosh still counts down behind it, 60 ticks left of 90", left >= 54 and left <= 63, true)
    local heard = false
    for _, entry in pairs(test("sounds")) do
      heard = heard or (entry.gate == i.a.unit_number and entry.sound == "open")
    end
    expect("and is heard behind it", heard, true)
    test("set_iris", i.a.unit_number, true)
  end},
  -- After the kawoosh (90 ticks).
  {65, function()
    local i = storage.i
    expect("a closed iris blocks its gate's kawoosh", i.spared[1].valid and i.spared[2].valid, true)
    expect("the open gate's kawoosh still kills", i.doomed.valid, false)
    for _, entity in pairs(i.spared) do
      entity.destroy()
    end
  end},
  -- Once the veils have formed (120 ticks).
  {40, function()
    local i = storage.i
    expect("behind its closed iris, the gate does not send", test("is_open", i.a.unit_number), false)
    -- But its wormhole stays formed: the veil shows, and it keeps paying its upkeep.
    expect("the wormhole stays formed behind the iris", test("state", i.a.unit_number).open, true)
    expect("and says why", test("status_key", i.a.unit_number), "bte-sgn-gui.status-open-iris")
    expect("it still draws its upkeep", test("power_flow", i.a.unit_number).upkeep > 0, true)
    -- Standing in its portal, a traveller is not sent.
    i.waiter = i.ia.create_entity({name = "character", position = {1, 3}, force = "player"})
  end},
  {120, function()
    local i = storage.i
    expect("a traveller in the portal behind the closed iris stays", i.waiter.valid and i.waiter.surface == i.ia, true)
    i.waiter.destroy()
    test("set_iris", i.a.unit_number, false)
  end},
  {100, function()
    local i = storage.i
    storage.phase = "circuit"
    expect("with its iris open, the gate sends", test("is_open", i.a.unit_number), true)
    -- The receiving gate's circuit closes its iris.
    i.iris_switch = send(i.b, "iris", 1)
  end},
  {100, function()
    local i = storage.i
    expect("the Iris signal closes the iris", test("iris", i.b.unit_number), 1)
    expect("the dialing gate's window says the far iris is closed", test("status_key", i.a.unit_number),
      "bte-sgn-gui.status-open-far-iris")
    storage.phase = "arrival"
    i.traveller = i.ia.create_entity({name = "character", position = {1, 3}, force = "player"})
  end},
  {300, function()
    local i = storage.i
    expect("a traveller arriving through a closed iris dies", i.traveller.valid, false)
    i.iris_switch.destroy()
  end},
  {100, function()
    local i = storage.i
    expect("without the signal, the iris opens", test("iris", i.b.unit_number), 0)
    i.traveller = i.ia.create_entity({name = "character", position = {1, 3}, force = "player"})
  end},
  {300, function()
    local i = storage.i
    expect("through an open iris, a traveller arrives", i.traveller.valid and i.traveller.surface == i.ib, true)
    -- A site holding materials outlasts its gate, and a gate built there again takes it over.
    storage.phase = "orphan"
    local ic = lab("bte-test-iris-c")
    i.ic = ic
    i.c = ic.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    i.site_c = test("start_iris_site", i.c.unit_number)
    i.site_c.insert({name = "tungsten-plate", count = 10})
    i.c.destroy({raise_destroy = true})
  end},
  {5, function()
    local i = storage.i
    expect("the filled site outlasts its gate", i.site_c.valid, true)
    expect("and cannot be destroyed", i.site_c.destructible, false)
    i.c = i.ic.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    local site = test("start_iris_site", i.c.unit_number)
    expect("a gate built there again takes the site over", site and site.unit_number, i.site_c.unit_number)
    expect("with what it held", site.get_item_count("tungsten-plate"), 10)
    -- A gate from a save before IDC's removal: its critical countdown in slot 10, and nothing recorded.
    storage.phase = "old outputs"
    expect("an old gate's outputs are set up", test("legacy_outputs", i.a.unit_number), true)
  end},
  {30, function()
    local i = storage.i
    expect("the old slot 10 is cleared", test("output_slot", i.a.unit_number, 10), nil)
    log("STARGATE_IRIS_TEST_PASS: building, closing, the kawoosh blocked, sending held, the circuit, arrivals, and kept sites")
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
