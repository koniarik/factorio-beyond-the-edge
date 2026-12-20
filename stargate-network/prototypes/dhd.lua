-- The Dial Home Device (PLAN.md, "Dialing"; scripts/dhd.lua): a 2x2 pedestal that links to the
-- nearest gate of its force. It makes that gate its planet's primary gate, dials faster at less
-- energy, and checks the destination before spending any. Its window is the glyph keypad.
--
-- An assembling machine on a void energy source with a hidden no-op recipe, like the gate itself:
-- only machine types freeze on Aquilo (docs/dev/factorio-prototypes.md), and the DHD's crystals
-- must be kept warm too. It never crafts (disabled_by_script).
--
-- Placeholder art: the base game's accumulator, until the sprite renderer (tools/sprites/) draws a
-- pedestal of its own.
data:extend({
  {type = "recipe-category", name = "bte-sgn-dhd"},
  {
    type = "recipe",
    name = "bte-sgn-dhd-idle",
    icon = "__base__/graphics/icons/accumulator.png",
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
    icons = {{icon = "__space-age__/graphics/icons/quantum-processor.png", icon_size = 64, tint = {r = 1, g = 0.45, b = 0.35}}},
    subgroup = "space-related",
    order = "z[bte]-a[stargate]-b[control-crystal]",
    stack_size = 50,
    weight = 10000
  },
  {
    type = "item",
    name = "bte-sgn-dhd",
    icon = "__base__/graphics/icons/accumulator.png",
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
    icon = "__base__/graphics/icons/accumulator.png",
    icon_size = 64,
    flags = {"placeable-player", "player-creation"},
    minable = {mining_time = 1, result = "bte-sgn-dhd"},
    max_health = 500,
    corpse = "accumulator-remnants",
    dying_explosion = "accumulator-explosion",
    collision_box = {{-0.9, -0.9}, {0.9, 0.9}},
    selection_box = {{-1, -1}, {1, 1}},
    crafting_categories = {"bte-sgn-dhd"},
    fixed_recipe = "bte-sgn-dhd-idle",
    crafting_speed = 1,
    energy_usage = "1kW",
    energy_source = {type = "void"},
    heating_energy = feature_flags["freezing"] and "50kW" or nil,
    show_recipe_icon = false,
    graphics_set = {animation = table.deepcopy(data.raw.accumulator.accumulator.chargable_graphics.picture)},
    open_sound = data.raw.accumulator.accumulator.open_sound,
    close_sound = data.raw.accumulator.accumulator.close_sound
  }
})
