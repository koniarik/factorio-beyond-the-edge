-- Every pack except military and promethium science. Space Age is a hard dependency.
local packs = {
  {"automation-science-pack", 1}, {"logistic-science-pack", 1}, {"chemical-science-pack", 1},
  {"production-science-pack", 1}, {"utility-science-pack", 1}, {"space-science-pack", 1},
  {"metallurgic-science-pack", 1}, {"agricultural-science-pack", 1}, {"electromagnetic-science-pack", 1},
  {"cryogenic-science-pack", 1}
}

local base_icon = {icon = "__bte-stargate-network__/graphics/technology/stargate.png", icon_size = 256, scale = 0.5, shift = {0, 0}}

local function badge(icon, shift)
  return {icon = icon, icon_size = 64, scale = 0.65, shift = shift}
end

data:extend({
  {
    type = "technology",
    name = "bte-sgn-experimental-gates",
    icon = "__bte-stargate-network__/graphics/technology/stargate.png",
    icon_size = 256,
    prerequisites = {
      "quantum-processor", "fusion-reactor",
      "speed-module-3", "productivity-module-3", "efficiency-module-3", mods["quality"] and "quality-module-3" or nil
    },
    effects = {{type = "unlock-recipe", recipe = "bte-sgn-construction-kit"}},
    -- Provisional: every pack the prerequisites need, without military or promethium science.
    unit = {
      count = 1000,
      time = 60,
      ingredients = packs
    },
    order = "z-stargate-a"
  },
  {
    type = "technology",
    name = "bte-sgn-dial-home-device",
    icons = {
      base_icon,
      badge("__space-age__/graphics/icons/quantum-processor.png", {-42, 42}),
      badge("__base__/graphics/icons/radar.png", {42, 42})
    },
    prerequisites = {"bte-sgn-experimental-gates"},
    effects = {
      {type = "unlock-recipe", recipe = "bte-sgn-control-crystal"},
      {type = "unlock-recipe", recipe = "bte-sgn-dhd"}
    },
    unit = {
      count = 2000,
      time = 60,
      ingredients = packs
    },
    order = "z-stargate-c"
  },
  {
    type = "technology",
    name = "bte-sgn-rail-transit",
    icons = {
      base_icon,
      badge("__base__/graphics/icons/locomotive.png", {-42, 42}),
      badge("__base__/graphics/icons/rail-signal.png", {42, 42})
    },
    prerequisites = {"bte-sgn-dial-home-device"},
    effects = {{
      type = "nothing",
      effect_description = {"bte-sgn-technology.rail-transit-effect"},
      icon = "__base__/graphics/icons/locomotive.png",
      icon_size = 64
    }},
    unit = {
      count = 5000,
      time = 60,
      ingredients = packs
    },
    order = "z-stargate-d"
  },
  {
    type = "technology",
    name = "bte-sgn-iris",
    icon = "__bte-stargate-network__/graphics/technology/iris.png",
    icon_size = 256,
    prerequisites = {"bte-sgn-rail-transit", "promethium-science-pack"},
    effects = {{
      type = "nothing",
      effect_description = {"bte-sgn-technology.iris-effect"},
      icon = "__space-age__/graphics/icons/tungsten-plate.png",
      icon_size = 64
    }},
    unit = {
      count = 10000,
      time = 60,
      ingredients = (function()
        local with = table.deepcopy(packs)
        with[#with + 1] = {"promethium-science-pack", 1}
        return with
      end)()
    },
    order = "z-stargate-e"
  }
})
