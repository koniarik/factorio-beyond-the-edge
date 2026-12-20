-- A gate being built: the construction site filled in four deliveries, then the 60 s assembly
-- through its stages to the finished gate. A timelapse, a frame every 12 ticks.
local S = require("base")
local BILL = {{"tungsten-plate", 250}, {"holmium-plate", 300}, {"superconductor", 200}, {"supercapacitor", 200}}
local FROM, TO, STEP = 0, 3900, 12
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  local n = game.surfaces.nauvis
  if t == 1 then
    S.prepare()
    S.floor(n, 30, 30)
    storage.site = n.create_entity({name = "bte-sgn-construction-site", position = {0, 0}, force = "player", raise_built = true})
    storage.zero = 20
  end
  for i, item in ipairs(BILL) do
    if t == 40 + 40 * i and storage.site.valid then
      storage.site.insert({name = item[1], count = item[2]})
    end
  end
  S.film(t, storage.zero, FROM, TO, STEP, function(frame)
    S.shot(n, string.format("n-%04d.png", frame), {1, 1}, {576, 576}, 0)
  end)
  if t == storage.zero + TO + 1 then
    log("SCENE_DONE gates " .. n.count_entities_filtered({name = "bte-sgn-gate"}))
  end
end)
