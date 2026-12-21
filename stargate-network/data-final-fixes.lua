-- Runs after every mod's data stage, so stack sizes are final: lays out the construction site's
-- slots (one filtered slot per stack of each material), describes the bill of materials in the
-- site's and the kit's tooltips, and publishes the plan to the runtime as a mod-data prototype.
-- The materials come from the bte-sgn-construction-bill mod-data (data.lua), which other mods
-- may have replaced.
local construction = require("prototypes.construction")
local bill = data.raw["mod-data"]["bte-sgn-construction-bill"].data.requirements

local item_types = {
  "item", "module", "capsule", "tool", "ammo", "armor", "gun", "repair-tool",
  "item-with-entity-data", "rail-planner", "spidertron-remote", "space-platform-starter-pack"
}

local function stack_size(name)
  for _, type_name in pairs(item_types) do
    local prototype = data.raw[type_name] and data.raw[type_name][name]
    if prototype then
      return prototype.stack_size
    end
  end
  error("bte-stargate-network: unknown construction material " .. name)
end

local requirements = {}
local description = {"", {"bte-sgn-construction.requirements"}}
local next_slot = 1
for _, requirement in ipairs(bill) do
  -- Rounded up to whole stacks, so each material's slots hold exactly the amount and a delivery
  -- cannot overshoot. The built-in bills are whole stacks already; this covers other mods' bills.
  local stack = stack_size(requirement.name)
  local slots = math.max(1, math.ceil(requirement.amount / stack))
  local amount = slots * stack
  requirements[#requirements + 1] = {
    name = requirement.name, amount = amount, slots = slots, first_slot = next_slot
  }
  next_slot = next_slot + slots
  -- One nested list per material: a localised string takes at most 20 parameters.
  description[#description + 1] = {
    "", "\n[item=" .. requirement.name .. "] ", {"?", {"item-name." .. requirement.name}, {"entity-name." .. requirement.name}, requirement.name}, " × " .. amount
  }
end

local site = data.raw.container["bte-sgn-construction-site"]
site.inventory_size = next_slot - 1
site.localised_description = {"", {"entity-description.bte-sgn-construction-site"}, "\n", description}
data.raw.item["bte-sgn-construction-kit"].localised_description =
  {"", {"item-description.bte-sgn-construction-kit"}, "\n", description}

data:extend({
  {
    type = "mod-data",
    name = "bte-sgn-construction",
    data = {
      build_ticks = construction.build_ticks,
      stages = construction.stages,
      remnants = construction.remnants,
      requirements = requirements
    }
  }
})

-- Ground characters, spidertron and pentapod legs, cars and tanks, and ground units collide with
-- the gate's barriers (prototypes/entities.lua), which cover only the machinery, so all of them
-- pass through the lanes while modded flying vehicles or characters (which drop `player`) stay free.
-- Done last, so prototypes added by other mods are covered too.
local collision_mask_util = require("collision-mask-util")
for _, type_name in pairs({"character", "spider-leg", "car", "unit"}) do
  for _, prototype in pairs(data.raw[type_name] or {}) do
    local mask = collision_mask_util.get_mask(prototype)
    if mask.layers.player then
      mask.layers["bte-sgn-barrier"] = true
      prototype.collision_mask = mask
    end
  end
end

-- Gate addresses for every planet (prototypes/addresses.lua): each planet's point-of-origin signal,
-- and the table the runtime reads.
do
  local Addresses = require("prototypes.addresses")
  local planets = {}
  for name in pairs(data.raw.planet or {}) do
    planets[#planets + 1] = name
  end
  local table_ = Addresses.build(planets)
  for name, address in pairs(table_) do
    local planet = data.raw.planet[name]
    data:extend({{
      type = "virtual-signal",
      name = Addresses.origin_signal(name),
      localised_name = {"bte-sgn-glyph.origin", planet.localised_name or {"space-location-name." .. name}},
      icon = string.format("__bte-stargate-network__/graphics/glyphs/origin-%X.png", address.origin),
      icon_size = 64,
      subgroup = "bte-sgn-origins",
      order = planet.order or name
    }})
    address.origin_signal = Addresses.origin_signal(name)
  end
  data:extend({{type = "mod-data", name = "bte-sgn-addresses", data = {planets = table_}}})
end

-- The iris's fitting site (prototypes/iris.lua): one filtered slot per stack of each material, once
-- every mod has had its say on stack sizes. scripts/gate.lua sets the filters from first_slot and slots.
do
  local bill = data.raw["mod-data"]["bte-sgn-iris"].data
  local slot = 1
  for _, requirement in ipairs(bill.requirements) do
    local stack = data.raw.item[requirement.name] and data.raw.item[requirement.name].stack_size or 50
    requirement.first_slot = slot
    requirement.slots = math.ceil(requirement.amount / stack)
    slot = slot + requirement.slots
  end
  data.raw.container["bte-sgn-iris-site"].inventory_size = slot - 1
end

-- A hidden belt run and linked belt for every belt tier, the gate's belt slots.
require("prototypes.belts")
