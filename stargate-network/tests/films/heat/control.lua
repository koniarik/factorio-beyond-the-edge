-- Heat on any planet: a gate on Nauvis at night, ringed by heat pipes, heated from cold to 1,000 °C
-- over 10 s, so its hoses and conduits glow and its address glyphs appear on the ring (from 350 °C;
-- scripts/gate.lua, show_glow). The pipes are held at the store's temperature, so both glow alike.
-- A frame every 10 ticks, then 2 s at full heat.
local S = require("base")
local STEP, FROM, RISE, HOLD = 10, 60, 600, 120
local COLD, HOT = 15, 1000
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local a = S.floor(game.surfaces.nauvis, 30, 30)
    storage.a = a
    storage.gate = a.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    -- One tile out from the gate's footprint (x -6 to 8, y -6 to 8), past all twelve ports.
    for x = -6.5, 8.5 do
      for _, y in pairs({-6.5, 8.5}) do a.create_entity({name = "heat-pipe", position = {x, y}, force = "player"}) end
    end
    for y = -5.5, 7.5 do
      for _, x in pairs({-6.5, 8.5}) do a.create_entity({name = "heat-pipe", position = {x, y}, force = "player"}) end
    end
    storage.source = a.create_entity({name = "heat-interface", position = {-7.5, -6.5}, force = "player"})
  end
  local a = storage.a
  local temperature = COLD + (HOT - COLD) * math.max(0, math.min(1, (t - FROM) / RISE))
  storage.source.set_heat_setting({temperature = temperature, mode = "exactly"})
  for _, pipe in pairs(a.find_entities_filtered({name = {"heat-pipe", "bte-sgn-heat-store"}})) do
    pipe.temperature = temperature
  end
  if t >= FROM and t % STEP == 0 and t <= FROM + RISE + HOLD then
    S.shot(a, string.format("n-%04d.png", (t - FROM) / STEP), {1, 1}, {640, 640}, 0.5)
  end
  if t == FROM + RISE + HOLD + 1 then log("SCENE_DONE") end
end)
