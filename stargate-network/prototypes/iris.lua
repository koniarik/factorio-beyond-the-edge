-- The iris (PLAN.md, "Iris and IDC"): a late, researched upgrade built at a gate. The gate window
-- places a fitting site (bte-sgn-iris-site) behind the gate; once its materials are delivered, the iris
-- is built over build_ticks and fitted for good (scripts/gate.lua). Closed, it blocks the gate's kawoosh
-- and destroys whatever arrives through it.
local site = table.deepcopy(data.raw.container["steel-chest"])
site.name = "bte-sgn-iris-site"
site.icons = {{icon = "__bte-stargate-network__/graphics/icons/iris.png", icon_size = 64}}
site.icon = nil
-- Mined, it returns what was delivered, and the gate window offers the build again.
site.minable = {mining_time = 1}
site.flags = {"placeable-neutral", "player-creation", "not-blueprintable", "not-upgradable", "no-copy-paste"}
site.placeable_by = nil
site.next_upgrade = nil
site.fast_replaceable_group = nil
-- One filtered slot per stack of each material; data-final-fixes.lua sets the size.
site.inventory_size = 1
site.inventory_type = "with_filters_and_bar"
site.quality_affects_inventory_size = false
site.max_health = 500
data:extend({
  site,
  {
    type = "mod-data",
    name = "bte-sgn-iris",
    -- The iris's bill of materials and build time (60 s); data-final-fixes.lua adds each one's slots.
    data = {
      build_ticks = 60 * 60,
      requirements = {
        {name = "tungsten-plate", amount = 200},
        {name = "holmium-plate", amount = 100},
        {name = "superconductor", amount = 50},
        {name = "quantum-processor", amount = 10}
      }
    }
  }
})

-- The iris's circuit signals: on the gate's input, Iris above 0 closes it; on its output, Iris closed
-- reads 1 while it is not fully open, and IDC carries the code the dialing gate sent.
for _, signal in pairs({
  {name = "iris", glyph = 9, tint = {r = 0.75, g = 0.75, b = 0.8}},          -- barrier
  {name = "iris-closed", glyph = 9, tint = {r = 1, g = 0.35, b = 0.35}},     -- barrier, red
  {name = "idc", glyph = 21, tint = {r = 0.55, g = 1, b = 0.85}},            -- meet
  -- Not the iris's: on the gate's input, Primary above 0 makes it the gate that receives its planet's
  -- incoming wormholes (scripts/gate.lua, Gate.primary).
  {name = "primary", glyph = 15, tint = {r = 1, g = 0.82, b = 0.3}},         -- receive, gold
}) do
  data:extend({{
    type = "virtual-signal",
    name = "bte-sgn-" .. signal.name,
    icons = {{icon = string.format("__bte-stargate-network__/graphics/glyphs/glyph-%02d.png", signal.glyph), icon_size = 64, tint = signal.tint}},
    subgroup = "bte-sgn-origins",
    order = "zz[iris-" .. signal.name .. "]"
  }})
end
