-- The 38-minute limit (PLAN.md, "Wormhole Rules"; scripts/gate.lua): a connection open longer
-- explodes its dialing gate, with a blast larger than a nuclear reactor's. Also the gate's circuit
-- outputs: the time its connection has been open, through a hidden constant combinator wired to it.

-- The blast: the atomic rocket's (a reactor meltdown is one), with every radius half as large again
-- and twice the shrapnel.
local overload = table.deepcopy(data.raw.projectile["atomic-rocket"])
overload.name = "bte-sgn-overload"
local function grow(action)
  if type(action) ~= "table" then
    return
  end
  if type(action.radius) == "number" then
    action.radius = action.radius * 1.5
  end
  if type(action.repeat_count) == "number" and action.repeat_count > 1 then
    action.repeat_count = action.repeat_count * 2
  end
  for _, value in pairs(action) do
    grow(value)
  end
end
grow(overload.action)

-- The hidden output: no picture, no collision, never selected, mined, or blueprinted.
local output = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
output.name = "bte-sgn-output"
output.flags = {"not-on-map", "not-blueprintable", "not-deconstructable", "placeable-off-grid", "hide-alt-info", "not-upgradable"}
output.hidden = true
output.minable = nil
output.selectable_in_game = false
output.collision_mask = {layers = {}}
output.collision_box = nil
output.selection_box = nil
-- Pictures are required, so they are blank; the wire points stay (also required), and the wires to
-- the gate are script wires the player never sees drawn.
local blank = {filename = "__core__/graphics/empty.png", size = 1}
output.sprites = blank
output.activity_led_sprites = blank
output.activity_led_light = nil
output.draw_circuit_wires = false
output.corpse = nil
output.dying_explosion = nil
output.fast_replaceable_group = nil
output.next_upgrade = nil

-- A critical gate's heat (graphics/overload/generate.py): an additive glow on the ring, cut at the
-- deck, which scripts/gate.lua tints and pulses through the 2 minutes before the blast.
local heat = {
  type = "sprite",
  name = "bte-sgn-heat-glow",
  filename = "__bte-stargate-network__/graphics/overload/heat-glow.png",
  width = 384,
  height = 352,
  -- Its centre on the ring's: 5.6 tiles below the top of a 11-tile sheet.
  shift = {0, 5.5 - 5.6},
  blend_mode = "additive",
  draw_as_glow = true,
  priority = "medium"
}

data:extend({
  overload,
  output,
  heat,
  {
    type = "virtual-signal",
    name = "bte-sgn-open-ticks",
    -- Glyph 27 (sequence, count) tinted cyan, so it never looks like the glyph signal itself.
    icons = {{icon = "__bte-stargate-network__/graphics/glyphs/glyph-27.png", icon_size = 64, tint = {r = 0.45, g = 0.95, b = 1}}},
    subgroup = "bte-sgn-origins",
    order = "zz[open-ticks]"
  }
})

-- The gate's state on its circuit output (scripts/gate.lua, write_outputs), so players can automate
-- around the dial and the kawoosh. Each is a glyph tinted its own colour: the glyph's keyword fits.
for _, state in pairs({
  {name = "kawoosh-ticks", glyph = 23, tint = {r = 1, g = 0.45, b = 0.3}},  -- surge
  {name = "chevrons", glyph = 17, tint = {r = 1, g = 0.75, b = 0.25}},      -- node
  {name = "dialing", glyph = 14, tint = {r = 1, g = 0.95, b = 0.4}},        -- path
  {name = "connected", glyph = 22, tint = {r = 0.5, g = 1, b = 0.5}},       -- pair
  {name = "receiving", glyph = 15, tint = {r = 0.8, g = 0.6, b = 1}},       -- receive
  {name = "train-passing", glyph = 12, tint = {r = 0.4, g = 0.7, b = 1}},   -- flow
  {name = "critical-ticks", glyph = 6, tint = {r = 1, g = 0.3, b = 0.15}},  -- radiate
}) do
  data:extend({{
    type = "virtual-signal",
    name = "bte-sgn-" .. state.name,
    icons = {{icon = string.format("__bte-stargate-network__/graphics/glyphs/glyph-%02d.png", state.glyph), icon_size = 64, tint = state.tint}},
    subgroup = "bte-sgn-origins",
    order = "zz[state-" .. state.name .. "]"
  }})
end
