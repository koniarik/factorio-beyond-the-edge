-- Stargate construction. The player fills a construction site (a chest whose slots are filtered to the
-- bill of materials, laid out by data-final-fixes.lua). Every 30 ticks each site is checked, and once
-- it holds the full bill it is replaced in place by an assembling gate, which plays through its stage
-- pictures with a progress bar and, after `build_ticks`, is replaced in turn by the finished gate.
-- The three prototypes share one 14x14 footprint. The bill is a whole number of stacks per material,
-- so a delivery cannot exceed it; anything that still does (another mod changing stack sizes, say) is
-- spilled beside the assembling gate rather than lost.
local Gate = require("scripts.gate")

local Construction = {}

local SITE = "bte-sgn-construction-site"
local ASSEMBLING = "bte-sgn-assembling"
local GATE = "bte-sgn-gate"
local PLAN = "bte-sgn-construction"

-- Half the footprint, in tiles; surplus is spilled just south of it. The building's centre is one tile
-- south-east of its position (prototypes/entities.lua), so positions are shifted by CENTER before use.
local HALF = 7
local CENTER = 1
-- The progress bar lies across the front of the platform, this far south of the centre.
local BAR_WIDTH = 8
local BAR_OFFSET = 5.2
-- Ticks before a gate that could not be finished tries again (see finish).
local RETRY_TICKS = 600

local plan_data
local function plan()
  plan_data = plan_data or prototypes.mod_data[PLAN].data
  return plan_data
end

function Construction.init_storage()
  storage.sites = storage.sites or {}
  storage.builds = storage.builds or {}
  storage.cold = storage.cold or {}
end

-- Heat and frost. A site and the gate assembling on it carry the finished gate's heat store from the
-- start, on every planet (Gate.heat_store: the hidden reactor with its twelve ports and its 5 MW
-- draw), and the gate built there takes it over with its heat (Gate.adopt_heat_store), so heat piped in
-- during construction is not lost. A site or a gate under construction keeps working when it is cold,
-- but where entities need heating (Aquilo) it shows its frozen picture while the store is below
-- Gate.HEAT_WARM. storage.cold, by footprint (surface and position, which the site and the gate under
-- construction share), holds the store (heat_store, heat_tick) and, for a site, the frozen picture
-- laid over it (bte-sgn-site-frost).
local SITE_FROST = "bte-sgn-site-frost"
local FROST_DY = 0.05

local function cold_key(entity)
  return entity.surface_index .. ":" .. entity.position.x .. ":" .. entity.position.y
end

local function needs_heating(surface)
  local planet = surface.planet
  return planet ~= nil and planet.prototype.entities_require_heating
end

-- Whether `entity` (a site or a gate under construction) is frozen, placing its footprint's heat
-- store first, on any planet.
local function is_cold(entity, key)
  local cold = storage.cold[key]
  if not cold then
    cold = {}
    storage.cold[key] = cold
  end
  -- Footprints from before the heat store had a thermometer, which froze for them.
  if cold.thermometer then
    if cold.thermometer.valid then
      cold.thermometer.destroy()
    end
    cold.thermometer = nil
  end
  local store = Gate.heat_store(cold, entity)
  return needs_heating(entity.surface) and store ~= nil and store.temperature < Gate.HEAT_WARM
end

local function remove_site_frost(cold)
  if cold and cold.frost then
    if cold.frost.valid then
      cold.frost.destroy()
    end
    cold.frost = nil
  end
end

local function key_in_use(key)
  for id, site in pairs(storage.sites or {}) do
    if site.valid and (storage.site_keys and storage.site_keys[id] or cold_key(site)) == key then
      return true
    end
  end
  for _, build in pairs(storage.builds or {}) do
    if build.entity.valid and (build.cold_key or cold_key(build.entity)) == key then
      return true
    end
  end
  return false
end

-- Forgets a footprint's frost and heat store, once nothing is being built there any more. Not while
-- the footprint is held (storage.cold_hold): replace() destroys a site or an assembling gate before
-- its successor stands, which would otherwise take the store and its heat with it.
local function forget_cold(key)
  if key == storage.cold_hold or key_in_use(key) then
    return
  end
  local cold = storage.cold[key]
  if cold then
    remove_site_frost(cold)
    for _, entity in pairs({cold.thermometer, cold.heat_store}) do
      if entity.valid then
        entity.destroy()
      end
    end
    storage.cold[key] = nil
  end
end

-- Lays the frozen picture over a cold site, or takes it away.
local function frost_site(site)
  local key = cold_key(site)
  local frozen = is_cold(site, key)
  local cold = storage.cold[key]
  if frozen and not (cold.frost and cold.frost.valid) then
    cold.frost = site.surface.create_entity({name = SITE_FROST, force = site.force, create_build_effect_smoke = false,
      position = {site.position.x, site.position.y + FROST_DY}})
    if cold.frost then
      cold.frost.destructible = false
    end
  elseif not frozen then
    remove_site_frost(cold)
  end
end

-- Filters each material's slots, so only the bill of materials can be delivered, and starts watching the site.
function Construction.register(site)
  if not (site and site.valid) then
    return
  end
  local inventory = site.get_inventory(defines.inventory.chest)
  for _, requirement in ipairs(plan().requirements) do
    for slot = requirement.first_slot, requirement.first_slot + requirement.slots - 1 do
      -- Any quality at or above normal; a bare name would accept normal quality only.
      inventory.set_filter(slot, {name = requirement.name, quality = "normal", comparator = ">="})
    end
  end
  storage.sites[site.unit_number] = site
  storage.site_keys = storage.site_keys or {}
  storage.site_keys[site.unit_number] = cold_key(site)
end

-- Registers every site that already exists, for new and updated games. Assembling gates keep their
-- own records in storage.
function Construction.rebuild()
  Construction.init_storage()
  for _, surface in pairs(game.surfaces) do
    for _, site in pairs(surface.find_entities_filtered({name = SITE})) do
      Construction.register(site)
    end
  end
end

local function totals(contents)
  local counts = {}
  for _, item in pairs(contents) do
    counts[item.name] = (counts[item.name] or 0) + item.count
  end
  return counts
end

local function is_complete(contents)
  local counts = totals(contents)
  for _, requirement in ipairs(plan().requirements) do
    if (counts[requirement.name] or 0) < requirement.amount then
      return false
    end
  end
  return true
end

-- Spills whatever the bill did not need, material by material, in the order the contents list it.
local function spill_surplus(surface, position, contents)
  local needed = {}
  for _, requirement in ipairs(plan().requirements) do
    needed[requirement.name] = requirement.amount
  end
  for _, item in pairs(contents) do
    local used = math.min(item.count, needed[item.name] or 0)
    needed[item.name] = (needed[item.name] or 0) - used
    if item.count > used then
      surface.spill_item_stack({
        position = {position.x + CENTER, position.y + CENTER + HALF + 0.5},
        stack = {name = item.name, count = item.count - used, quality = item.quality},
        enable_looted = false,
        allow_belts = false
      })
    end
  end
end

-- Destroys `old` and creates `name` in its place, keeping position, force, quality, health fraction,
-- and last user. If that fails, which only another mod's entity in the footprint should be able to
-- cause, the old building is put back and returned second.
local function replace(old, name)
  local surface, position, force, quality = old.surface, old.position, old.force, old.quality
  local old_name = old.name
  local health_ratio, last_user = old.get_health_ratio(), old.last_user
  old.destroy({raise_destroy = true})
  local new = surface.create_entity({
    name = name, position = position, force = force, quality = quality, raise_built = true
  })
  if not new then
    log("bte-stargate-network: could not place " .. name .. " at " .. serpent.line(position) .. "; restoring " .. old_name)
    local restored = surface.create_entity({
      name = old_name, position = position, force = force, quality = quality, raise_built = true
    })
    return nil, restored
  end
  new.health = new.max_health * health_ratio
  if last_user then
    new.last_user = last_user
  end
  return new, nil
end

local function discard_build(id, build, keep_cold)
  -- Forgotten first: the build would otherwise still count its footprint as in use (key_in_use), and
  -- an assembling gate destroyed while still valid left its heat store behind.
  storage.builds[id] = nil
  if not keep_cold and build.cold_key then
    forget_cold(build.cold_key)
  end
  for _, key in pairs({"bar_background", "bar_fill"}) do
    if build[key] and build[key].valid then
      build[key].destroy()
    end
  end
end

-- Starts timing an assembling gate and draws its progress bar over the front of the platform.
local function start_build(entity, finish_tick)
  local existing = storage.builds[entity.unit_number]
  if existing then
    existing.finish_tick = finish_tick
    return
  end
  local x, y = entity.position.x + CENTER - BAR_WIDTH / 2, entity.position.y + CENTER + BAR_OFFSET
  local build = {entity = entity, finish_tick = finish_tick, stage = 1, bar_left = x, bar_top = y,
    cold_key = cold_key(entity)}
  -- Above the building, whose ring is tall enough to cover a bar drawn at the default layer.
  build.bar_background = rendering.draw_rectangle({
    color = {0.06, 0.06, 0.06, 0.85}, filled = true, surface = entity.surface,
    left_top = {x - 0.12, y - 0.12}, right_bottom = {x + BAR_WIDTH + 0.12, y + 0.47},
    render_layer = "entity-info-icon-above"
  })
  build.bar_fill = rendering.draw_rectangle({
    color = {0.12, 0.78, 0.94, 1}, filled = true, surface = entity.surface,
    left_top = {x, y}, right_bottom = {x, y + 0.35}, render_layer = "entity-info-icon-above"
  })
  storage.builds[entity.unit_number] = build
end

-- Replaces a full site with an assembling gate and starts the clock. If the gate cannot be placed the
-- site is put back with everything that was in it.
local function complete(site)
  local contents = site.get_inventory(defines.inventory.chest).get_contents()
  local position, surface = site.position, site.surface
  local key = cold_key(site)
  storage.cold_hold = key
  local assembling, restored = replace(site, ASSEMBLING)
  storage.cold_hold = nil
  if not (assembling or restored) then
    -- Nothing stands on the footprint any more: its store goes too.
    forget_cold(key)
  end
  -- The assembling gate shows frost by its own pictures, not the site's overlay.
  remove_site_frost(storage.cold[key])
  if not assembling then
    if restored then
      for _, item in pairs(contents) do
        restored.insert(item)
      end
    end
    return
  end
  spill_surplus(surface, position, contents)
  start_build(assembling, game.tick + plan().build_ticks)
end

-- Replaces an assembling gate with the finished one. If that fails, the assembling gate is restored
-- and tries again shortly.
local function finish(id, build)
  local entity = build.entity
  -- The finished gate takes over the footprint's heat store; a gate that could not be placed keeps it.
  discard_build(id, build, true)
  storage.cold_hold = build.cold_key
  -- Offered before the gate stands, so the gate takes the store when it first looks for one (while it
  -- registers, to decide whether it is frozen) rather than making a cold one of its own.
  local cold = storage.cold[build.cold_key]
  storage.heat_handover = cold and cold.heat_store and {key = build.cold_key, store = cold.heat_store, tick = cold.heat_tick}
  local gate, restored = replace(entity, GATE)
  storage.cold_hold, storage.heat_handover = nil, nil
  if gate then
    local record = Gate.get(gate.unit_number)
    if cold and record then
      Gate.adopt_heat_store(record, cold.heat_store, cold.heat_tick)
      cold.heat_store = nil
    end
    forget_cold(build.cold_key)
  elseif not restored then
    forget_cold(build.cold_key)
  end
  if not gate and restored then
    start_build(restored, game.tick + RETRY_TICKS)
  end
end

-- Shows the stage picture and bar for the fraction of the build that has passed.
local function show_progress(build, remaining)
  local bill = plan()
  local fraction = math.min(1, math.max(0, 1 - remaining / bill.build_ticks))
  local stage = math.min(bill.stages, math.floor(fraction * bill.stages) + 1)
  -- Variations stages + 1 onwards are the same stages frozen (prototypes/entities.lua).
  -- Builds from before frost had no key.
  build.cold_key = build.cold_key or cold_key(build.entity)
  local frozen = is_cold(build.entity, build.cold_key)
  local variation = frozen and bill.stages + stage or stage
  if variation ~= build.variation then
    build.entity.graphics_variation = variation
    build.variation = variation
  end
  build.stage = stage
  build.bar_fill.right_bottom = {build.bar_left + BAR_WIDTH * fraction, build.bar_top + 0.35}
end

function Construction.update()
  -- Replacing an entity registers its successor, so decide first and change the tables afterwards.
  local ready, finished = {}, {}
  storage.cold = storage.cold or {}
  storage.site_keys = storage.site_keys or {}
  for id, site in pairs(storage.sites) do
    if not site.valid then
      storage.sites[id] = nil
      -- Mined or destroyed; a completed site's footprint carries on with the gate under construction.
      if storage.site_keys[id] then
        forget_cold(storage.site_keys[id])
      end
      storage.site_keys[id] = nil
    elseif is_complete(site.get_inventory(defines.inventory.chest).get_contents()) then
      ready[#ready + 1] = site
    else
      frost_site(site)
    end
  end
  for id, build in pairs(storage.builds) do
    local remaining = build.finish_tick - game.tick
    if not build.entity.valid then
      discard_build(id, build)
    elseif remaining <= 0 then
      finished[#finished + 1] = id
    else
      show_progress(build, remaining)
    end
  end
  for _, site in pairs(ready) do
    storage.sites[site.unit_number] = nil
    storage.site_keys[site.unit_number] = nil
    remove_site_frost(storage.cold[cold_key(site)])
    complete(site)
  end
  for _, id in pairs(finished) do
    finish(id, storage.builds[id])
  end
end

function Construction.register_assembling(entity)
  Construction.init_storage()
  if entity and entity.valid and not storage.builds[entity.unit_number] then
    start_build(entity, game.tick + plan().build_ticks)
  end
end

-- A gate destroyed under assembly leaves the wreck of the stage it shows (the plan's remnants, by
-- picture; the frozen pictures follow the six stages). Its prototype has no corpse, since a
-- prototype's corpse cannot follow its graphics variation.
function Construction.died(entity)
  local bill = plan()
  local variation = entity.graphics_variation or 1
  local remnants = bill.remnants[(variation - 1) % bill.stages + 1]
  entity.surface.create_entity({name = remnants, position = entity.position, force = "neutral"})
end

function Construction.removed(entity)
  local id = entity and entity.unit_number
  if not id then
    return
  end
  if storage.sites and storage.sites[id] then
    storage.sites[id] = nil
    local key = storage.site_keys and storage.site_keys[id]
    if storage.site_keys then
      storage.site_keys[id] = nil
    end
    if key and storage.cold then
      forget_cold(key)
    end
  end
  if storage.builds and storage.builds[id] then
    discard_build(id, storage.builds[id])
  end
end

function Construction.surface_deleted(surface_index)
  for id, site in pairs(storage.sites or {}) do
    if not site.valid or site.surface_index == surface_index then
      storage.sites[id] = nil
    end
  end
  for key in pairs(storage.cold or {}) do
    if key:match("^(%d+):") == tostring(surface_index) then
      storage.cold[key] = nil
    end
  end
  for id, build in pairs(storage.builds or {}) do
    if not build.entity.valid or build.entity.surface_index == surface_index then
      discard_build(id, build)
    end
  end
end

return Construction
