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

-- The belt's picture running north (sending) or south (receiving), as an animation the gate draws over
-- its own floor on each slot in use (scripts/belts.lua): the hidden runs lie under the floor, which
-- hides belts but not the items on them. Read from the belt's sheet: one row (or line_length block)
-- of frame_count frames per direction, in the order of the animation set's direction indices.
local function belt_animation(belt, way)
  local set = belt.belt_animation_set and belt.belt_animation_set.animation_set
  if not (set and set.filename and (set.size or set.width)) then
    return nil
  end
  local width, height = set.width or set.size, set.height or set.size
  if type(set.size) == "table" then
    width, height = set.size[1], set.size[2]
  end
  local index = belt.belt_animation_set[way .. "_index"] or (way == "north" and 3 or 4)
  local line_length = set.line_length or set.frame_count
  local rows = math.ceil(set.frame_count / line_length)
  return {
    type = "animation",
    name = "bte-sgn-belt-" .. way .. "-" .. belt.name,
    filename = set.filename,
    width = width,
    height = height,
    scale = set.scale,
    frame_count = set.frame_count,
    line_length = line_length,
    y = (index - 1) * rows * height,
    priority = "extra-high"
  }
end

-- The belt's frost on Aquilo (Space Age's belt_animation_set.frozen_patch, one cell per direction in the
-- animation set's direction order), drawn over each tile of a slot while its gate is frozen: the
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
    name = "bte-sgn-belt-frozen-" .. way .. "-" .. belt.name,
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
  for _, way in pairs({"north", "south"}) do
    new[#new + 1] = belt_animation(belt, way)
    new[#new + 1] = belt_frost(belt, way)
  end
end
data:extend(new)
