-- Shared by the film scenes in this folder (lib.sh copies it into each scene).
local S = {}
function S.prepare()
  if remote.interfaces.freeplay and remote.interfaces.freeplay.set_skip_intro then remote.call("freeplay", "set_skip_intro", true) end
  for _, player in pairs(game.players) do
    if player.controller_type == defines.controllers.cutscene then player.exit_cutscene() end
    if player.character then player.character.teleport({-60, 60}) end
  end
  for _, tech in pairs(game.forces.player.technologies) do tech.researched = true end
  -- At normal speed: a screenshot is drawn on the next rendered frame, so a faster game photographs
  -- some ticks twice (docs/dev/testing-and-probes.md, "Filming the Game").
end
function S.floor(surface, w, h, tile)
  surface.request_to_generate_chunks({0, 0}, 4)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -w, w do for y = -h, h do tiles[#tiles + 1] = {name = tile or "refined-concrete", position = {x, y}} end end
  surface.set_tiles(tiles)
  for _, e in pairs(surface.find_entities_filtered({area = {{-w, -h}, {w, h}}})) do
    if e.valid and e.type ~= "character" then e.destroy() end
  end
  surface.always_day = false
  return surface
end
function S.power(surface, x, y)
  surface.create_entity({name = "substation", position = {x, y}, force = "player"})
  local src = surface.create_entity({name = "bte-sgn-screenshot-power", position = {x - 2, y}, force = "player"})
  src.power_production, src.electric_buffer_size, src.energy = 1e9, 1e10, 1e10
end
function S.test(name, ...) return remote.call("bte-sgn-test", name, ...) end
function S.charge(gate)
  S.test("set_charge", gate.unit_number, S.test("bank", gate.unit_number).capacity or 1e10)
end
function S.shot(surface, path, position, resolution, daytime, zoom)
  game.take_screenshot({surface = surface, position = position, resolution = resolution, zoom = zoom or 1,
    path = "sgn/scene/" .. path, show_entity_info = false, daytime = daytime or 0.42})
end
-- Frames every `step` ticks from `from` to `to` ticks after `zero`: calls `take(frame)`.
function S.film(t, zero, from, to, step, take)
  if zero and t >= zero + from and t <= zero + to and (t - zero - from) % step == 0 then
    take((t - zero - from) / step)
  end
end
return S
