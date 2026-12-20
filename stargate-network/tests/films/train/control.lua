-- A train from Nauvis to Vulcanus, both gates in right-hand running: it leaves Nauvis on the east lane
-- and comes out of Vulcanus on its west lane, the mirror image, as everything does (scripts/railway.lua
-- LAYOUTS). Both gates close their irises for the dial, so the train waits at the entry signal unharmed,
-- and open them once the kawoosh is over.
local S = require("base")
local DIAL, FROM, TO, STEP = 7 * 150, 90, 690, 3
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local n, v = S.floor(game.surfaces.nauvis, 30, 40), S.floor(game.planets.vulcanus.create_surface(), 30, 70)
    storage.n = n.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    storage.v = v.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    S.power(n, -10, -8)
    S.test("set_station", storage.n.unit_number, "right")
    S.test("set_station", storage.v.unit_number, "right")
    -- Nauvis's departure lane (east, x 3) and Vulcanus's arrival lane (west, x -1).
    for y = 9, 99, 2 do
      n.create_entity({name = "straight-rail", position = {3, y}, direction = defines.direction.north, force = "player"})
      v.create_entity({name = "straight-rail", position = {-1, y}, direction = defines.direction.north, force = "player"})
    end
    v.create_entity({name = "train-stop", position = {-3, 61}, direction = defines.direction.south, force = "player"}).backer_name = "far"
    for _, g in pairs({storage.n, storage.v}) do
      S.test("fit_iris", g.unit_number)
      S.test("set_iris", g.unit_number, true)
    end
    local station = S.test("station", storage.n.unit_number).backer_name
    local loco = n.create_entity({name = "locomotive", position = {3, 14}, direction = defines.direction.north, force = "player"})
    loco.insert({name = "nuclear-fuel", count = 2})
    for i = 1, 2 do
      local wagon = n.create_entity({name = "cargo-wagon", position = {3, 14 + 7 * i}, direction = defines.direction.north, force = "player"})
      wagon.insert({name = "iron-plate", count = 1000})
    end
    local schedule = loco.train.get_schedule()
    schedule.add_record({station = station, wait_conditions = {}})
    schedule.add_record({station = "far", wait_conditions = {{type = "time", ticks = 6000}}})
    schedule.go_to_station(1)
    loco.train.manual_mode = false
  end
  if t == 140 then
    S.charge(storage.n); S.charge(storage.v)
    S.test("set_target", storage.n.unit_number, "vulcanus")
  end
  -- The lock: the first tick the connection is there.
  local state = storage.n and S.test("state", storage.n.unit_number)
  if state and state.partner and not storage.lock then storage.lock = t end
  local lock = storage.lock
  if lock and t == lock + 1 then
    for _, g in pairs({storage.n, storage.v}) do S.test("set_iris", g.unit_number, false) end
  end
  S.film(t, lock, FROM, TO, STEP, function(frame)
    -- Both lanes in the picture: x -3 to 5.
    S.shot(storage.n.surface, string.format("n-%04d.png", frame), {1, 13}, {512, 1088})
    S.shot(storage.v.surface, string.format("v-%04d.png", frame), {1, 13}, {512, 1088})
  end)
  if lock and t == lock + TO + 1 then
    log("SCENE_DONE locomotives on Vulcanus " .. storage.v.surface.count_entities_filtered({type = "locomotive"}))
  end
end)
