-- Lightning on Fulgora at night: two strikes called beside the gate and on its front are drawn to its
-- top chevron (scripts/gate.lua, Gate.update_lightning; prototypes/lightning.lua), and each adds 1 GJ
-- to its bank. A frame every 2 ticks, in real time.
local S = require("base")
local STEP, FROM, TO = 2, 40, 190
local STRIKES = {[60] = {7.5, 4.5}, [140] = {-3, 6.5}}
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local a = S.floor(game.planets.fulgora.create_surface(), 30, 30)
    storage.a = a
    a.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
  end
  local a = storage.a
  if STRIKES[t] then
    a.execute_lightning({name = "lightning", position = STRIKES[t]})
  end
  if t >= FROM and t <= TO and (t - FROM) % STEP == 0 then
    S.shot(a, string.format("n-%04d.png", (t - FROM) / STEP), {1, -3}, {640, 800}, 0.5)
  end
  if t == TO + 1 then log("SCENE_DONE") end
end)
