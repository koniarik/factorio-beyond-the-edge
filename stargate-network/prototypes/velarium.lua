-- The velarium chain (README.md, "Velarium"; PLAN.md, "Velarium"): the metal the gates are made of.
-- It is never found in the ground. A fourth asteroid chunk kind carries it along the routes from
-- Nauvis (the routes are set at the end of this file). A crusher breaks the chunk into ore, a furnace
-- smelts the ore into crude velarium, and a centrifuge separates that into stable velarium and a
-- little unstable velarium. Stable velarium smelts into plates. Unstable velarium spoils back
-- into stable velarium, unless a chemical plant quenches it in light oil into liquid velarium, which
-- is crystallized and then encapsulated into pellets that keep.

local ICONS = "__bte-stargate-network__/graphics/icons/"
local CHUNK_MAPS = "__bte-stargate-network__/graphics/entity/velarium-asteroid-chunk/"
local MINUTE = 60 * 60

local function icon(name)
  return ICONS .. name .. ".png"
end

-- Variant pictures for the ground and belts, as vanilla ores have (iron-ore.png and iron-ore-1 to -3).
local function pictures(names)
  local list = {}
  for _, name in ipairs(names) do
    list[#list + 1] = {size = 64, filename = icon(name), scale = 0.5, mipmap_count = 4}
  end
  return list
end

-- The chain's own row in the Space tab, after the gate's items, in process order.
data:extend({{
  type = "item-subgroup",
  name = "bte-sgn-velarium",
  group = "space",
  order = "zz[bte]-b[velarium]"
}})

local function item(name, file, order, stack_size, weight, extra)
  local prototype = {
    type = "item",
    name = name,
    icon = icon(file),
    icon_size = 64,
    subgroup = "bte-sgn-velarium",
    order = order,
    stack_size = stack_size,
    weight = weight
  }
  for key, value in pairs(extra or {}) do
    prototype[key] = value
  end
  return prototype
end

data:extend({
  -- The chunk item stacks and weighs as Space Age's chunks do: one a slot, ten a rocket.
  item("bte-sgn-velarium-chunk", "velarium-chunk", "a[chunk]", 1, 100 * kg,
    {pictures = pictures({"velarium-chunk", "velarium-chunk-2", "velarium-chunk-3"})}),
  item("bte-sgn-velarium-ore", "velarium-ore", "b[ore]", 50, 5 * kg,
    {pictures = pictures({"velarium-ore", "velarium-ore-1", "velarium-ore-2", "velarium-ore-3"})}),
  item("bte-sgn-crude-velarium", "crude-velarium", "c[crude]", 50, 10 * kg),
  item("bte-sgn-stable-velarium", "stable-velarium", "d[stable]", 100, 10 * kg),
  -- Unstable velarium decays into stable velarium, as naquadria decays into naquadah. Quality lasts
  -- longer (QualityPrototype::spoil_ticks_multiplier), as for Space Age's spoilable items.
  item("bte-sgn-unstable-velarium", "unstable-velarium", "e[unstable]", 50, 10 * kg, {
    spoil_ticks = 30 * MINUTE,
    spoil_result = "bte-sgn-stable-velarium",
    quality_affects_spoil_ticks = true
  }),
  -- Heavy: 100 plates fill a rocket, against 1,000 iron plates.
  item("bte-sgn-velarium-plate", "velarium-plate", "f[plate]", 100, 10 * kg),
  item("bte-sgn-velarium-crystal", "velarium-crystal", "h[crystal]", 50, 5 * kg),
  -- Pellets keep: quenching stopped unstable velarium's clock, so they ship as ordinary goods.
  item("bte-sgn-velarium-pellet", "velarium-pellet", "i[pellet]", 100, 1 * kg),
  {
    type = "fluid",
    name = "bte-sgn-liquid-velarium",
    icon = icon("liquid-velarium"),
    icon_size = 64,
    subgroup = "bte-sgn-velarium",
    order = "g[liquid]",
    -- Light oil's temperatures, as it is mostly the oil it was quenched in.
    default_temperature = data.raw.fluid["light-oil"].default_temperature,
    max_temperature = data.raw.fluid["light-oil"].max_temperature,
    heat_capacity = data.raw.fluid["light-oil"].heat_capacity,
    -- Gold, from the light oil it is quenched in, with a blue flow (picked by the user, 2026-12-21).
    base_color = {0.70, 0.50, 0.04},
    flow_color = {0.15, 0.35, 1.00},
    auto_barrel = true
  }
})

-- The asteroid chunk that floats along the routes. A copy of Space Age's metallic chunk, with its own
-- maps (tools/sprites/velarium-chunk-maps.mjs) under the metallic chunk's lights, but a cyan back light.
local chunk = table.deepcopy(data.raw["asteroid-chunk"]["metallic-asteroid-chunk"])
chunk.name = "bte-sgn-velarium-asteroid-chunk"
chunk.icon = icon("velarium-chunk")
chunk.icon_size = 64
chunk.icons = nil
chunk.localised_description = {"item-description.bte-sgn-velarium-chunk"}
chunk.factoriopedia_simulation = nil
chunk.order = "z[bte]-a[velarium]-e[chunk]"
chunk.minable.result = "bte-sgn-velarium-chunk"
-- Still to do: the copy keeps the metallic chunk's mining_particle and dying_trigger_effect, so a
-- velarium chunk still throws the metallic chunk's grey and red debris.
local variations = {}
for n = 1, 8 do
  local file = CHUNK_MAPS .. "velarium-chunk-%s-" .. string.format("%02d", n) .. ".png"
  variations[n] = {
    color_texture = {filename = string.format(file, "colour"), size = 50, scale = 0.5},
    shadow_shift = {0.25, 0.25},
    normal_map = {filename = string.format(file, "normal"), premul_alpha = false, size = 50, scale = 0.5},
    roughness_map = {filename = string.format(file, "roughness"), premul_alpha = false, size = 50, scale = 0.5}
  }
end
chunk.graphics_set.variations = variations
chunk.graphics_set.lights[2] = {color = {0.1, 0.42, 0.6}, direction = {-1, -45, 0.1}}
data:extend({chunk})

-- Liquid velarium's tint in a chemical plant: the fluid's gold as the liquid, its blue flow as the
-- foam and smoke.
local tint = {primary = {0.70, 0.50, 0.04}, secondary = {0.15, 0.35, 1.00}, tertiary = {0.15, 0.35, 1.00},
  quaternary = {0.15, 0.35, 1.00}}

local function recipe(prototype)
  prototype.type = "recipe"
  prototype.enabled = false
  prototype.allow_productivity = true
  prototype.subgroup = prototype.subgroup or "bte-sgn-velarium"
  return prototype
end

data:extend({
  -- Crushing, as Space Age's basic crushing: the chunk comes back 30% of the time.
  recipe({
    name = "bte-sgn-velarium-crushing",
    icons = {
      {icon = icon("velarium-chunk"), icon_size = 64},
      {icon = icon("velarium-ore"), icon_size = 64, scale = 0.25, shift = {8, 8}}
    },
    categories = {"crushing"},
    order = "a[chunk]-b[crushing]",
    energy_required = 2,
    ingredients = {{type = "item", name = "bte-sgn-velarium-chunk", amount = 1, ignored_by_stats = 1}},
    results = {
      {type = "item", name = "bte-sgn-velarium-ore", amount = 9},
      {type = "item", name = "bte-sgn-velarium-chunk", amount = 1, independent_probability = 0.3, ignored_by_stats = 1}
    },
    main_product = "bte-sgn-velarium-ore",
    auto_recycle = false,
    allow_decomposition = false
  }),
  recipe({
    name = "bte-sgn-crude-velarium",
    categories = {"smelting"},
    order = "c[crude]",
    -- 3.2 s an ore, as iron smelts.
    energy_required = 12.8,
    ingredients = {{type = "item", name = "bte-sgn-velarium-ore", amount = 4}},
    results = {{type = "item", name = "bte-sgn-crude-velarium", amount = 1}},
    main_product = "bte-sgn-crude-velarium"
  }),
  -- Resonance separation, as uranium processing separates uranium-235 from uranium-238: 8 stable
  -- velarium every time, and 1 unstable velarium 20% of the time.
  recipe({
    name = "bte-sgn-velarium-separation",
    icons = {
      {icon = icon("crude-velarium"), icon_size = 64, scale = 0.375, shift = {0, -5}},
      {icon = icon("stable-velarium"), icon_size = 64, scale = 0.3, shift = {-8, 6}},
      {icon = icon("unstable-velarium"), icon_size = 64, scale = 0.3, shift = {8, 6}}
    },
    categories = {"centrifuging"},
    order = "d[separation]",
    energy_required = 12,
    ingredients = {{type = "item", name = "bte-sgn-crude-velarium", amount = 10}},
    results = {
      {type = "item", name = "bte-sgn-stable-velarium", amount = 8},
      {type = "item", name = "bte-sgn-unstable-velarium", amount = 1, independent_probability = 0.2}
    },
    auto_recycle = false
  }),
  recipe({
    name = "bte-sgn-velarium-plate",
    categories = {"smelting"},
    order = "f[plate]",
    energy_required = 3.2,
    ingredients = {{type = "item", name = "bte-sgn-stable-velarium", amount = 1}},
    results = {{type = "item", name = "bte-sgn-velarium-plate", amount = 1}},
    main_product = "bte-sgn-velarium-plate"
  }),
  -- The pellet chain: quenching in light oil stops unstable velarium's clock, since fluids never spoil.
  recipe({
    name = "bte-sgn-velarium-quenching",
    categories = {"chemistry"},
    order = "g[quenching]",
    energy_required = 2,
    ingredients = {
      {type = "item", name = "bte-sgn-unstable-velarium", amount = 1},
      {type = "fluid", name = "light-oil", amount = 20}
    },
    results = {{type = "fluid", name = "bte-sgn-liquid-velarium", amount = 10}},
    main_product = "bte-sgn-liquid-velarium",
    crafting_machine_tint = tint
  }),
  recipe({
    name = "bte-sgn-velarium-crystallization",
    categories = {"chemistry"},
    order = "h[crystal]",
    energy_required = 5,
    ingredients = {
      {type = "fluid", name = "bte-sgn-liquid-velarium", amount = 10},
      {type = "item", name = "sulfur", amount = 1}
    },
    results = {{type = "item", name = "bte-sgn-velarium-crystal", amount = 1}},
    main_product = "bte-sgn-velarium-crystal",
    crafting_machine_tint = tint
  }),
  recipe({
    name = "bte-sgn-velarium-pellet",
    categories = {"crafting"},
    order = "i[pellet]",
    energy_required = 10,
    ingredients = {
      {type = "item", name = "bte-sgn-velarium-crystal", amount = 1},
      {type = "item", name = "plastic-bar", amount = 2},
      {type = "item", name = "steel-plate", amount = 1}
    },
    results = {{type = "item", name = "bte-sgn-velarium-pellet", amount = 100}},
    main_product = "bte-sgn-velarium-pellet"
  })
})

local unlocks = {}
for _, name in ipairs({"bte-sgn-velarium-crushing", "bte-sgn-crude-velarium", "bte-sgn-velarium-separation",
  "bte-sgn-velarium-plate", "bte-sgn-velarium-quenching", "bte-sgn-velarium-crystallization", "bte-sgn-velarium-pellet"}) do
  unlocks[#unlocks + 1] = {type = "unlock-recipe", recipe = name}
end

data:extend({{
  type = "technology",
  name = "bte-sgn-velarium-processing",
  -- A placeholder: the 64 px chunk item icon, until a technology icon is drawn (PLAN.md, "Icons",
  -- still to draw).
  icon = icon("velarium-chunk"),
  icon_size = 64,
  prerequisites = {"space-science-pack", "uranium-processing"},
  effects = unlocks,
  -- As much as Space Age's Space Platform Thruster (PLAN.md, "Technologies").
  unit = {
    count = 500,
    time = 60,
    ingredients = {
      {"automation-science-pack", 1}, {"logistic-science-pack", 1}, {"chemical-science-pack", 1}, {"space-science-pack", 1}
    }
  },
  order = "z-stargate-0"
}})

-- The routes from Nauvis carry the chunk along their whole length (PLAN.md, "Where the chunks are"):
-- at each of the route's spawn points, SHARE times the chance of all its chunks there, on top of them.
-- SHARE is the user's "around 10%" (2026-12-21), checked by a game probe (docs/dev/factorio-runtime.md,
-- "The velarium share"): the yardstick ship, 4 asteroid collectors at 100 km/s, catches about 16 chunks a
-- round trip, so one gate's 477 plates take about 12 round trips.
local SHARE = 0.11
for _, route in ipairs({"nauvis-vulcanus", "nauvis-gleba", "nauvis-fulgora"}) do
  local connection = data.raw["space-connection"][route]
  local total = {}
  for _, definition in ipairs(connection.asteroid_spawn_definitions or {}) do
    if definition.type == "asteroid-chunk" then
      for _, point in ipairs(definition.spawn_points) do
        total[point.distance] = total[point.distance] or {point = point, probability = 0}
        total[point.distance].probability = total[point.distance].probability + point.probability
      end
    end
  end
  local points = {}
  for distance, entry in pairs(total) do
    points[#points + 1] = {distance = distance, probability = SHARE * entry.probability, speed = entry.point.speed,
      angle_when_stopped = entry.point.angle_when_stopped}
  end
  table.sort(points, function(a, b) return a.distance < b.distance end)
  table.insert(connection.asteroid_spawn_definitions,
    {type = "asteroid-chunk", asteroid = "bte-sgn-velarium-asteroid-chunk", spawn_points = points})
end
