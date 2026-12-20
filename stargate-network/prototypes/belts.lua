-- Belts through the gate (PLAN.md, "Belts Through the Gate"): for every belt tier, a hidden belt run
-- that the gate lays from its front edge to the veil, and a hidden linked belt at the veil end, which
-- the runtime links to the partner's while the connection is open (scripts/belts.lua). Required from
-- data-final-fixes.lua, so belt tiers that other mods add are covered too; a slot runs at the speed of
-- the player's belt that feeds it or that it feeds.
local RUN = "bte-sgn-belt-run-"
local LINK = "bte-sgn-belt-link-"
local FLAGS = {"placeable-neutral", "player-creation", "not-blueprintable", "not-deconstructable",
  "not-upgradable", "no-copy-paste", "not-in-kill-statistics", "not-on-map"}
local EMPTY = {filename = "__core__/graphics/empty.png", size = 1, priority = "extra-high"}

-- The parts of a copy that would let a player mine, place, replace, or upgrade it.
local function hide(prototype, name, belt)
  prototype.name = name
  prototype.localised_name = {"?", {"entity-name." .. belt.name}, belt.name}
  prototype.localised_description = nil
  prototype.flags = FLAGS
  prototype.minable = nil
  prototype.placeable_by = nil
  prototype.hidden = true
  prototype.hidden_in_factoriopedia = true
  prototype.selectable_in_game = false
  prototype.allow_copy_paste = false
  prototype.corpse = nil
  prototype.dying_explosion = nil
  prototype.fast_replaceable_group = nil
  prototype.next_upgrade = nil
  prototype.circuit_wire_max_distance = 0
  prototype.circuit_connector = nil
  -- Inside the gate's footprint no heat pipe reaches it: on Aquilo a heated copy would freeze (Space
  -- Age gives every belt 10 kW of heating).
  prototype.heating_energy = nil
  -- The collision mask stays the belt's: the game requires every belt type to collide with the others
  -- (prototype load error, 2.1.25). The gate places these inside its footprint by script, which does
  -- not check collisions.
  return prototype
end

local tiers = {}
for name, belt in pairs(data.raw["transport-belt"]) do
  if not belt.hidden and (belt.speed or 0) > 0 and name:sub(1, #RUN) ~= RUN then
    tiers[#tiers + 1] = belt
  end
end
table.sort(tiers, function(a, b) return a.name < b.name end)

-- The gate conveyor (tools/sprites/models/sgn-belt.js), drawn over the gate's floor on each tile of a
-- slot in use in place of the belt (scripts/belts.lua): the hidden runs lie under the floor, which
-- hides belts but not the items on them. One design for every tier: its FRAMES frames move it one tile,
-- and the script plays them at the slot's belt_speed * FRAMES frames a tick, so it keeps pace with the
-- items. Its chevrons' light is an animation of its own, so a frozen gate can put it out; the studded
-- edge strips beside it (models/sgn-belt-edge.js) likewise.
local CONVEYOR_FRAMES = 32
local belt_sprites = "__bte-stargate-network__/graphics/entity/belt/"
local glow = {blend_mode = "additive", draw_as_glow = true}
local function belt_sheet(name, options)
  return util.sprite_load(belt_sprites .. name, util.merge({{scale = 0.5, priority = "extra-high"}, options or {}}))
end
data:extend({
  {type = "animation", name = "bte-sgn-belt-conveyor",
    layers = {belt_sheet("gate-belt-main", {frame_count = CONVEYOR_FRAMES})}},
  {type = "animation", name = "bte-sgn-belt-conveyor-light",
    layers = {belt_sheet("gate-belt-glow-lights", util.merge({glow, {frame_count = CONVEYOR_FRAMES}}))}},
  {type = "sprite", name = "bte-sgn-belt-edge", layers = {belt_sheet("gate-belt-edge-main")}},
  {type = "sprite", name = "bte-sgn-belt-edge-light", layers = {belt_sheet("gate-belt-edge-glow-lights", glow)}},
  -- Each vanilla tier's arrows sit somewhere else in its tile, so the conveyor is drawn that many frames
  -- ahead, its chevrons' tips in line with the tips of the arrows of the belt feeding the slot (2 pixels a
  -- frame at 64 a tile). Measured from the belts' sheets in frame 0, in pixels down the tile: arrow tips at
  -- 30 (transport, every half tile), -2 (fast), -1 (express), and 47 (turbo) going north; 33, 65, 64, and
  -- 16 going south (tips down); the chevron's tip at 26, or 38 turned half round. Turbo going north, 21.5
  -- by those numbers, is one frame later: by eye in the browser mock-up it lagged its arrows by 3 pixels.
  -- Tiers from other mods start at 0.
  {type = "mod-data", name = "bte-sgn-belt-conveyor", data = {frames = CONVEYOR_FRAMES, offsets = {
    north = {["transport-belt"] = 30, ["fast-transport-belt"] = 14, ["express-transport-belt"] = 14, ["turbo-transport-belt"] = 23},
    south = {["transport-belt"] = 30, ["fast-transport-belt"] = 14, ["express-transport-belt"] = 13, ["turbo-transport-belt"] = 21},
  }}},
})

-- The conveyor's frost on Aquilo: the fast transport belt's (Space Age's belt_animation_set.frozen_patch,
-- one cell per direction in the animation set's direction order), one design for every tier as the
-- conveyor is, drawn over each tile of a slot while its gate is frozen: the
-- hidden runs never freeze themselves (hide(), heating_energy), and without it a frozen gate's slots
-- showed bare, moving belt (seen in game screenshots).
local function belt_frost(belt, way)
  local set = belt.belt_animation_set
  local patch = set and set.frozen_patch
  if not (patch and patch.filename and (patch.size or patch.width)) then
    return nil
  end
  local width, height = patch.width or patch.size, patch.height or patch.size
  if type(patch.size) == "table" then
    width, height = patch.size[1], patch.size[2]
  end
  -- Cell index - 1 in a sheet of line_length cells a row (Space Age's: one a row).
  local index = set[way .. "_index"] or (way == "north" and 3 or 4)
  local line_length = patch.line_length or 1
  return {
    type = "sprite",
    name = "bte-sgn-belt-frozen-" .. way,
    filename = patch.filename,
    width = width,
    height = height,
    scale = patch.scale,
    shift = patch.shift,
    x = ((index - 1) % line_length) * width,
    y = math.floor((index - 1) / line_length) * height,
    priority = "extra-high"
  }
end

local base_link = data.raw["linked-belt"]["linked-belt"]
local new = {}
for _, belt in ipairs(tiers) do
  local run = hide(table.deepcopy(belt), RUN .. belt.name, belt)
  run.related_underground_belt = nil
  new[#new + 1] = run
  local link = hide(table.deepcopy(base_link), LINK .. belt.name, belt)
  link.speed = belt.speed
  link.belt_animation_set = table.deepcopy(belt.belt_animation_set)
  -- Under the veil: drawn as the belt itself, without the linked belt's hatch.
  link.structure = {direction_in = EMPTY, direction_out = EMPTY, direction_in_side_loading = EMPTY,
    direction_out_side_loading = EMPTY, back_patch = EMPTY, front_patch = EMPTY}
  link.allow_side_loading = false
  new[#new + 1] = link
end
local frost_source = data.raw["transport-belt"]["fast-transport-belt"]
if frost_source then
  for _, way in pairs({"north", "south"}) do
    new[#new + 1] = belt_frost(frost_source, way)
  end
end
data:extend(new)
