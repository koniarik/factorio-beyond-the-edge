-- Heat on Aquilo: a frozen gate warmed through its four east heat ports from a hot heat source, until
-- it thaws and its ports glow. A timelapse, a frame every 15 ticks, on to 600 ticks after it thaws.
local S = require("base")
local STEP = 15
-- The gate's east ports, in tiles from its origin (prototypes/entities.lua, bte-sgn-heat-store).
local PORT_Y = {-3.5, -0.5, 2.5, 5.5}
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local a = S.floor(game.planets.aquilo.create_surface(), 30, 30)
    storage.a = a
    storage.gate = a.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    S.power(a, -10, -8)
  end
  local a, gate = storage.a, storage.gate
  -- Left frozen for a moment, then heat arrives: a pipe along the east side, past every east port.
  if t == 120 then
    local source = a.create_entity({name = "heat-interface", position = {9.5, -5.5}, force = "player"})
    source.set_heat_setting({temperature = 1000, mode = "at-least"})
    for y = -5.5, 6.5 do
      a.create_entity({name = "heat-pipe", position = {8.5, y}, force = "player"})
    end
  end
  local frozen = S.test("state", gate.unit_number).frozen
  if t > 120 and frozen == false and not storage.thawed_at then
    storage.thawed_at = t
    log("PROBE thawed at " .. t)
  end
  if t >= 60 and t % STEP == 0 and not (storage.thawed_at and t > storage.thawed_at + 600) then
    S.shot(a, string.format("n-%04d.png", (t - 60) / STEP), {2, 1}, {640, 576}, 0)
  end
  if storage.thawed_at and t == storage.thawed_at + 601 then log("SCENE_DONE") end
end)
