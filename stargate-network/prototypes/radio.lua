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
-- Each wire's shadow starts where the sun casts the point: a vanilla constant combinator's red terminal,
-- 17.5 pixels up, casts its shadow 15.5 pixels east and 11.5 south of it (base's combinator-pictures.lua),
-- so 0.886 and 0.657 of its height. The posts' points stand about 0.95 tiles up (their shadows had been
-- put on the ground under the post, and looked detached from it).
local function shadow(point)
  local height = -point[2]
  return {point[1] + 0.886 * height, point[2] + 0.657 * height}
end
local function points(red, green)
  local list = {}
  for i = 1, 4 do
    list[i] = {wire = {red = red, green = green}, shadow = {red = shadow(red), green = shadow(green)}}
  end
  return list
end
-- Each colour attaches at one fixed point of an entity, wherever its wire runs to. A vanilla
-- combinator's two terminals stand at its outer edges, so its wires seem to leave towards where they go.
-- The posts' points are therefore on the side facing out of the gate, at the coloured collar, where
-- players' wires come from: west on the gate's own unit, east on the radio (marked on game screenshots;
-- at the knob's centre a wire seemed to come out of the post's middle).
local WEST = points({-0.075, -0.97}, {-0.075, -0.93})
local EAST = points({0.075, -0.97}, {0.075, -0.93})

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
  radio_end("bte-sgn-gate-control", 17, {r = 1, g = 0.35, b = 0.3}, WEST),
  radio_end("bte-sgn-gate-status", 17, {r = 0.35, g = 0.9, b = 0.4}, WEST),
  radio_end("bte-sgn-radio-transmit", 32, {r = 1, g = 0.35, b = 0.3}, EAST),
  radio_end("bte-sgn-radio-receive", 32, {r = 0.35, g = 0.9, b = 0.4}, EAST),
})
