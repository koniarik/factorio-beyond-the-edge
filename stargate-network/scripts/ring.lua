-- The ring's turning inner track (PLAN.md, "Inner glyph ring"; prototypes/track.lua): drawn over the
-- gate's pictures, which leave it out, and turned as the gate dials, as a Milky Way gate's inner ring
-- turns. For each chevron it turns its glyph to the top, under the top chevron, in the first
-- MOVE_SHARE of that chevron's time, then holds while the chevron locks; it turns the other way for
-- each chevron, and its last glyph is the point of origin, the same on every gate. A dial that ends leaves it there,
-- at its rest (frame 0); a dial cancelled part way leaves it where it stopped.
--
-- Per gate record: record.ring = {frame (shown, 0 to FRAMES - 1), position (the track's place in
-- frames, unwrapped), plan (the dial being turned for, see plan())}, and record.ring_fx, its drawings
-- by name. The gate module calls
-- Ring.update from its display update and, while a gate dials, every tick (Gate.turn_rings: a DHD
-- chevron's move of up to 71 frames in 36 ticks jumped 9 frames at a 3-tick update), Ring.glow from
-- its heat glow, and Ring.destroy with its other drawings.
local Addresses = require("scripts.addresses")

local Ring = {}

local DATA
local function data()
  DATA = DATA or prototypes.mod_data["bte-sgn-track"].data
  return DATA
end

-- The share of a chevron's time the track turns; it holds through the rest, as the chevron locks.
local MOVE_SHARE = 0.8
-- A move shorter than this many frames goes a whole turn further, so every chevron's glyph is seen
-- arriving (the show's ring never just nudges).
local MIN_MOVE = 6

-- The track's frame that brings tile `tile` to the top: frame 0 has the origin's tile there, and the
-- frame rises as the track turns anticlockwise, two frames a tile.
local function frame_for(tile)
  local d = data()
  return math.floor(d.frames / d.tiles) * (d.origin_tile - tile) % d.frames
end

-- The glyph tiles of `planet`'s address, chevron by chevron: its six coordinates (glyph n is tile
-- n - 1), then the origin. A test link (no planet) turns through a fixed address.
local function tiles_of(planet)
  local address = planet and Addresses.of_planet(planet)
  local coordinates = address and address.coordinates or {1, 9, 17, 25, 5, 13}
  local tiles = {}
  for k, glyph in ipairs(coordinates) do
    tiles[k] = glyph - 1
  end
  tiles[#tiles + 1] = data().origin_tile
  return tiles
end

-- The moves of the dial that started at record.dial_start: for chevron k, from the track's place
-- (unwrapped, in frames) to its glyph's, the other way from the chevron before, starting from where
-- the track stood as the dial began.
local function plan(record, ring)
  local tiles = tiles_of(record.dial_planet)
  local frames = data().frames
  local moves, position = {}, ring.position
  for k, tile in ipairs(tiles) do
    local direction = k % 2 == 1 and 1 or -1
    local delta = direction * ((direction * (frame_for(tile) - position)) % frames)
    if math.abs(delta) < MIN_MOVE then
      delta = delta + direction * frames
    end
    moves[k] = {from = position, to = position + delta}
    position = position + delta
  end
  return {start = record.dial_start, length = record.dial_until - record.dial_start, moves = moves}
end

local function smooth(u)
  return u * u * (3 - 2 * u)
end

-- Where the track stands at `now` in the plan: chevron k's move runs over the first MOVE_SHARE of
-- the k-th of the dial's equal parts.
local function placed(p, now)
  local count = #p.moves
  local part = p.length / count
  local elapsed = math.max(0, now - p.start)
  local k = math.min(count, math.floor(elapsed / part) + 1)
  local u = math.min(1, (elapsed - (k - 1) * part) / (part * MOVE_SHARE))
  local move = p.moves[k]
  return move.from + (move.to - move.from) * smooth(u)
end

local function ring_of(record)
  local ring = record.ring
  if not ring then
    ring = {frame = 0, position = 0}
    record.ring = ring
  end
  return ring
end

local function destroy(fx, key)
  local object = fx[key]
  if object and object.valid then
    object.destroy()
  end
  fx[key] = nil
end

-- The glyph glow over the gate's heat glow (Gate's show_glow): bte-sgn-track-heat at the glow's
-- strength, or none when `level` is 0.
local function show_heat(record, ring, fx, level)
  if level <= 0.01 or record.frozen then
    destroy(fx, "heat")
    return
  end
  local tint = {r = level, g = level, b = level, a = level}
  local object = fx.heat
  if object and object.valid then
    object.animation_offset = ring.frame
    object.color = tint
  else
    fx.heat = rendering.draw_animation({animation = "bte-sgn-track-heat", target = {record.cx, record.cy}, surface = record.surface,
      render_layer = "elevated-higher-object", animation_speed = 0, animation_offset = ring.frame, tint = tint})
  end
end

-- The track's halves are drawn over the gate's body (floor-mechanics-under-corpse) and its top
-- companion (elevated-object). On the companions' own layers they were covered: "object" and
-- "elevated-object" are sorted by position, and the companions stand south of the ring's centre (seen
-- in graphics screenshots). The lower half stays below characters, vehicles, and trains ("object").
local LAYERS = {low = "lower-object", top = "elevated-higher-object"}

-- Draws the track at ring.frame, or, on a frozen gate, nothing: its frozen picture shows the track at
-- rest, frosted, so a gate that freezes returns its track there.
local function show(record, ring)
  local fx = record.ring_fx or {}
  record.ring_fx = fx
  if record.frozen then
    for key in pairs(fx) do
      destroy(fx, key)
    end
    ring.frame, ring.position, ring.plan = 0, 0, nil
    return
  end
  for key, animation in pairs({low = "bte-sgn-track", top = "bte-sgn-track-top"}) do
    local object = fx[key]
    if object and object.valid then
      object.animation_offset = ring.frame
    else
      fx[key] = rendering.draw_animation({animation = animation, target = {record.cx, record.cy}, surface = record.surface,
        render_layer = LAYERS[key], animation_speed = 0, animation_offset = ring.frame})
    end
  end
  if fx.heat then
    show_heat(record, ring, fx, record.ring_glow or 0)
  end
end

-- Brings the track to `now`: turning while the gate dials, still otherwise. Called with the gate's
-- centre known (record.cx, record.cy; Gate's geometry()).
function Ring.update(record, now)
  if not record.entity.valid then
    return
  end
  local ring = ring_of(record)
  if record.dial_until and record.dial_start and not record.frozen then
    if not (ring.plan and ring.plan.start == record.dial_start) then
      ring.plan = plan(record, ring)
    end
    ring.position = placed(ring.plan, now)
  elseif ring.plan then
    -- The dial is over: locked, at the origin; cancelled, where it stopped.
    if not record.dial_failure and record.partner then
      ring.position = ring.plan.moves[#ring.plan.moves].to
    end
    ring.plan = nil
    ring.position = ring.position % data().frames
  end
  local frames = data().frames
  local frame = math.floor(ring.position + 0.5) % frames
  local fx = record.ring_fx
  if frame == ring.frame and fx and fx.low and fx.low.valid and fx.top and fx.top.valid and not record.frozen then
    return
  end
  ring.frame = frame
  show(record, ring)
end

-- The glyphs' glow, at the strength of the gate's heat glow (0 to 1).
function Ring.glow(record, level)
  record.ring_glow = level
  if not record.entity.valid then
    return
  end
  local ring = ring_of(record)
  local fx = record.ring_fx or {}
  record.ring_fx = fx
  show_heat(record, ring, fx, level)
end

function Ring.destroy(record)
  for key in pairs(record.ring_fx or {}) do
    destroy(record.ring_fx, key)
  end
  record.ring_fx = nil
end

return Ring
