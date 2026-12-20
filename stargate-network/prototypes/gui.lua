-- The station-mode diagrams shown under the gate window's station drop-down (scripts/gui.lua),
-- drawn by graphics/gui/generate.py.
for _, mode in pairs({"single", "right", "left"}) do
  data:extend({{
    type = "sprite",
    name = "bte-sgn-station-" .. mode,
    filename = "__bte-stargate-network__/graphics/gui/station-" .. mode .. ".png",
    size = 112,
    flags = {"gui-icon"}
  }})
end

-- The gate on the map, closed and open (scripts/gate.lua), drawn from the inventory icon's model by
-- tools/sprites/models/sgn-map.js and sgn-map-open.js.
-- The file names are written out: they keep the names they had in Stargate 0.1, which differ from
-- the sprite names.
for name, file in pairs({["bte-sgn-map"] = "stargate-map", ["bte-sgn-map-open"] = "stargate-map-open"}) do
  data:extend({{
    type = "sprite",
    name = name,
    filename = "__bte-stargate-network__/graphics/map/" .. file .. ".png",
    size = 256
  }})
end
