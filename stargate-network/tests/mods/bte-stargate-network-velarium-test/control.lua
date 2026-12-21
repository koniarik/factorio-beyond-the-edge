-- The velarium chain (prototypes/velarium.lua; README.md, "Velarium"):
--   1. Velarium Processing unlocks the seven recipes.
--   2. Unstable velarium spoils into stable velarium: a fresh stack spoils in 30 minutes, a legendary
--      one as much longer as the legendary spoil multiplier, and a spoiled stack is stable velarium.
--   3. Every recipe runs in its machine: crushing in a crusher on a space platform, both
--      smelting steps in electric furnaces, resonance separation in centrifuges (8 stable velarium a
--      craft, and unstable velarium in some of them), quenching and crystallizing in chemical plants,
--      and encapsulating in an assembling machine.
-- Fails loudly on the first deviation.
local SPOIL_TICKS = 30 * 60 * 60
local CENTRIFUGES = 20
local CHECK_TICK = 1500

local function fail(message)
  error("STARGATE_VELARIUM_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
end
local function expect(label, actual, expected)
  local a, e = serpent.line(actual), serpent.line(expected)
  if a ~= e then fail(label .. ": expected " .. e .. ", got " .. a) end
end

local RECIPES = {"bte-sgn-velarium-crushing", "bte-sgn-crude-velarium", "bte-sgn-velarium-separation", "bte-sgn-velarium-plate",
  "bte-sgn-velarium-quenching", "bte-sgn-velarium-crystallization", "bte-sgn-velarium-pellet"}

local function power(surface, x, y)
  surface.create_entity({name = "substation", position = {x, y}, force = "player"})
  local source = surface.create_entity({name = "bte-sgn-test-velarium-power", position = {x - 2, y}, force = "player"})
  source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
end

local function machine(surface, name, position, recipe)
  local entity = surface.create_entity({name = name, position = position, force = "player"})
  if not entity then fail("could not build " .. name .. " at " .. serpent.line(position)) end
  if recipe then entity.set_recipe(recipe) end
  return entity
end

local function output(entity, name)
  return entity.get_output_inventory().get_item_count(name)
end

local function setup()
  storage.back = 0
  storage.phase = "unlocks"
  local force = game.forces.player
  for _, name in ipairs(RECIPES) do expect(name .. " locked before research", force.recipes[name].enabled, false) end
  force.technologies["bte-sgn-velarium-processing"].researched = true
  for _, name in ipairs(RECIPES) do expect(name .. " unlocked by Velarium Processing", force.recipes[name].enabled, true) end

  storage.phase = "spoiling"
  local item = prototypes.item["bte-sgn-unstable-velarium"]
  expect("unstable velarium spoils in 30 minutes", item.get_spoil_ticks(), SPOIL_TICKS)
  expect("unstable velarium spoils into stable velarium", item.spoil_result and item.spoil_result.name, "bte-sgn-stable-velarium")
  local surface = game.surfaces.nauvis
  surface.request_to_generate_chunks({0, 0}, 3)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -30, 30 do for y = -20, 20 do tiles[#tiles + 1] = {name = "lab-dark-1", position = {x, y}} end end
  surface.set_tiles(tiles)
  for _, entity in pairs(surface.find_entities_filtered({area = {{-30, -20}, {30, 20}}})) do
    if entity.valid and entity.type ~= "character" then entity.destroy() end
  end
  local chest = surface.create_entity({name = "steel-chest", position = {-25, -15}, force = "player"})
  local inventory = chest.get_inventory(defines.inventory.chest)
  inventory.insert({name = "bte-sgn-unstable-velarium", count = 1})
  local fresh = inventory.find_item_stack("bte-sgn-unstable-velarium")
  expect("a fresh stack spoils 30 minutes from now", fresh.spoil_tick - game.tick, SPOIL_TICKS)
  -- The legendary checks need Quality; the pass marker says whether they ran.
  storage.quality = prototypes.quality.legendary ~= nil
  if storage.quality then
    local multiplier = prototypes.quality.legendary.spoil_ticks_multiplier
    -- Space Age's default multiplier, 1 + 0.3 a level: 2.5 for legendary (level 5).
    expect("the legendary spoil multiplier", multiplier, 2.5)
    expect("legendary unstable velarium lasts longer", item.get_spoil_ticks("legendary"), math.floor(SPOIL_TICKS * multiplier + 0.5))
    local legendary = surface.create_entity({name = "steel-chest", position = {-23, -15}, force = "player"})
    legendary.insert({name = "bte-sgn-unstable-velarium", count = 1, quality = "legendary"})
    local stack = legendary.get_inventory(defines.inventory.chest)[1]
    expect("a fresh legendary stack spoils later", stack.spoil_tick - game.tick, math.floor(SPOIL_TICKS * multiplier + 0.5))
  end
  -- Bring the fresh stack to the end of its time.
  fresh.spoil_tick = game.tick + 5
  storage.spoil_chest = chest

  storage.phase = "machines"
  power(surface, 0, 0)
  power(surface, -18, 0)
  power(surface, 18, 0)
  for x = -18, 18, 18 do power(surface, x, 16) end
  local m = {}
  m.crude = machine(surface, "electric-furnace", {-10, -8})
  m.crude.insert({name = "bte-sgn-velarium-ore", count = 8})
  m.plate = machine(surface, "electric-furnace", {-6, -8})
  m.plate.insert({name = "bte-sgn-stable-velarium", count = 5})
  m.centrifuges = {}
  for i = 1, CENTRIFUGES do
    local x, y = -24 + ((i - 1) % 10) * 4, 6 + math.floor((i - 1) / 10) * 4
    local centrifuge = machine(surface, "centrifuge", {x, y}, "bte-sgn-velarium-separation")
    centrifuge.insert({name = "bte-sgn-crude-velarium", count = 10})
    m.centrifuges[i] = centrifuge
  end
  m.quench = machine(surface, "chemical-plant", {2, -8}, "bte-sgn-velarium-quenching")
  m.quench.insert({name = "bte-sgn-unstable-velarium", count = 2})
  m.quench.insert_fluid({name = "light-oil", amount = 40})
  m.crystal = machine(surface, "chemical-plant", {7, -8}, "bte-sgn-velarium-crystallization")
  m.crystal.insert_fluid({name = "bte-sgn-liquid-velarium", amount = 20})
  m.crystal.insert({name = "sulfur", count = 2})
  m.pellet = machine(surface, "assembling-machine-2", {12, -8}, "bte-sgn-velarium-pellet")
  m.pellet.insert({name = "bte-sgn-velarium-crystal", count = 1})
  m.pellet.insert({name = "plastic-bar", count = 2})
  m.pellet.insert({name = "steel-plate", count = 1})

  -- The crusher works only in space (its surface conditions), so it stands on a platform.
  local platform = game.forces.player.create_space_platform({name = "velarium-test", planet = "nauvis", starter_pack = "space-platform-starter-pack"})
  platform.apply_starter_pack()
  local deck = platform.surface
  local floor = {}
  for x = -6, 14 do for y = 4, 12 do floor[#floor + 1] = {name = "space-platform-foundation", position = {x, y}} end end
  deck.set_tiles(floor)
  power(deck, 4, 8)
  m.crusher = machine(deck, "crusher", {8, 8}, "bte-sgn-velarium-crushing")
  m.crusher.insert({name = "bte-sgn-velarium-chunk", count = 5})
  storage.m = m
end

local function check_spoiled()
  storage.phase = "spoiling"
  local inventory = storage.spoil_chest.get_inventory(defines.inventory.chest)
  expect("the spoiled stack left no unstable velarium", inventory.get_item_count("bte-sgn-unstable-velarium"), 0)
  expect("the spoiled stack is stable velarium", inventory.get_item_count("bte-sgn-stable-velarium"), 1)
end

local function check_machines()
  storage.phase = "machines"
  local m = storage.m
  expect("8 velarium ore smelt into 2 crude velarium", output(m.crude, "bte-sgn-crude-velarium"), 2)
  expect("5 stable velarium smelt into 5 plates", output(m.plate, "bte-sgn-velarium-plate"), 5)
  local stable, unstable = 0, 0
  for _, centrifuge in ipairs(m.centrifuges) do
    stable = stable + output(centrifuge, "bte-sgn-stable-velarium")
    unstable = unstable + output(centrifuge, "bte-sgn-unstable-velarium")
  end
  expect("every separation gives 8 stable velarium", stable, 8 * CENTRIFUGES)
  -- 20% a craft: 4 expected of 20. The test save always rolls the same, so the bounds are generous.
  if unstable < 1 or unstable > 10 then fail("20 separations gave " .. unstable .. " unstable velarium") end
  expect("quenching 2 unstable velarium in light oil gives 20 liquid velarium", m.quench.get_fluid_count("bte-sgn-liquid-velarium"), 20)
  expect("the quenching used its light oil", m.quench.get_fluid_count("light-oil"), 0)
  expect("20 liquid velarium crystallize into 2 crystals", output(m.crystal, "bte-sgn-velarium-crystal"), 2)
  expect("one crystal makes 100 pellets", output(m.pellet, "bte-sgn-velarium-pellet"), 100)
  local ore, back = output(m.crusher, "bte-sgn-velarium-ore"), storage.back
  expect("5 chunks crush into 45 velarium ore", ore, 45)
  -- Each crushing gives the chunk back 30% of the time. The test save always rolls the same, so this
  -- checks only that the returned-chunk product is there: some chunks come back.
  if back < 1 then fail("crushing 5 chunks gave back no chunk") end
  return unstable, ore, back
end

script.on_event(defines.events.on_tick, function(event)
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then setup() end
  if t == 20 then check_spoiled() end
  -- A chunk stacks to one, so a returned chunk blocks the crusher's output until taken, as an
  -- inserter would take it.
  if storage.m then
    local out = storage.m.crusher.get_output_inventory()
    local n = out.get_item_count("bte-sgn-velarium-chunk")
    if n > 0 then
      storage.back = (storage.back or 0) + out.remove({name = "bte-sgn-velarium-chunk", count = n})
    end
  end
  if t == CHECK_TICK then
    local unstable, ore, back = check_machines()
    local quality = storage.quality and "legendary spoiling checked" or "legendary spoiling skipped, no Quality"
    log("STARGATE_VELARIUM_TEST_PASS: unlocks, spoiling (" .. quality .. "), and every recipe in its machine ("
      .. unstable .. " unstable of 20 separations, " .. ore .. " ore and " .. back .. " chunks back from crushing)")
  end
end)
