-- Belts through the gate (PLAN.md, "Belts Through the Gate"; docs/architecture.md, "Belts").
--
-- A gate has six belt slots, one tile each, across the six tiles its two rail lanes would take; the
-- rails of its station mode take some of them. A player's belt on the tile just outside a free slot,
-- at the gate's front edge, sets it up: pointing into the gate, the slot sends; leading away, it
-- receives. The gate then lays a hidden belt run of that belt's tier from its edge to the veil, ending
-- in a hidden linked belt (prototypes/belts.lua). While a connection is open and both irises are
-- fully open, each sending slot of the dialing gate is linked to the receiving slot at the same place
-- on the far gate, across surfaces; otherwise the belts back up.
--
-- record.belts[slot] = {send = true or false, tier = the player's belt tier, run = {entities, edge
-- first}, link = the linked belt, fx = the gate conveyor drawn over the gate's floor (its light and frost
-- included), lights = its light, frost = its frost, frozen = whether the frost shows, belt = the player's belt that set it up,
-- direction = that belt's direction then}. storage.belt_gates lists the gates with a
-- slot, for the sync and the upkeep.
local Gate = require("scripts.gate")

local Belts = {}

local RUN = "bte-sgn-belt-run-"
local LINK = "bte-sgn-belt-link-"
-- Slot centres, in tiles east of the gate's centre.
Belts.SLOTS = {-2.5, -1.5, -0.5, 0.5, 1.5, 2.5}
-- Slots the rails of each station mode cover: one lane in the middle, or two lanes 2 tiles out.
local BLOCKED = {
  single = {[3] = true, [4] = true},
  right = {[1] = true, [2] = true, [5] = true, [6] = true},
  left = {[1] = true, [2] = true, [5] = true, [6] = true}
}
-- The building's centre is one tile south-east of its position (prototypes/entities.lua).
local CENTER = 1
-- The run's tiles, south of the gate's centre: the linked belt just behind the line where the ring's
-- opening meets the deck (2.5), the belts from there to the gate's south edge (3.5 to 6.5), and the
-- player's belt just outside it (7.5). The ring is sunk into the deck, so its opening meets it on one
-- straight line, DECK_LINE tiles south of the centre on screen (tools/sprites/lib/stargate-parts.js,
-- SUNK). Every belt is drawn up to that line, its top tile stretched to reach it. A linked belt hands
-- items over at its tile's centre, so they vanish (and come out) 0.35 tiles behind the line, under the
-- veil or the iris; on the tile before it, they stopped 0.65 tiles short and left belt bare.
local LINK_Y, TOP_Y, EDGE_Y, OUTSIDE_Y = 2.5, 3.5, 6.5, 7.5
local DECK_LINE = 2.85
-- The conveyor and its edge strips are drawn a tile further in than the run, into the ring's opening,
-- as the station track runs on into the ring (marked on game screenshots): from DRAWN_FROM, its top tile
-- stretched to DRAWN_LINE, past where the items vanish under the veil or the iris.
local DRAWN_FROM, DRAWN_LINE = TOP_Y - 1, DECK_LINE - 1
local NORTH, SOUTH = defines.direction.north, defines.direction.south
-- Splitters are two tiles wide, so only the one-tile belts serve a slot.
local BELT_TYPES = {"transport-belt", "underground-belt", "lane-splitter"}

local function gates()
  storage.belt_gates = storage.belt_gates or {}
  return storage.belt_gates
end

-- The player's belt tier that best matches `belt`'s speed, among those with a slot prototype: a
-- transport belt is its own tier; an underground belt or splitter takes the belt of its speed.
local function tier_of(belt)
  local name = belt.name
  if belt.type == "transport-belt" and prototypes.entity[RUN .. name] then
    return name
  end
  local speed, best, best_gap = belt.prototype.belt_speed, nil, math.huge
  for tier in pairs(prototypes.get_entity_filtered({{filter = "type", type = "transport-belt"}})) do
    if tier:sub(1, #RUN) == RUN then
      local gap = math.abs(prototypes.entity[tier].belt_speed - speed)
      if gap < best_gap then
        best, best_gap = tier:sub(#RUN + 1), gap
      end
    end
  end
  return best
end

-- Whether items on `belt` move north (into a gate whose front faces south) or south (out of it), or
-- neither. An underground belt's direction is its items' direction at both ends, but only its exit
-- can feed a sending slot and only its entrance can take from a receiving one.
local function flow(belt)
  local way = belt.direction == NORTH and "north" or belt.direction == SOUTH and "south" or nil
  if way and belt.type == "underground-belt" then
    local wanted = way == "north" and "output" or "input"
    if belt.belt_to_ground_type ~= wanted then
      return nil
    end
  end
  return way
end

-- Beside the gate's front corner, clear of the kawoosh's zone: where a cleared slot's items go.
local function spill_position(record, slot)
  local cx, cy = (record.entity.valid and record.entity.position.x or 0) + CENTER, (record.entity.valid and record.entity.position.y or 0) + CENTER
  return {cx + (Belts.SLOTS[slot] < 0 and -8 or 8), cy + 6.5}
end

local function centre(record)
  local position = record.entity.position
  return position.x + CENTER, position.y + CENTER
end

-- The studded edge strips (prototypes/belts.lua, bte-sgn-belt-edge) on both sides of every slot in use,
-- one on each tile down to the gate's edge, so two slots side by side share the strip between them, and
-- their studs' light, out while the gate is frozen. record.belt_edges = {strips, lights}; redrawn
-- whenever a slot is laid or cleared.
local function draw_edges(record)
  local edges = record.belt_edges
  if edges then
    for _, list in pairs(edges) do
      for _, object in pairs(list) do
        if object.valid then object.destroy() end
      end
    end
    record.belt_edges = nil
  end
  if not (record.belts and next(record.belts) and record.entity.valid) then
    return
  end
  local cx, cy = centre(record)
  local xs = {}
  for slot in pairs(record.belts) do
    xs[Belts.SLOTS[slot] - 0.5] = true
    xs[Belts.SLOTS[slot] + 0.5] = true
  end
  local surface = record.entity.surface
  local frozen = record.frozen == true
  edges = {strips = {}, lights = {}}
  for dx in pairs(xs) do
    for y = DRAWN_FROM, EDGE_Y do
      local top = y == DRAWN_FROM and (y + 0.5 - DRAWN_LINE) or 1
      local target = {cx + dx, cy + y + 0.5 - top / 2}
      edges.strips[#edges.strips + 1] = rendering.draw_sprite({sprite = "bte-sgn-belt-edge", target = target, surface = surface,
        render_layer = "floor-mechanics", y_scale = top})
      edges.lights[#edges.lights + 1] = rendering.draw_sprite({sprite = "bte-sgn-belt-edge-light", target = target,
        surface = surface, render_layer = "floor-mechanics", y_scale = top, visible = not frozen})
    end
  end
  record.belt_edges = edges
end

-- Spills what is on a run's belts beside the gate's edge, so nothing is lost with it.
local function clear(record, slot)
  local entry = record.belts and record.belts[slot]
  if not entry then
    return
  end
  for _, object in pairs(entry.fx or {}) do
    if object.valid then
      object.destroy()
    end
  end
  for _, entity in pairs(entry.run) do
    if entity.valid then
      local surface = entity.surface
      local position = record.entity.valid and spill_position(record, slot) or entity.position
      -- Whole stacks, so spoilage and item data go with them.
      for line = 1, entity.get_max_transport_line_index() do
        for _, item in pairs(entity.get_transport_line(line).get_detailed_contents()) do
          surface.spill_item_stack({position = position, stack = item.stack, enable_looted = false, allow_belts = false})
        end
      end
      entity.destroy()
    end
  end
  record.belts[slot] = nil
  if not next(record.belts) then
    record.belts = nil
    if record.entity.valid then
      gates()[record.entity.unit_number] = nil
    end
  end
  draw_edges(record)
end

-- Lays slot's run for a sending or receiving belt of `tier`, replacing any it had.
local function lay(record, slot, send, tier, belt)
  local entry = record.belts and record.belts[slot]
  if entry and entry.send == send and entry.tier == tier and entry.link and entry.link.valid then
    entry.belt, entry.direction = belt, belt.direction
    return entry
  end
  clear(record, slot)
  local cx, cy = centre(record)
  local x = cx + Belts.SLOTS[slot]
  local surface, force = record.entity.surface, record.entity.force
  local direction = send and NORTH or SOUTH
  local run = {}
  for y = EDGE_Y, TOP_Y, -1 do
    run[#run + 1] = surface.create_entity({name = RUN .. tier, position = {x, cy + y}, direction = direction, force = force,
      create_build_effect_smoke = false})
  end
  -- The type at creation: set afterwards, "output" turns the belt round (docs/dev/factorio-runtime.md).
  local link = surface.create_entity({name = LINK .. tier, position = {x, cy + LINK_Y}, direction = direction,
    force = force, type = send and "input" or "output", create_build_effect_smoke = false})
  run[#run + 1] = link
  if not link then
    for _, entity in pairs(run) do
      entity.destroy()
    end
    return nil
  end
  for _, entity in pairs(run) do
    entity.destructible = false
  end
  -- The gate conveyor over the gate's floor (prototypes/belts.lua), one tile at a time, keeping pace
  -- with the items: its frames move it a tile, played at belt_speed * frames a tick. A receiving slot
  -- draws it turned half round, running south with its chevrons pointing south. Its light goes out
  -- and the frost shows while the gate is frozen (Belts.maintain).
  local fx, frost, lights = {}, {}, {}
  local way = send and "north" or "south"
  local frozen = record.frozen == true
  local conveyor = prototypes.mod_data["bte-sgn-belt-conveyor"].data
  local pace = prototypes.entity[tier].belt_speed * conveyor.frames
  -- Frames counted from game tick 0, as the game counts a belt's, so the chevrons stay in line with the
  -- feeding belt's arrows (prototypes/belts.lua, offsets).
  local offset = conveyor.offsets[way][tier] or 0
  local orientation = send and 0 or 0.5
  local frost_sprite = "bte-sgn-belt-frozen-" .. way
  local has_frost = helpers.is_valid_sprite_path(frost_sprite)
  for y = DRAWN_FROM, EDGE_Y do
    local top = y == DRAWN_FROM and (y + 0.5 - DRAWN_LINE) or 1
    local target = {x, cy + y + 0.5 - top / 2}
    fx[#fx + 1] = rendering.draw_animation({animation = "bte-sgn-belt-conveyor", target = target, surface = surface,
      render_layer = "floor-mechanics", animation_speed = pace, animation_offset = offset, orientation = orientation, y_scale = top})
    lights[#lights + 1] = rendering.draw_animation({animation = "bte-sgn-belt-conveyor-light", target = target, surface = surface,
      render_layer = "floor-mechanics", animation_speed = pace, animation_offset = offset, orientation = orientation, y_scale = top,
      visible = not frozen})
    if has_frost then
      frost[#frost + 1] = rendering.draw_sprite({sprite = frost_sprite, target = target, surface = surface,
        render_layer = "floor-mechanics", y_scale = top, visible = frozen})
    end
  end
  for _, list in pairs({lights, frost}) do
    for _, object in pairs(list) do
      fx[#fx + 1] = object
    end
  end
  record.belts = record.belts or {}
  entry = {send = send, tier = tier, run = run, link = link, fx = fx, frost = frost, lights = lights, frozen = frozen,
    belt = belt, direction = belt.direction}
  record.belts[slot] = entry
  gates()[record.entity.unit_number] = true
  draw_edges(record)
  return entry
end

-- The gate record and slot whose outside tile `belt` stands on, if any.
local function slot_at(belt)
  local position = belt.position
  for _, gate in pairs(belt.surface.find_entities_filtered({name = "bte-sgn-gate",
      area = {{position.x - 4, position.y - OUTSIDE_Y - 2}, {position.x + 4, position.y - OUTSIDE_Y + 1}}})) do
    local record = Gate.get(gate.unit_number)
    local cx, cy = centre({entity = gate})
    if record and math.abs(position.y - (cy + OUTSIDE_Y)) < 0.1 then
      for slot, dx in ipairs(Belts.SLOTS) do
        if math.abs(position.x - (cx + dx)) < 0.1 then
          return record, slot
        end
      end
    end
  end
end

-- Sets slot up from the player's belt on its outside tile, if one is there and the slot is free. With
-- none, a slot whose belt waits as a ghost (the kawoosh destroyed it) stays as it was for the robots;
-- otherwise it is cleared.
local function read(record, slot, gone)
  if BLOCKED[record.railway or ""] and BLOCKED[record.railway][slot] then
    clear(record, slot)
    return
  end
  local cx, cy = centre(record)
  local surface = record.entity.surface
  local tile = {cx + Belts.SLOTS[slot], cy + OUTSIDE_Y}
  for _, belt in pairs(surface.find_entities_filtered({type = BELT_TYPES, position = tile})) do
    if belt ~= gone and belt.valid then
      local way = flow(belt)
      local tier = way and tier_of(belt)
      if tier then
        lay(record, slot, way == "north", tier, belt)
        return
      end
    end
  end
  if record.belts and record.belts[slot] and not gone
      and surface.count_entities_filtered({ghost_type = BELT_TYPES, position = tile}) > 0 then
    return
  end
  clear(record, slot)
end

-- A belt, underground belt, or lane splitter built or rotated anywhere: sets up the slot it serves.
function Belts.built(entity)
  if not next(storage.gates or {}) then
    return
  end
  local record, slot = slot_at(entity)
  if record then
    read(record, slot)
  end
end

-- One mined: its slot is cleared, unless another belt serves it. One destroyed, by the kawoosh or
-- anything else, is not sent here: Belts.maintain finds it gone, and keeps the slot while its ghost
-- waits.
function Belts.removed(entity, mined)
  if not mined then
    return
  end
  if not next(storage.gates or {}) then
    return
  end
  local record, slot = slot_at(entity)
  if record then
    clear(record, slot)
    read(record, slot, entity)
  end
end

-- The gate going: its runs go with it, what is on them spilled.
function Belts.gate_removed(id, record)
  if record.belts then
    for slot in pairs(record.belts) do
      clear(record, slot)
    end
  end
  gates()[id] = nil
end

-- Re-reads every slot of a gate: when it is built, after its station mode changes
-- (Railway.on_mode_changed), and after a configuration change (a belt tier gone takes its runs).
function Belts.refresh(record)
  if not (record and record.entity.valid) then
    return
  end
  for slot = 1, #Belts.SLOTS do
    local entry = record.belts and record.belts[slot]
    if entry then
      for _, entity in pairs(entry.run) do
        if not entity.valid then
          clear(record, slot)
          break
        end
      end
    end
    read(record, slot)
  end
end

function Belts.rebuild()
  for _, record in pairs(storage.gates or {}) do
    Belts.refresh(record)
  end
end

-- Every 30 ticks: re-reads each slot whose player's belt is gone (destroyed, its ghost removed or
-- never left) or faces another way (flipped, or turned by a script or with its underground pair,
-- which raise no rotation event), and lays again one whose run or picture another script destroyed.
-- Shows each slot's frost while its gate is frozen, and hides it once the gate is warm.
function Belts.maintain()
  local ids = {}
  for id in pairs(gates()) do
    ids[#ids + 1] = id
  end
  for _, id in ipairs(ids) do
    local record = Gate.get(id)
    if record and record.entity.valid then
      for slot = 1, #Belts.SLOTS do
        local entry = record.belts and record.belts[slot]
        if entry then
          local broken = false
          for _, part in pairs(entry.run) do
            broken = broken or not part.valid
          end
          for _, object in pairs(entry.fx or {}) do
            broken = broken or not object.valid
          end
          for _, list in pairs(record.belt_edges or {}) do
            for _, object in pairs(list) do
              broken = broken or not object.valid
            end
          end
          if broken then
            clear(record, slot)
            read(record, slot)
          elseif not (entry.belt and entry.belt.valid and entry.belt.direction == entry.direction) then
            read(record, slot)
          end
          -- Frost shows on the slot's belt while the gate is frozen, also while its belt waits as a
          -- ghost (read() keeps the entry then).
          entry = record.belts and record.belts[slot]
          if entry and (record.frozen == true) ~= entry.frozen then
            entry.frozen = record.frozen == true
            for _, object in pairs(entry.frost or {}) do
              if object.valid then object.visible = entry.frozen end
            end
            for _, object in pairs(entry.lights or {}) do
              if object.valid then object.visible = not entry.frozen end
            end
            for _, object in pairs(record.belt_edges and record.belt_edges.lights or {}) do
              if object.valid then object.visible = not entry.frozen end
            end
          end
        end
      end
    end
  end
end

-- Links each open dialing gate's sending slots to its partner's receiving slots, each to the mirrored
-- slot (slot 1 to slot 6), and unlinks them
-- when the connection closes or an iris is not fully open (every Gate.TRANSFER_TICKS).
function Belts.sync()
  for id in pairs(gates()) do
    local record = Gate.get(id)
    if not (record and record.entity.valid and record.belts) then
      gates()[id] = nil
    else
      local partner = record.belts and record.open and not record.receiving and Gate.partner(record)
      local through = partner and partner.entity.valid and Gate.iris_open(record) and Gate.iris_open(partner)
      for slot, entry in pairs(record.belts or {}) do
        if entry.send and entry.link.valid then
          -- The mirrored slot, as someone walking through sees it: what goes in on the west comes out on
          -- the east. A linked belt keeps each lane relative to its direction, so the lanes swap too.
          local far = through and partner.belts and partner.belts[#Belts.SLOTS + 1 - slot]
          local target = far and not far.send and far.link.valid and far.link or nil
          local current = entry.link.linked_belt_neighbour
          if target and current ~= target then
            entry.link.connect_linked_belts(target)
          elseif not target and current then
            entry.link.disconnect_linked_belts()
          end
        end
      end
    end
  end
end

-- Whether slot carries a belt, and which way: "send", "receive", or nil, its tier, and whether it is
-- linked (for the tests).
function Belts.slot(record, slot)
  local entry = record.belts and record.belts[slot]
  return entry and (entry.send and "send" or "receive"), entry and entry.tier,
    entry and entry.link.valid and entry.link.linked_belt_neighbour ~= nil
end

Belts.BELT_TYPES = BELT_TYPES
return Belts
