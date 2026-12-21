-- The Dial Home Device (PLAN.md, "Dialing"; scripts/dhd.lua): a 2x2 pedestal that links to the
-- nearest gate of its force. It makes that gate its planet's primary gate, dials faster at less
-- energy, and checks the destination before spending any. Its window is the glyph keypad.
--
-- An assembling machine on a void energy source with a hidden no-op recipe, like the gate itself:
-- only machine types freeze on Aquilo (docs/dev/factorio-prototypes.md), and the DHD's crystals
-- must be kept warm too. It never crafts (disabled_by_script).
--
-- Its art is the drum (tools/sprites/models/sgn-dhd-drum.js, design C, picked on 2026-12-21), with a
-- frozen picture from the gate's frost, lights the script draws as its gate dials, and a heat glow.
-- Its icon (models/sgn-dhd-icon.js) is the drum with its lenses lit, and its remnants
-- (models/sgn-dhd-ruin.js, bte-sgn-dhd-remnants) the drum wrecked.
local sprites = "__bte-stargate-network__/graphics/entity/dhd/dhd-"
local function sprite(layer, options)
  options = options or {}
  options.scale = 0.5
  options.priority = "high"
  return util.sprite_load(sprites .. layer, options)
end

-- The lights scripts/console_lights.lua draws as the gate dials: a glow sprite for each key (glyph n's
-- key is key-n) and each rim lens (in the gate's chevron order), the centre lens, and the cyan lamp.
local lights = {}
local function light(layer)
  local spec = sprite(layer, {blend_mode = "additive", draw_as_glow = true})
  spec.type, spec.name = "sprite", "bte-sgn-dhd-" .. layer
  lights[#lights + 1] = spec
end
for n = 1, 32 do light("key-" .. n) end
for k = 1, 7 do light("chevron-" .. k) end
light("glow-dome")
light("glow-lights")
data:extend(lights)

-- The hot console (scripts/console_lights.lua, glow): its hose, tinted as the gate's heat glow is
-- (bte-sgn-gate-heat, prototypes/entities.lua), and its glyphs, untinted as the gate's track-heat, so
-- their thin strokes glow as much as the hose; each with a light copy for the night.
local function heat(layer, tint)
  return {
    type = "sprite", name = "bte-sgn-dhd-" .. layer,
    layers = {sprite(layer, {tint = tint}), sprite(layer, {draw_as_light = true})}
  }
end
data:extend({heat("heat", {0.6, 0.52, 0.25, 0.6}), heat("heat-glyphs")})

-- The console's heat store (PLAN.md, the dialing console; scripts/dhd.lua): a hidden reactor over its
-- footprint, as the gate's (bte-sgn-heat-store), with a port in each side, so pipes come from any
-- direction. Its heating_radius keeps the console itself heated while the store is warm, as a heat
-- source inside a building does (docs/dev/factorio-prototypes.md), and the console's own 50 kW of
-- heating is drawn from it; below that the game freezes the console. Capacity by reactor time: one
-- nuclear reactor (40 MW) brings it from 15 °C to 30 °C in about 6 s, a hundredth of the gate's 10
-- minutes: 16 MJ a degree. It holds up to 1,000 °C, and glows from 350 °C, as the gate does.
local vanilla_reactor = data.raw.reactor["nuclear-reactor"]
local PORTS = {
  {position = {-0.5, -0.5}, direction = defines.direction.north},
  {position = {0.5, -0.5}, direction = defines.direction.east},
  {position = {0.5, 0.5}, direction = defines.direction.south},
  {position = {-0.5, 0.5}, direction = defines.direction.west},
}
-- The vanilla reactor's patch for the middle port of each side (its sheets hold three a side, in the
-- order north, east, south, west), as the gate's ports use.
local PATCH = {[defines.direction.north] = 2, [defines.direction.east] = 5, [defines.direction.south] = 8,
  [defines.direction.west] = 11}
local function variation(sheet, index)
  if sheet.layers then
    local layers = {}
    for _, layer in ipairs(sheet.layers) do
      layers[#layers + 1] = variation(layer, index)
    end
    return {layers = layers}
  end
  local one = table.deepcopy(sheet)
  one.variation_count = nil
  one.x = (index - 1) * sheet.width
  return one
end
-- A port with no pipe draws nothing: the reactor's capped patch has no frozen picture (a reactor
-- never freezes), so it stood out as a dark square on the frozen gate.
local function patches(field)
  local variations = {}
  for _, port in ipairs(PORTS) do
    variations[#variations + 1] = field:find("disconnected", 1, true) and util.empty_sprite()
      or variation(vanilla_reactor[field].sheet, PATCH[port.direction])
  end
  return variations
end
data:extend({{
  type = "reactor",
  name = "bte-sgn-dhd-heat-store",
  icons = {{icon = "__bte-stargate-network__/graphics/icons/dialing-console.png", icon_size = 64}},
  localised_name = {"entity-name.bte-sgn-dhd"},
  flags = {"placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable", "not-selectable-in-game",
    "not-upgradable", "no-copy-paste", "not-in-kill-statistics", "not-rotatable"},
  hidden = true,
  hidden_in_factoriopedia = true,
  selectable_in_game = false,
  collision_box = {{-0.9, -0.9}, {0.9, 0.9}},
  collision_mask = {layers = {}},
  max_health = 500,
  consumption = "1W",
  energy_source = {type = "void"},
  neighbour_bonus = 0,
  heating_radius = 1,
  scale_energy_usage = false,
  heat_buffer = {
    max_temperature = 1000,
    specific_heat = "16MJ",
    max_transfer = "1GW",
    -- The ports glow once the console is warm.
    minimum_glow_temperature = 30,
    connections = PORTS
  },
  connection_patches_connected = patches("connection_patches_connected"),
  connection_patches_disconnected = patches("connection_patches_disconnected"),
  heat_connection_patches_connected = patches("heat_connection_patches_connected"),
  heat_connection_patches_disconnected = patches("heat_connection_patches_disconnected"),
}})

data:extend({
  {type = "recipe-category", name = "bte-sgn-dhd"},
  {
    type = "recipe",
    name = "bte-sgn-dhd-idle",
    icon = "__bte-stargate-network__/graphics/icons/dialing-console.png",
    icon_size = 64,
    categories = {"bte-sgn-dhd"},
    energy_required = 60,
    ingredients = {},
    results = {},
    enabled = true,
    hidden = true,
    hide_from_player_crafting = true
  },
  {
    type = "item",
    name = "bte-sgn-control-crystal",
    -- An etched crystal blade in a ferrule (tools/sprites/models/sgn-control-crystal-icon.js).
    icon = "__bte-stargate-network__/graphics/icons/control-crystal.png",
    icon_size = 64,
    subgroup = "space-related",
    order = "z[bte]-a[stargate]-b[control-crystal]",
    stack_size = 50,
    weight = 10000
  },
  {
    type = "item",
    name = "bte-sgn-dhd",
    icon = "__bte-stargate-network__/graphics/icons/dialing-console.png",
    icon_size = 64,
    subgroup = "space-related",
    order = "z[bte]-a[stargate]-c[dhd]",
    place_result = "bte-sgn-dhd",
    stack_size = 10,
    weight = 100000
  },
  {
    type = "recipe",
    name = "bte-sgn-control-crystal",
    categories = {"electromagnetics"},
    energy_required = 10,
    ingredients = {
      {type = "item", name = "holmium-plate", amount = 5},
      {type = "item", name = "quantum-processor", amount = 1}
    },
    results = {{type = "item", name = "bte-sgn-control-crystal", amount = 1}},
    enabled = false
  },
  {
    type = "recipe",
    name = "bte-sgn-dhd",
    categories = {"crafting"},
    energy_required = 30,
    ingredients = {
      {type = "item", name = "bte-sgn-control-crystal", amount = 8},
      {type = "item", name = "supercapacitor", amount = 10},
      {type = "item", name = "refined-concrete", amount = 50},
      {type = "item", name = "tungsten-plate", amount = 20}
    },
    results = {{type = "item", name = "bte-sgn-dhd", amount = 1}},
    enabled = false
  },
  {
    type = "assembling-machine",
    name = "bte-sgn-dhd",
    icon = "__bte-stargate-network__/graphics/icons/dialing-console.png",
    icon_size = 64,
    flags = {"placeable-player", "player-creation"},
    minable = {mining_time = 1, result = "bte-sgn-dhd"},
    max_health = 500,
    corpse = "bte-sgn-dhd-remnants",
    dying_explosion = "accumulator-explosion",
    collision_box = {{-0.9, -0.9}, {0.9, 0.9}},
    selection_box = {{-1, -1}, {1, 1}},
    -- The drum's dial reaches 1.8 tiles above the centre, past the 1-tile box (the accumulator sets 0.5).
    drawing_box_vertical_extension = 0.8,
    crafting_categories = {"bte-sgn-dhd"},
    fixed_recipe = "bte-sgn-dhd-idle",
    crafting_speed = 1,
    energy_usage = "1kW",
    energy_source = {type = "void"},
    heating_energy = feature_flags["freezing"] and "50kW" or nil,
    show_recipe_icon = false,
    graphics_set = {
      animation = {layers = {sprite("main"), sprite("shadow", {draw_as_shadow = true})}},
      -- Drawn over the building while it is frozen on Aquilo: the whole drum frosted, as the gate is.
      frozen_patch = sprite("frozen")
    },
    open_sound = data.raw.accumulator.accumulator.open_sound,
    close_sound = data.raw.accumulator.accumulator.close_sound
  }
})

-- What a destroyed dialing console leaves, with vanilla remnants' lifetime fields (accumulator-remnants).
data:extend({{
  type = "corpse",
  name = "bte-sgn-dhd-remnants",
  localised_name = {"remnant-name", {"entity-name.bte-sgn-dhd"}},
  icon = "__bte-stargate-network__/graphics/icons/dialing-console.png",
  icon_size = 64,
  flags = {"placeable-neutral", "not-on-map"},
  hidden_in_factoriopedia = true,
  subgroup = "remnants",
  order = "z[bte]-b[dialing-console]",
  selection_box = {{-1, -1}, {1, 1}},
  tile_width = 2,
  tile_height = 2,
  selectable_in_game = false,
  time_before_removed = 60 * 60 * 15,
  expires = false,
  final_render_layer = "remnants",
  remove_on_tile_placement = false,
  animation = {layers = {
    sprite("remnants-main"),
    sprite("remnants-shadow", {draw_as_shadow = true})
  }}
}})
