-- A single-track station gate with four belts beside its rail lane: Nauvis sends a train and four
-- belts of plates to Vulcanus through one connection. Both gates close their irises for the dial, so
-- the train waits at the entry signal and the belts stand unharmed, and open them once the kawoosh is
-- over.
local S = require("base")
local FROM, TO, STEP = 90, 690, 3
-- The belt slots that single track leaves free (scripts/belts.lua), and the rail lane's centre.
local BELT_X, RAIL_X = {-1.5, -0.5, 2.5, 3.5}, 1
local function belts(surface, direction, load)
  for _, x in pairs(BELT_X) do
    for y = 8.5, 40.5 do
      local belt = surface.create_entity({name = "fast-transport-belt", position = {x, y}, direction = direction,
        force = "player", raise_built = true})
      if load then
        for l = 1, 2 do
          belt.get_transport_line(l).insert_at_back({name = "iron-plate", count = 1})
          belt.get_transport_line(l).insert_at_back({name = "copper-plate", count = 1})
        end
      end
    end
  end
end
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local n, v = S.floor(game.surfaces.nauvis, 30, 50), S.floor(game.planets.vulcanus.create_surface(), 30, 70)
    storage.n = n.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    storage.v = v.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    S.power(n, -10, -8)
    S.test("set_station", storage.n.unit_number, "single")
    S.test("set_station", storage.v.unit_number, "single")
    for y = 9, 99, 2 do
      n.create_entity({name = "straight-rail", position = {RAIL_X, y}, direction = defines.direction.north, force = "player"})
      v.create_entity({name = "straight-rail", position = {RAIL_X, y}, direction = defines.direction.north, force = "player"})
    end
    v.create_entity({name = "train-stop", position = {RAIL_X - 2, 61}, direction = defines.direction.south, force = "player"}).backer_name = "far"
    belts(n, defines.direction.north, true)
    belts(v, defines.direction.south, false)
    for _, g in pairs({storage.n, storage.v}) do
      S.test("fit_iris", g.unit_number)
      S.test("set_iris", g.unit_number, true)
    end
    local station = S.test("station", storage.n.unit_number).backer_name
    local loco = n.create_entity({name = "locomotive", position = {RAIL_X, 14}, direction = defines.direction.north, force = "player"})
    loco.insert({name = "nuclear-fuel", count = 2})
    for i = 1, 2 do
      local wagon = n.create_entity({name = "cargo-wagon", position = {RAIL_X, 14 + 7 * i}, direction = defines.direction.north, force = "player"})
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
  local state = storage.n and S.test("state", storage.n.unit_number)
  if state and state.partner and not storage.lock then storage.lock = t end
  local lock = storage.lock
  if lock and t == lock + 1 then
    for _, g in pairs({storage.n, storage.v}) do S.test("set_iris", g.unit_number, false) end
  end
  S.film(t, lock, FROM, TO, STEP, function(frame)
    S.shot(storage.n.surface, string.format("n-%04d.png", frame), {1, 13}, {448, 1088})
    S.shot(storage.v.surface, string.format("v-%04d.png", frame), {1, 13}, {448, 1088})
  end)
  if lock and t == lock + TO + 1 then
    log("SCENE_DONE locomotives on Vulcanus " .. storage.v.surface.count_entities_filtered({type = "locomotive"}))
  end
end)
