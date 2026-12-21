-- The ring's turning inner track (PLAN.md, "Inner glyph ring"; tools/sprites/lib/sgn-track.js): its
-- recessed channel, 33 tiles carrying the 32 address glyphs and a point of origin, which the
-- script turns as the gate dials (scripts/ring.lua). The gate's own pictures leave the track out
-- (tools/sprites/models/sgn-gate.js), except the frozen ones, which show it at rest.
--
-- * bte-sgn-track and bte-sgn-track-top: the track below and above the ring's centre line, split as
--   the gate's body and its top companion (bte-sgn-top) are, so trains still pass under the arch.
--   Whatever stands in front of the track (the chevrons, the hoses) is cut out of it.
-- * bte-sgn-track-heat: its glyphs alone, glowing, drawn over the gate's heat glow (bte-sgn-gate-heat)
--   as that glow's glyphs were, untinted with a light copy, the script setting its strength.
-- Every gate's track carries the same glyphs, its last tile the same point of origin (Nauvis's).
--
-- The track's frames are a whole turn, TRACK_FRAMES of them, two a tile, anticlockwise as the frame
-- rises; frame 0 is the gate's rest, the origin's tile at the top under the top chevron. Mostly empty,
-- they are exported in pieces (tools/sprites/render.js pieceSheet): a sheet and an animation layer a
-- rectangle (stargate-<layer>-<n>.png).
local PATH = "__bte-stargate-network__/graphics/entity/stargate/stargate-"
local TRACK_TILES = 33
local TRACK_FRAMES = 2 * TRACK_TILES

-- An animation from a pieced sheet's metadata (graphics/entity/stargate/stargate-<sheet>.lua), with a
-- draw_as_light copy of each piece when `light` is set.
local function pieced(sheet, light)
  local meta = require(PATH .. sheet)
  assert(meta.frame_count == TRACK_FRAMES, sheet .. " has " .. meta.frame_count .. " frames, not " .. TRACK_FRAMES)
  local layers = {}
  for n, piece in ipairs(meta.pieces) do
    local layer = {filename = PATH .. sheet .. "-" .. n .. ".png", width = piece.width, height = piece.height,
      line_length = piece.line_length, frame_count = meta.frame_count, shift = piece.shift, scale = 0.5, priority = "medium"}
    layers[#layers + 1] = layer
    if light then
      layers[#layers + 1] = util.merge({layer, {draw_as_light = true}})
    end
  end
  return layers
end

data:extend({
  {type = "animation", name = "bte-sgn-track", layers = pieced("track")},
  {type = "animation", name = "bte-sgn-track-top", layers = pieced("track-top")},
  {type = "animation", name = "bte-sgn-track-heat", layers = pieced("track-heat", true)},
  {
    type = "mod-data",
    name = "bte-sgn-track",
    -- For scripts/ring.lua: the frames of a turn, the tiles, and the origin's tile (the last).
    data = {frames = TRACK_FRAMES, tiles = TRACK_TILES, origin_tile = TRACK_TILES - 1}
  }
})
