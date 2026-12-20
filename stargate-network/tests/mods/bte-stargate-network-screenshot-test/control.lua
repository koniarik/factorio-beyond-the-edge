-- Screenshots of a dial, for stargate-network/docs/testing.md ("Seeing what is drawn"): a Nauvis gate
-- dials Vulcanus with its dialing computer (with a DHD when USE_DHD is set), an engineer standing in
-- the kawoosh's zone at each gate, filmed by day and night at chevron four, at the first chevron on the far
-- side, at the lock, while the veil forms, and once connected. Run with `tests/factorio.sh graphics 1600` (900 with USE_DHD);
-- each shot logs how many chevrons are lit at both gates.
--
-- It also films the dial for a GIF: from FILM_FROM, 20 ticks before it starts, until 200 ticks after the lock,
-- a 512 by 720 px frame of each gate every FILM_STEP ticks, from the call-outs above the ring to the
-- kawoosh's far end, at dusk, as sgn/film/n-NNNN.png (Nauvis, the
-- dialing gate) and sgn/film/v-NNNN.png (Vulcanus). stargate-network/docs/testing.md has the ffmpeg
-- command that joins them side by side. The gate sounds played meanwhile go to sgn/sounds.txt, one
-- "tick gate sound" line each (gate n or v), after a "film tick" line giving the first frame's tick.
local FILM_FROM, FILM_STEP, FILM_DAYTIME = 120, 3, 0.42
local USE_DHD = false
-- With USE_IRIS, the Nauvis gate has an iris, closed for the dial: its kawoosh is blocked, and it
-- opens IRIS_OPEN ticks after the lock. Vulcanus has none, as a comparison.
-- tests/films/film-all.sh copies this test with USE_IRIS set for the manual's iris GIF.
local USE_IRIS = false
local IRIS_OPEN = 100
local DIAL = 7 * (USE_DHD and 45 or 150)
local function floor(surface)
  surface.request_to_generate_chunks({0, 0}, 3)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -30, 30 do for y = -30, 30 do tiles[#tiles + 1] = {name = "refined-concrete", position = {x, y}} end end
  surface.set_tiles(tiles)
  for _, e in pairs(surface.find_entities_filtered({area = {{-30, -30}, {30, 30}}})) do
    if e.valid and e.type ~= "character" then e.destroy() end
  end
  return surface
end
local function shot(surface, name, daytime)
  log("PROBE " .. name .. " tick " .. game.tick .. " lit " .. remote.call("bte-sgn-test", "chevrons", storage.n.unit_number)
    .. "/" .. remote.call("bte-sgn-test", "chevrons", storage.v.unit_number))
  game.take_screenshot({surface = surface, position = {1, 0}, resolution = {960, 720}, zoom = 1,
    path = "sgn/" .. name .. ".png", show_entity_info = false, daytime = daytime or 0})
end
-- The lock up close: a taller frame of each gate every 2 ticks from 10 ticks before the lock to 130
-- after, reaching past the kawoosh's 12 tiles, as sgn/kawoosh/n-NNNN.png and v-NNNN.png.
-- With USE_IRIS, on to 210 ticks: the iris opens once the kawoosh held behind it is over.
local KAWOOSH_FROM, KAWOOSH_TO = -10, USE_IRIS and 210 or 130
local function film_kawoosh(t, lock)
  local frame = (t - lock - KAWOOSH_FROM) / 2
  if frame ~= math.floor(frame) then
    return
  end
  for prefix, gate in pairs({n = storage.n, v = storage.v}) do
    game.take_screenshot({surface = gate.surface, position = {1, 5}, resolution = {576, 800}, zoom = 1,
      path = string.format("sgn/kawoosh/%s-%04d.png", prefix, frame), show_entity_info = false, daytime = FILM_DAYTIME})
  end
end

local function film(t)
  local frame = (t - FILM_FROM) / FILM_STEP
  if frame ~= math.floor(frame) then
    return
  end
  for prefix, gate in pairs({n = storage.n, v = storage.v}) do
    game.take_screenshot({surface = gate.surface, position = {1, 4.5}, resolution = {512, 720}, zoom = 1,
      path = string.format("sgn/film/%s-%04d.png", prefix, frame), show_entity_info = false, daytime = FILM_DAYTIME})
  end
end
script.on_event(defines.events.on_tick, function(e)
  storage.t = (storage.t or 0) + 1
  local t = storage.t
  if t == 1 then
    game.forces.player.technologies["bte-sgn-dial-home-device"].researched = true
    -- A window run plays freeplay's intro cutscene, and the message at its end pauses the game
    -- (docs/dev/testing-and-probes.md).
    if remote.interfaces.freeplay and remote.interfaces.freeplay.set_skip_intro then
      remote.call("freeplay", "set_skip_intro", true)
    end
    for _, player in pairs(game.players) do
      if player.controller_type == defines.controllers.cutscene then
        player.exit_cutscene()
      end
    end
    game.forces.player.technologies["bte-sgn-experimental-gates"].researched = true
    local n, v = floor(game.surfaces.nauvis), floor(game.planets.vulcanus.create_surface())
    for _, s in pairs({n, v}) do s.always_day = false end
    storage.n = n.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    storage.v = v.create_entity({name = "bte-sgn-gate", position = {0, 0}, force = "player", raise_built = true})
    n.create_entity({name = "substation", position = {-8, -6}, force = "player"})
    local src = n.create_entity({name = "bte-sgn-screenshot-power", position = {-10, -6}, force = "player"})
    src.power_production, src.electric_buffer_size, src.energy = 1e9, 1e10, 1e10
    if USE_DHD then
      storage.dhd = n.create_entity({name = "bte-sgn-dhd", position = {-11, 6}, force = "player", raise_built = true})
    end
    remote.call("bte-sgn-test", "record_sounds")
    if USE_IRIS then
      game.forces.player.technologies["bte-sgn-iris"].researched = true
      remote.call("bte-sgn-test", "fit_iris", storage.n.unit_number)
    end
    -- An engineer in the kawoosh's zone at each gate, to show what it does.
    n.create_entity({name = "character", position = {1, 10}, force = "player"})
    v.create_entity({name = "character", position = {0, 8}, force = "player"})
    -- Out of the ring, which would send it to Vulcanus once open.
    for _, character in pairs(n.find_entities_filtered({type = "character"})) do
      character.teleport({-14, 12})
    end
  end
  -- Full banks at once: the shipped 10 GJ bank would take minutes to charge.
  if t == 140 then
    for _, g in pairs({storage.n, storage.v}) do
      remote.call("bte-sgn-test", "set_charge", g.unit_number, remote.call("bte-sgn-test", "bank", g.unit_number).capacity or 1e10)
    end
    remote.call("bte-sgn-test", "set_target", storage.n.unit_number, "vulcanus")
  end
  if t == FILM_FROM then
    storage.film_tick = game.tick
  end
  if t >= FILM_FROM and not (storage.start and t > storage.start + DIAL + 200) then
    film(t)
  end
  -- Closing on film: it starts just after the film does.
  if USE_IRIS and t == FILM_FROM + 20 then
    remote.call("bte-sgn-test", "set_iris", storage.n.unit_number, true)
  end
  if USE_IRIS and storage.start and t == storage.start + DIAL + IRIS_OPEN then
    remote.call("bte-sgn-test", "set_iris", storage.n.unit_number, false)
  end
  if storage.start and t == storage.start + DIAL + 201 then
    -- The game tick of the first frame: the save need not start at tick 0.
    local lines = {"film " .. storage.film_tick}
    for _, entry in pairs(remote.call("bte-sgn-test", "sounds")) do
      local gate = entry.gate == storage.n.unit_number and "n" or entry.gate == storage.v.unit_number and "v"
      if gate then
        lines[#lines + 1] = entry.tick .. " " .. gate .. " " .. entry.sound
      end
    end
    helpers.write_file("sgn/sounds.txt", table.concat(lines, "\n") .. "\n")
  end
  local state = storage.n and remote.call("bte-sgn-test", "state", storage.n.unit_number)
  if state and state.dial_planet and not storage.start then storage.start = t end
  local s = storage.start
  if s and t >= s + DIAL + KAWOOSH_FROM and t <= s + DIAL + KAWOOSH_TO then
    film_kawoosh(t, s + DIAL)
  end
  if s then
    local dial = DIAL
    if t == s + math.floor(dial / 7) + 30 then
      shot(storage.v.surface, "0-incoming-wormhole-night", 0.5)
    elseif t == s + math.floor(dial * 4 / 7) + 2 then
      shot(storage.n.surface, "1-dialing-chevron-4-day", 0)
      shot(storage.v.surface, "2-receiving-in-step-day", 0)
    elseif t == s + math.floor(dial * 4 / 7) + 4 then
      shot(storage.n.surface, "3-dialing-chevron-4-night", 0.5)
    elseif t == s + dial + 4 then
      shot(storage.n.surface, "4-chevron-seven-locked", 0.5)
    elseif t == s + dial + 60 then
      shot(storage.n.surface, "4b-veil-forming", 0.5)
    elseif t == s + dial + 200 then
      shot(storage.n.surface, "5-connected-dialing-night", 0.5)
      shot(storage.v.surface, "6-connected-receiving-night", 0.5)
      shot(storage.n.surface, "7-connected-dialing-day", 0)
    end
  end
end)
