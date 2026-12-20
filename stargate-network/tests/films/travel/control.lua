-- An engineer walks and a car drives into the open Nauvis gate, and both come out at Vulcanus.
local S = require("base")
local FROM, TO, STEP = 120, 520, 3
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local n, v = S.floor(game.surfaces.nauvis, 30, 30), S.floor(game.planets.vulcanus.create_surface(), 30, 30)
    storage.n = n.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    storage.v = v.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    S.power(n, -10, -8)
  end
  if t == 140 then
    S.charge(storage.n); S.charge(storage.v)
    S.test("set_target", storage.n.unit_number, "vulcanus")
  end
  local state = storage.n and S.test("state", storage.n.unit_number)
  if state and state.partner and not storage.lock then storage.lock = t end
  local lock = storage.lock
  local n = game.surfaces.nauvis
  -- After the kawoosh (90 ticks) and the veil (120): the travellers set off.
  if lock and t == lock + 130 then
    storage.walker = n.create_entity({name = "character", position = {2.8, 11}, force = "player"})
    storage.car = n.create_entity({name = "car", position = {0, 15}, force = "player"})
    storage.car.orientation = 0
    storage.car.insert({name = "coal", count = 10})
  end
  if storage.walker and storage.walker.valid and storage.walker.surface == n then
    storage.walker.walking_state = {walking = true, direction = defines.direction.north}
  end
  -- Arrived, it walks on clear of the ring, as a player's engineer does.
  if storage.walker and storage.walker.valid and storage.walker.surface ~= n then
    storage.walked = (storage.walked or 0) + 1
    storage.walker.walking_state = {walking = storage.walked < 90, direction = defines.direction.south}
  end
  if storage.car and storage.car.valid and storage.car.surface == n then
    storage.car.speed = 0.12
  end
  S.film(t, lock, FROM, TO, STEP, function(frame)
    S.shot(storage.n.surface, string.format("n-%04d.png", frame), {1, 7}, {448, 768})
    S.shot(storage.v.surface, string.format("v-%04d.png", frame), {1, 7}, {448, 768})
  end)
  if lock and t == lock + TO + 1 then
    local v = storage.v.surface
    log("SCENE_DONE on Vulcanus: characters " .. v.count_entities_filtered({type = "character"}) .. ", cars " .. v.count_entities_filtered({type = "car"}))
  end
end)
