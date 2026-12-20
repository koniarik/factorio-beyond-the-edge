-- Checks that a gate catches lightning (scripts/gate.lua, Gate.update_lightning): its hidden attractor
-- takes strikes near the gate, the gate and the buildings beside it take no damage, and each strike's
-- 1 GJ goes into the gate's capacitor bank, up to full. Strikes are called with execute_lightning on
-- Fulgora with its storms turned off (data-final-fixes.lua), so no strike comes on its own. Fails loudly
-- on the first deviation.
local GATE = "bte-sgn-gate"
local ATTRACTOR = "bte-sgn-lightning"
local STRIKE = 1e9
local CAPACITY = 10e9

local function fail(message)
  error("STARGATE_LIGHTNING_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
end

local function expect(label, actual, expected)
  local a, e = serpent.line(actual), serpent.line(expected)
  if a ~= e then
    fail(label .. ": expected " .. e .. ", got " .. a)
  end
end

local function near(label, actual, expected, tolerance)
  if math.abs(actual - expected) > tolerance then
    fail(label .. ": expected about " .. expected .. ", got " .. actual)
  end
end

local function test(name, ...)
  return remote.call("bte-sgn-test", name, ...)
end

-- The bank's charge in joules (the interface gives the share of a full bank).
local function charge()
  return test("charge", storage.gate.unit_number) * CAPACITY
end

local function attractors()
  return storage.surface.find_entities_filtered({name = ATTRACTOR})
end

local function strike(x, y)
  storage.surface.execute_lightning({name = "lightning", position = {x, y}})
end

local steps = {
  {1, function()
    storage.phase = "setup"
    local surface = game.planets.fulgora.create_surface()
    surface.request_to_generate_chunks({0, 0}, 3)
    surface.force_generate_chunk_requests()
    local tiles = {}
    for x = -48, 48 do
      for y = -48, 48 do
        tiles[#tiles + 1] = {name = "lab-dark-1", position = {x, y}}
      end
    end
    surface.set_tiles(tiles)
    for _, entity in pairs(surface.find_entities_filtered({area = {{-48, -48}, {48, 48}}})) do
      if entity.valid and entity.type ~= "character" then
        entity.destroy()
      end
    end
    storage.surface = surface
    storage.gate = surface.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    -- Beside the gate's east side: 100 health, so a strike that hit it would destroy it.
    storage.pole = surface.create_entity({name = "small-electric-pole", position = {9.5, 4.5}, force = "player"})
    -- A substation whose supply area covers the attractor (12 tiles behind the centre), with a consumer
    -- that would take any power the attractor gave the network.
    surface.create_entity({name = "substation", position = {3, -13}, force = "player"})
    storage.sink = surface.create_entity({name = "bte-sgn-test-lightning-sink", position = {5, -13}, force = "player"})
    storage.sink.power_usage, storage.sink.power_production, storage.sink.energy = 1e9, 0, 0
  end},
  -- The attractor is placed with the gate's next update (every 30 ticks).
  {1, function()
    storage.phase = "placed"
    local found = attractors()
    expect("one attractor per gate", #found, 1)
    storage.attractor = found[1]
    -- 12 tiles behind the gate's centre (one tile south-east of its position).
    expect("it stands behind the gate", storage.attractor.position, {x = 1, y = -11})
    expect("it cannot be destroyed", storage.attractor.destructible, false)
    test("set_charge", storage.gate.unit_number, 0)
    strike(9.5, 4.5)
  end, ready = function()
    return #attractors() > 0
  end},
  -- Lightning deals its damage 8 ticks after it appears; the next update moves the energy.
  {60, function()
    storage.phase = "caught"
    expect("a strike beside the gate goes to its attractor, sparing the pole", storage.pole.valid and storage.pole.health, 100)
    expect("the gate takes no damage", storage.gate.health, storage.gate.max_health)
    expect("the attractor's buffer is emptied into the bank", storage.attractor.energy, 0)
    -- An idle gate off any network leaks 0.5 % of its charge a second.
    -- Not handed to the network beside it, whose consumer would take it in a tick.
    near("the bank gains the whole strike", charge(), STRIKE, STRIKE * 0.01)
    test("set_charge", storage.gate.unit_number, CAPACITY - STRIKE * 0.4)
    -- The gate's front edge, 18 tiles from the attractor.
    strike(1, 6.5)
  end},
  {60, function()
    storage.phase = "full"
    expect("a strike on the gate's front also goes to the attractor", storage.attractor.energy, 0)
    expect("the gate is still unharmed", storage.gate.health, storage.gate.max_health)
    local joules = charge()
    if joules > CAPACITY then
      fail("a full bank takes no more than its capacity: got " .. joules)
    end
    near("the bank fills to its capacity", joules, CAPACITY, CAPACITY * 0.01)
    storage.gate.destroy({raise_destroy = true})
  end},
  {1, function()
    storage.phase = "removed"
    expect("the attractor goes with its gate", #attractors(), 0)
    log("STARGATE_LIGHTNING_TEST_PASS: strikes caught beside and on the gate, no damage, the bank charged, a full bank, and removal")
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
