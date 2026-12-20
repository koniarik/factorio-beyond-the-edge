-- Belts through the gate: six turbo belts from Nauvis to Vulcanus. Both gates close their irises for
-- the dial, so the kawoosh spares the belts, and ask to open them 40 ticks after the lock; the irises
-- stay shut until the kawoosh is over, then open, and the items flow.
local S = require("base")
local ITEMS = {"iron-plate", "copper-plate", "steel-plate", "electronic-circuit", "plastic-bar", "sulfur"}
local SLOT_X = {-1.5, -0.5, 0.5, 1.5, 2.5, 3.5}
local OUT_Y, FAR_Y = 8.5, 24.5
local TO, STEP, OPEN = 330, 3, 40
script.on_event(defines.events.on_tick, function()
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    S.prepare()
    local n, v = S.floor(game.surfaces.nauvis, 30, 40), S.floor(game.planets.vulcanus.create_surface(), 30, 40)
    storage.n = n.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    storage.v = v.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    S.power(n, -10, -6)
    for _, x in pairs(SLOT_X) do
      for y = OUT_Y, FAR_Y do
        n.create_entity({name = "turbo-transport-belt", position = {x, y}, direction = defines.direction.north, force = "player", raise_built = true})
        v.create_entity({name = "turbo-transport-belt", position = {x, y}, direction = defines.direction.south, force = "player", raise_built = true})
      end
    end
    for _, g in pairs({storage.n, storage.v}) do
      S.test("fit_iris", g.unit_number)
      S.test("set_iris", g.unit_number, true)
    end
  end
  if t >= 2 then
    for i, x in pairs(SLOT_X) do
      local belt = game.surfaces.nauvis.find_entity("turbo-transport-belt", {x, FAR_Y})
      for l = 1, 2 do
        local lane = belt and belt.get_transport_line(l)
        if lane and lane.can_insert_at_back() then lane.insert_at_back({name = ITEMS[i], count = 1}) end
      end
    end
  end
  if t == 140 then
    S.charge(storage.n); S.charge(storage.v)
    S.test("set_target", storage.n.unit_number, "vulcanus")
  end
  -- The lock: the first tick the connection is there.
  local state = storage.n and S.test("state", storage.n.unit_number)
  if state and state.partner and not storage.lock then storage.lock = t end
  if storage.lock and t == storage.lock + OPEN then
    for _, g in pairs({storage.n, storage.v}) do S.test("set_iris", g.unit_number, false) end
  end
  S.film(t, storage.lock, 0, TO, STEP, function(frame)
    S.shot(storage.n.surface, string.format("n-%04d.png", frame), {1, 7}, {448, 768})
    S.shot(storage.v.surface, string.format("v-%04d.png", frame), {1, 7}, {448, 768})
  end)
  if storage.lock and t == storage.lock + TO + 1 then
    log("SCENE_DONE slot 1 " .. serpent.line(S.test("belt_slot", storage.n.unit_number, 1)))
  end
end)
