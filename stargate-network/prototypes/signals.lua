-- The Fulgoran glyphs as virtual signals, for showing addresses and for dialing by circuit
-- (PLAN.md, "Dialing"). The 32 coordinate glyphs are fixed here. Each planet's point-of-origin
-- signal is added in data-final-fixes.lua, once every mod's planets exist.
local glyphs = require("prototypes.glyphs")

data:extend({
  {type = "item-subgroup", name = "bte-sgn-glyphs", group = "signals", order = "z[bte-sgn]-a[glyphs]"},
  {type = "item-subgroup", name = "bte-sgn-origins", group = "signals", order = "z[bte-sgn]-b[origins]"}
})

for n, glyph in ipairs(glyphs.coordinates) do
  local number = string.format("%02d", n)
  data:extend({{
    type = "virtual-signal",
    name = "bte-sgn-glyph-" .. number,
    localised_name = {"bte-sgn-glyph.name", number, {"bte-sgn-glyph-keyword." .. glyph.keyword}},
    icon = "__bte-stargate-network__/graphics/glyphs/glyph-" .. number .. ".png",
    icon_size = 64,
    subgroup = "bte-sgn-glyphs",
    order = number
  }})
end

-- One chevron's light (scripts/gate.lua), drawn over its tip as each chevron encodes.
data:extend({{
  type = "sprite",
  name = "bte-sgn-chevron-glow",
  filename = "__bte-stargate-network__/graphics/chevrons/chevron-glow.png",
  size = 64,
  blend_mode = "additive",
  draw_as_glow = true
}})
