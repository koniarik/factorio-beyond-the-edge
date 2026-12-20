data:extend({
  {
    type = "recipe",
    name = "bte-sgn-construction-kit",
    categories = {"crafting"},
    energy_required = 60,
    -- The scarce high-end parts and some of the structure; the bulk goes to the construction site
    -- (prototypes/construction.lua).
    -- Space Age can run without Quality, so its quality modules then give way to efficiency modules.
    ingredients = {
      {type = "item", name = "quantum-processor", amount = 16},
      {type = "item", name = "supercapacitor", amount = 10},
      {type = "item", name = mods["quality"] and "quality-module-3" or "efficiency-module-3", amount = 8},
      {type = "item", name = "tungsten-plate", amount = 50},
      {type = "item", name = "refined-concrete", amount = 100},
      {type = "item", name = "superconductor", amount = 50},
      {type = "item", name = "holmium-plate", amount = 50}
    },
    results = {{type = "item", name = "bte-sgn-construction-kit", amount = 1}},
    main_product = "bte-sgn-construction-kit",
    enabled = false,
    subgroup = "space-related",
    order = "z[bte]-a[stargate]-a[construction-kit]"
  },
  -- The open portal: what the finished gate (an assembling machine, prototypes/entities.lua) "crafts"
  -- while it is open, so the engine applies its circuit condition and loops its hum. No ingredients, no results.
  {
    type = "recipe-category",
    name = "bte-sgn-portal"
  },
  {
    type = "recipe",
    name = "bte-sgn-portal",
    icon = "__bte-stargate-network__/graphics/icons/stargate.png",
    icon_size = 64,
    categories = {"bte-sgn-portal"},
    energy_required = 60,
    ingredients = {},
    results = {},
    enabled = true,
    hidden = true,
    hide_from_player_crafting = true
  }
})
