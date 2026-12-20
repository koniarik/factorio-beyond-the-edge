-- The gate's circuit units (stargate-network/PLAN.md, "Automation"; scripts/radio.lua), drawn in the
-- gate's own picture (tools/sprites/lib/sgn-radio.js), each with a red post at its back end and a green
-- post at its front end. The west unit is the gate's: Control (the gate's circuit input) and Status
-- (its outputs). The east unit is its radio: Transmit and Receive, which pass signals through an open
-- wormhole both ways. Each post is a constant combinator with no picture of its own, so the player can
-- wire it. None opens a window (scripts/radio.lua sets operable off), is minable, or appears in
-- blueprints; all go with the gate.
local blank = {filename = "__core__/graphics/empty.png", size = 1}
-- The wire points, on the cap of each post (tools/sprites/lib/sgn-radio.js), a tile above the floor as
-- the camera sees it. Both wire colours meet there.
local function points(red, green)
  local list = {}
  for i = 1, 4 do
    list[i] = {wire = {red = red, green = green}, shadow = {red = {red[1] + 0.7, 0.05}, green = {green[1] + 0.7, 0.05}}}
  end
  return list
end
local POINTS = points({-0.03, -0.97}, {0.03, -0.97})

local function radio_end(name, glyph, tint, wire_points)
  local entity = table.deepcopy(data.raw["constant-combinator"]["constant-combinator"])
  entity.name = name
  entity.icons = {{icon = string.format("__bte-stargate-network__/graphics/glyphs/glyph-%02d.png", glyph), icon_size = 64, tint = tint}}
  entity.icon = nil
  entity.flags = {"not-on-map", "not-blueprintable", "not-deconstructable", "placeable-off-grid", "not-upgradable",
    "not-rotatable", "hide-alt-info", "no-copy-paste"}
  entity.hidden = true
  entity.minable = nil
  entity.collision_mask = {layers = {}}
  entity.collision_box = {{-0.2, -0.2}, {0.2, 0.2}}
  -- Over the post as drawn, from just above the unit's lid to just above its cap: the post stands on
  -- the unit, so on screen it is drawn up to a tile above the entity's position.
  entity.selection_box = {{-0.3, -1.2}, {0.3, -0.4}}
  -- Above the gate, which a click on the terminal would otherwise select.
  entity.selection_priority = 60
  entity.sprites = blank
  entity.activity_led_sprites = blank
  entity.activity_led_light = nil
  entity.circuit_wire_connection_points = wire_points
  entity.corpse = nil
  entity.dying_explosion = nil
  entity.fast_replaceable_group = nil
  entity.next_upgrade = nil
  return entity
end

data:extend({
  -- Icons: glyph 32 (signal) for the radio, glyph 17 (node) for the gate's own, tinted red for the
  -- inputs and green for the outputs, as their posts' caps.
  radio_end("bte-sgn-gate-control", 17, {r = 1, g = 0.35, b = 0.3}, POINTS),
  radio_end("bte-sgn-gate-status", 17, {r = 0.35, g = 0.9, b = 0.4}, POINTS),
  radio_end("bte-sgn-radio-transmit", 32, {r = 1, g = 0.35, b = 0.3}, POINTS),
  radio_end("bte-sgn-radio-receive", 32, {r = 0.35, g = 0.9, b = 0.4}, POINTS),
})
