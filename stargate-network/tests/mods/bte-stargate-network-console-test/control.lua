-- The dialing console (prototype bte-sgn-dhd; scripts/dhd.lua and scripts/console_lights.lua), on
-- Aquilo, where it freezes unless its own heat store (bte-sgn-dhd-heat-store) is warm:
--   1. A heated gate with a frozen console (4 tiles off, out of the gate store's heating radius) gets
--      none of its benefits: its keypad refuses to dial, an older gate stays the planet's
--      primary one, a dial to a planet with no gate is not refused at once but fails at
--      chevron seven, the dial runs at the dialing computer's speed, and the console stays dark.
--   2. Thawed while the connection is open, the console lights its seven lenses, the centre lens,
--      and its lamps; frozen again mid-connection, it goes dark.
--   3. Its heat store: placed with it, glowing from 350 °C, removed with it.
--   4. A gate removed while its console is lit leaves no light on the console.
--   5. A cloned console has one heat store, which goes with it.
--   6. A console touching a warm gate stays warm with its own store cold.
-- Fails loudly on the first deviation.
local GATE, CONSOLE, STORE = "bte-sgn-gate", "bte-sgn-dhd", "bte-sgn-dhd-heat-store"
local COMPUTER_TICKS, CONSOLE_TICKS, CHEVRONS = 150, 45, 7
local GRACE_TICKS = 3600

local function fail(message)
  error("STARGATE_CONSOLE_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
end
local function expect(label, actual, expected)
  local a, e = serpent.line(actual), serpent.line(expected)
  if a ~= e then fail(label .. ": expected " .. e .. ", got " .. a) end
end
local function near(label, actual, expected, tolerance)
  if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
    fail(label .. ": expected " .. expected .. " +- " .. tolerance .. ", got " .. tostring(actual))
  end
end
local function test(name, ...) return remote.call("bte-sgn-test", name, ...) end
local function state(gate) return test("state", gate.unit_number) end
local function console() return test("dhd", storage.console.unit_number) end
local function c() return storage.c end

local function planet_surface(name)
  local surface = game.planets[name].create_surface()
  surface.request_to_generate_chunks({20, 0}, 3)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -30, 64 do for y = -24, 24 do tiles[#tiles + 1] = {name = "lab-dark-1", position = {x, y}} end end
  surface.set_tiles(tiles)
  for _, entity in pairs(surface.find_entities_filtered({area = {{-30, -24}, {64, 24}}})) do
    if entity.valid and entity.type ~= "character" then entity.destroy() end
  end
  return surface
end

local function gate(surface, x, powered)
  local entity = surface.create_entity({name = GATE, position = {x, 0}, force = "player", raise_built = true})
  if not entity then fail("could not build a gate on " .. surface.name .. " at " .. x) end
  if powered then
    surface.create_entity({name = "substation", position = {x - 8, -6}, force = "player"})
    local source = surface.create_entity({name = "bte-sgn-test-console-power", position = {x - 10, -6}, force = "player"})
    source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
  end
  return entity
end

-- Holds a gate's heat store at `temperature`, so the gate stays warm on Aquilo.
local function heat_gate(entity, temperature)
  for _, store in pairs(entity.surface.find_entities_filtered({name = "bte-sgn-heat-store", position = entity.position, radius = 1})) do
    store.temperature = temperature
  end
end
local function console_store()
  return storage.console.surface.find_entities_filtered({name = STORE, position = storage.console.position, radius = 0.5})[1]
end
-- The console's lights the mod has drawn on it: chevron lenses, keys, centre lens, and lamps.
local function lights_on_console()
  local count = 0
  for _, object in pairs(rendering.get_all_objects("bte-stargate-network")) do
    local target = object.valid and object.target
    local sprite = object.valid and object.type == "sprite" and object.sprite or ""
    if target and target.entity == storage.console and sprite:find("bte-sgn-dhd-", 1, true)
      and not sprite:find("heat", 1, true) then
      count = count + 1
    end
  end
  return count
end
local function full(entity) return test("charge", entity.unit_number) >= 0.999 end

local steps = {
  {1, function()
    storage.phase = "setup"
    game.forces.player.technologies["bte-sgn-experimental-gates"].researched = true
    local aquilo, gleba = planet_surface("aquilo"), planet_surface("gleba")
    planet_surface("vulcanus")
    -- A0 first, so it is the older gate; A1 has the console.
    storage.c = {a0 = gate(aquilo, 40, false), a1 = gate(aquilo, 0, true), g1 = gate(gleba, 0, false)}
    heat_gate(c().a0, 500)
    heat_gate(c().a1, 500)
    -- Four tiles west of A1's footprint (x -6 to 8): out of reach of the gate store's heating
    -- radius, within the 6 tiles a console links in.
    storage.console = aquilo.create_entity({name = CONSOLE, position = {-11, 5}, force = "player", raise_built = true})
    expect("the console links to A1", console().gate, c().a1.unit_number)
    local store = console_store()
    expect("the console has its heat store", store ~= nil, true)
    store.temperature = 15
  end},

  -- 1. A frozen console gives its gate nothing, and its keypad refuses to dial.
  {1, function()
    storage.phase = "frozen keypad"
    local gleba = test("address", "gleba").coordinates
    expect("a frozen console's dome refuses a real address", test("press_dome", storage.console.unit_number, gleba), false)
    expect("and says it is frozen", test("press_dome_reason", storage.console.unit_number, gleba), {"bte-sgn-dhd.keypad-frozen"})
    expect("its gate gets no destination", state(c().a1).target, nil)
  end, ready = function()
    heat_gate(c().a0, 500)
    heat_gate(c().a1, 500)
    return console().frozen
  end},
  {1, function()
    storage.phase = "frozen console"
    heat_gate(c().a1, 500)
    expect("the gate is warm", state(c().a1).frozen, false)
    expect("a gate with a frozen console is not made primary: the older gate is", test("primary", "aquilo"), c().a0.unit_number)
    test("set_target", c().a1.unit_number, "vulcanus")
    storage.dial_start = game.tick
  end, ready = function()
    heat_gate(c().a0, 500)
    heat_gate(c().a1, 500)
    return console().frozen and full(c().a1)
  end},
  {10, function()
    expect("a dial to a planet with no gate is not refused at once", state(c().a1).failure, nil)
    expect("it is dialing", state(c().a1).dial_planet, "vulcanus")
    expect("with its dialing computer, not the console", state(c().a1).dial_dhd, nil)
    expect("the frozen console stays dark", lights_on_console(), 0)
  end},
  {1, function()
    near("it fails at chevron seven, at the dialing computer's speed", game.tick - storage.dial_start, COMPUTER_TICKS * CHEVRONS, 12)
    test("set_target", c().a1.unit_number, nil)
  end, ready = function()
    heat_gate(c().a1, 500)
    return state(c().a1).failure ~= nil
  end},
  {1, function()
    test("set_target", c().a1.unit_number, "gleba")
    storage.dial_start = game.tick
  end, ready = function()
    heat_gate(c().a1, 500)
    return full(c().a1)
  end},
  {1, function()
    near("a dial to Gleba locks at the dialing computer's speed", game.tick - storage.dial_start, COMPUTER_TICKS * CHEVRONS, 12)
    expect("and the frozen console stays dark", lights_on_console(), 0)
  end, ready = function()
    heat_gate(c().a1, 500)
    return state(c().a1).partner ~= nil
  end},

  -- 2. Thawed mid-connection it lights up; frozen again, it goes dark.
  {1, function()
    storage.phase = "thawed"
    console_store().temperature = 500
  end},
  {1, function()
    expect("thawed while connected, the console lights its lamps, seven lenses, six keys, and centre lens", lights_on_console(), 15)
  end, ready = function()
    heat_gate(c().a1, 500)
    console_store().temperature = 500
    return not console().frozen and lights_on_console() > 0
  end},
  {1, function()
    storage.phase = "glow"
    expect("a console at 500 °C glows", (console().glow or 0) > 0, true)
    expect("and, thawed, it makes its gate the planet's primary gate", test("primary", "aquilo"), c().a1.unit_number)
    console_store().temperature = 15
  end, ready = function()
    return console().glow ~= nil
  end},
  {1, function()
    storage.phase = "frozen again"
  end, ready = function()
    heat_gate(c().a1, 500)
    console_store().temperature = 15
    return console().frozen
  end},
  -- A second for the updates that notice it: the gate's chevrons and the console's glow.
  {60, function()
    heat_gate(c().a1, 500)
    expect("frozen again mid-connection, it goes dark", lights_on_console(), 0)
    expect("and its glow is gone", console().glow, nil)
  end},

  -- 4. A gate removed while its console is lit leaves no light behind.
  {1, function()
    storage.phase = "gate removed"
    console_store().temperature = 500
  end},
  {1, function()
    c().a1.destroy({raise_destroy = true})
  end, ready = function()
    heat_gate(c().a1, 500)
    console_store().temperature = 500
    return not console().frozen and lights_on_console() > 0
  end},
  {5, function()
    expect("the removed gate's lights are gone from its console", lights_on_console(), 0)
  end},

  -- 5. A cloned console gets one heat store, which goes with it.
  {1, function()
    storage.phase = "cloned"
    local aquilo = game.surfaces.aquilo
    aquilo.clone_area({source_area = {{-12.5, 3.5}, {-9.5, 6.5}}, destination_area = {{-12.5, 13.5}, {-9.5, 16.5}}})
    storage.clone = aquilo.find_entities_filtered({name = CONSOLE, position = {-11, 15}, radius = 0.5})[1]
    expect("the console is cloned", storage.clone ~= nil, true)
  end},
  {5, function()
    local aquilo = game.surfaces.aquilo
    expect("the cloned console has one heat store", #aquilo.find_entities_filtered({name = STORE, position = {-11, 15}, radius = 1}), 1)
    storage.clone.destroy({raise_destroy = true})
    expect("and it goes with the cloned console", #aquilo.find_entities_filtered({name = STORE, position = {-11, 15}, radius = 1}), 0)
  end},

  -- 6. A console touching a warm gate stays warm with its own store cold: the gate's store heats it,
  -- as any heat source beside a building does (accepted on 2026-12-21). It touches A0's footprint (x 34
  -- to 48), inside the store's heating radius of 1 tile, off its ports: at y 5 the console's east port met
  -- the gate's west port at (34.5, 4.5), and the gate filled the console's store through it.
  {1, function()
    storage.phase = "beside a warm gate"
    storage.beside = game.surfaces.aquilo.create_entity({name = CONSOLE, position = {33, 7}, force = "player", raise_built = true})
  end},
  {600, function()
    heat_gate(c().a0, 500)
    expect("a console beside a warm gate is warm", test("dhd", storage.beside.unit_number).frozen, false)
    expect("with its own store cold", (test("dhd", storage.beside.unit_number).heat or 0) < 30, true)
  end},

  -- 3. Removed with the console.
  {1, function()
    storage.phase = "removed"
    local position = storage.console.position
    storage.console.destroy({raise_destroy = true})
    expect("the console's heat store goes with it", #game.surfaces.aquilo.find_entities_filtered({name = STORE, position = position, radius = 1}), 0)
    log("STARGATE_CONSOLE_TEST_PASS: a frozen console gives its gate nothing, lights on thawing and goes dark on freezing, its heat store and glow, and no lights left by a removed gate")
  end}
}

script.on_event(defines.events.on_tick, function()
  storage.step = storage.step or 1
  storage.wait = (storage.wait or 0) + 1
  local step = steps[storage.step]
  if not step or storage.wait < step[1] then return end
  if step.ready and not step.ready() then
    if storage.wait > step[1] + GRACE_TICKS then
      storage.phase = (storage.phase or "") .. ", waiting at step " .. storage.step .. ", console "
        .. serpent.line(storage.console and storage.console.valid and test("dhd", storage.console.unit_number))
      fail("its ready check never held")
    end
    return
  end
  step[2]()
  storage.step, storage.wait = storage.step + 1, 0
end)
