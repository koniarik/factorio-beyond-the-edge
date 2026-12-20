-- Checks the 38-minute limit with a 10-second one (data-final-fixes.lua): the gate outputs how long its
-- connection has been open, and at the limit the dialing gate explodes, destroying what stands near
-- it, while the receiving gate survives and is freed. Fails loudly on the first deviation.
local GATE = "bte-sgn-gate"
local OPEN_TICKS = {type = "virtual", name = "bte-sgn-open-ticks"}

local function fail(message)
  error("STARGATE_OVERLOAD_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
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

-- What a gate outputs, at its Status post (scripts/radio.lua).
local function status(gate)
  return test("posts", gate.unit_number).status
end

local function floor(surface)
  surface.request_to_generate_chunks({0, 0}, 3)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -40, 40 do
    for y = -40, 40 do
      tiles[#tiles + 1] = {name = "lab-dark-1", position = {x, y}}
    end
  end
  surface.set_tiles(tiles)
  for _, entity in pairs(surface.find_entities_filtered({area = {{-40, -40}, {40, 40}}})) do
    if entity.valid and entity.type ~= "character" then
      entity.destroy()
    end
  end
  return surface
end

local steps = {
  {1, function()
    storage.phase = "setup"
    local nauvis, vulcanus = floor(game.surfaces.nauvis), floor(game.planets.vulcanus.create_surface())
    storage.a = nauvis.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    storage.b = vulcanus.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    nauvis.create_entity({name = "substation", position = {-8, -6}, force = "player"})
    local source = nauvis.create_entity({name = "bte-sgn-test-overload-power", position = {-10, -6}, force = "player"})
    source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
    -- Within the blast, a little way from the gate.
    storage.chest = nauvis.create_entity({name = "wooden-chest", position = {20, 0}, force = "player"})
    test("set_target", storage.a.unit_number, "vulcanus")
    -- Switched off: it still receives, and its output must clear although it is then not polled.
    test("set_enabled", storage.b.unit_number, false)
    expect("an unwired gate does not count as wired, though its output is", test("state", storage.a.unit_number).enabled, true)
  end},
  {1, function()
    storage.phase = "connected"
    storage.connected = game.tick
  end, ready = function()
    return test("state", storage.a.unit_number).partner ~= nil
  end},
  {120, function()
    storage.phase = "output"
    local open = status(storage.a).get_signal(OPEN_TICKS, defines.wire_connector_id.circuit_red)
    if math.abs(open - 120) > 4 then
      fail("the gate outputs how long its connection has been open: expected about 120, got " .. open)
    end
    local far = status(storage.b).get_signal(OPEN_TICKS, defines.wire_connector_id.circuit_red)
    if math.abs(far - 120) > 4 then
      fail("so does the receiving gate: expected about 120, got " .. far)
    end
    expect("the output is on both colours at the Status post", status(storage.a).get_signal(OPEN_TICKS, defines.wire_connector_id.circuit_green), open)
    expect("and not on the gate's own network, its input", storage.a.get_signal(OPEN_TICKS, defines.wire_connector_id.circuit_red), 0)
    expect("the gate is not counted as wired by its own output", test("wired", storage.a.unit_number), false)
  end},
  -- Just before the limit (600 ticks) the gate is not critical; just after, it is, for 180 ticks.
  {465, function()
    expect("the gate is not critical just before the limit", test("state", storage.a.unit_number).critical, nil)
  end},
  {35, function()
    storage.phase = "critical"
    local a = storage.a
    expect("past the limit, the dialing gate goes critical", test("state", a.unit_number).critical ~= nil, true)
    expect("it cannot be destroyed", a.destructible, false)
    expect("or mined", a.minable, false)
    local left = status(a).get_signal({type = "virtual", name = "bte-sgn-critical-ticks"}, defines.wire_connector_id.circuit_red)
    expect("it outputs the ticks left", left > 100 and left <= 180, true)
    expect("and its window says so", test("status_key", a.unit_number), "bte-sgn-gui.status-critical")
    -- Switched off, it stays connected: nothing stops it now.
    test("set_enabled", a.unit_number, false)
    a.damage(1e9, "neutral")
  end},
  {60, function()
    local a = storage.a
    expect("switched off and struck, it still stands", a.valid, true)
    expect("and stays connected", test("state", a.unit_number).partner ~= nil, true)
    local glowing, hot = false, nil
    for _, object in pairs(rendering.get_all_objects("bte-stargate-network")) do
      glowing = glowing or (object.type == "sprite" and object.sprite == "bte-sgn-heat-glow" and object.surface == a.surface)
      if object.type == "sprite" and object.sprite == "bte-sgn-gate-heat" and object.surface == a.surface then
        hot = object.color.a
      end
    end
    expect("its heat shows", glowing, true)
    -- A third of the way through, the script's heat is far past 1,000 degrees (lore only: the store
    -- keeps its cap), so the whole gate glows at full strength, pulsing between 0.7 and 1.
    expect("the whole gate glows with heat, on a planet that needs no heating", hot ~= nil and hot >= 0.69, true)
  end},
  -- Critical from the limit (600 ticks after the lock) for 180 ticks: over by 800.
  {120, function()
    storage.phase = "overload"
    expect("once its critical time is over, the dialing gate explodes", storage.a.valid, false)
    local left = 0
    for _, object in pairs(rendering.get_all_objects("bte-stargate-network")) do
      if object.type == "sprite" and object.sprite == "bte-sgn-gate-heat" then left = left + 1 end
    end
    expect("its heat glow goes with it", left, 0)
    expect("the receiving gate survives", storage.b.valid, true)
    expect("and is freed", test("state", storage.b.unit_number).incoming, nil)
    expect("its output clears", status(storage.b).get_signal(OPEN_TICKS, defines.wire_connector_id.circuit_red), 0)
  end},
  -- The blast waves take a moment to travel out.
  {240, function()
    expect("its blast destroys what stands near it", storage.chest.valid, false)
    log("STARGATE_OVERLOAD_TEST_PASS: time-open output, the limit, the critical phase, and the blast")
  end}
}

script.on_event(defines.events.on_tick, function()
  storage.step = storage.step or 1
  storage.wait = (storage.wait or 0) + 1
  local step = steps[storage.step]
  if not step or storage.wait < step[1] then
    return
  end
  if step.ready and not step.ready() then
    if storage.wait > step[1] + 1800 then
      fail("waiting at step " .. storage.step)
    end
    return
  end
  step[2]()
  storage.step, storage.wait = storage.step + 1, 0
end)
