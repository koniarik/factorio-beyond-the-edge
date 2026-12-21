-- A dial from a dialing console (prototype bte-sgn-dhd) beside the Nauvis gate: Vulcanus's address entered and the dome pressed. With a
-- dialing console the gate dials in 5.25 s instead of 17.5 s.
local S = require("base")
local FROM, TO, STEP = -30, 7 * 45 + 160, 3
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local n, v = S.floor(game.surfaces.nauvis, 30, 30), S.floor(game.planets.vulcanus.create_surface(), 30, 30)
    storage.n = n.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    storage.v = v.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    S.power(n, -10, -8)
    storage.dhd = n.create_entity({name = "bte-sgn-dhd", position = {-11, 6}, force = "player", raise_built = true})
  end
  if t == 140 then
    S.charge(storage.n); S.charge(storage.v)
  end
  if t == 200 then
    storage.press = t
    S.test("press_dome", storage.dhd.unit_number, S.test("address", "vulcanus").coordinates)
  end
  S.film(t, storage.press, FROM, TO, STEP, function(frame)
    S.shot(storage.n.surface, string.format("n-%04d.png", frame), {-3, 3}, {800, 640})
  end)
  if storage.press and t == storage.press + TO + 1 then
    log("SCENE_DONE open " .. tostring(S.test("state", storage.n.unit_number).open))
  end
end)
