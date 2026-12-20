-- A connection held past its limit (shortened to 10 s): critical for 6 s, the ring glowing hotter,
-- then the dialing gate's blast. Filmed zoomed out, Nauvis only.
local S = require("base")
local FROM, TO, STEP = 400, 1260, 3
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local n, v = S.floor(game.surfaces.nauvis, 60, 50), S.floor(game.planets.vulcanus.create_surface(), 30, 30)
    storage.n = n.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    storage.v = v.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    S.power(n, -10, -8)
    -- For scale: a few buildings around the gate.
    for _, p in pairs({{-20, 10}, {22, 6}, {-16, -14}, {18, -16}}) do
      n.create_entity({name = "assembling-machine-2", position = p, force = "player"})
    end
  end
  if t == 140 then
    S.charge(storage.n); S.charge(storage.v)
    S.test("set_target", storage.n.unit_number, "vulcanus")
  end
  local state = storage.n.valid and S.test("state", storage.n.unit_number)
  if state and state.partner and not storage.lock then storage.lock = t end
  S.film(t, storage.lock, FROM, TO, STEP, function(frame)
    S.shot(game.surfaces.nauvis, string.format("n-%04d.png", frame), {1, 1}, {960, 720}, 0.42, 0.45)
  end)
  if storage.lock and t == storage.lock + TO + 1 then
    log("SCENE_DONE gate standing " .. tostring(storage.n.valid))
  end
end)
