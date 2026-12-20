-- Checks gate addresses and the address book in a headless save (stargate-network/scripts/addresses.lua):
-- a Space Age planet has its hand-picked address and window caption, planets from another mod get
-- addresses and different points of origin, a surface that is not a planet gets none, building a gate
-- adds its planet to the force's book, a removed planet leaves on rebuild, and merging forces merges
-- their books. Fails loudly on the first deviation.
local GATE = "bte-sgn-gate"
local OTHER = "bte-sgn-address-other"

local function fail(message)
  error("STARGATE_ADDRESS_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
end

local function expect(label, actual, expected)
  local a, e = serpent.line(actual), serpent.line(expected)
  if a ~= e then
    fail(label .. ": expected " .. e .. ", got " .. a)
  end
end

local function test(name, ...)
  return remote.call("bte-sgn-test", name, ...)
end

-- A flat lab floor for a gate at the origin of the surface.
local function floor(surface)
  surface.request_to_generate_chunks({0, 0}, 2)
  surface.force_generate_chunk_requests()
  local tiles = {}
  for x = -16, 16 do
    for y = -16, 16 do
      tiles[#tiles + 1] = {name = "lab-dark-1", position = {x, y}}
    end
  end
  surface.set_tiles(tiles)
  for _, entity in pairs(surface.find_entities_filtered({area = {{-16, -16}, {16, 16}}, type = "character", invert = true})) do
    entity.destroy()
  end
  return surface
end

local function build(surface, force)
  local gate = surface.create_entity({name = GATE, position = {0, 0}, force = force, raise_built = true})
  if not gate then
    fail("could not build a gate on " .. surface.name)
  end
  return gate
end

-- The planets the player force has charted the landing chunk of, as the book seeds itself on rebuild.
local function charted()
  local names = {}
  for _, surface in pairs(game.surfaces) do
    if surface.planet and game.forces.player.is_chunk_charted(surface, {0, 0}) then
      names[#names + 1] = surface.planet.name
    end
  end
  table.sort(names)
  return names
end

-- {ticks after the previous step, function}
local steps = {
  {1, function()
    storage.phase = "addresses"
    expect("Nauvis address", test("address", "nauvis"),
      {planet = "nauvis", coordinates = {18, 13, 19, 31, 3, 16}, origin_signal = "bte-sgn-origin-nauvis"})
    local caption = test("address_caption", "nauvis")
    expect("Nauvis window caption", caption and caption.caption,
      "[virtual-signal=bte-sgn-glyph-18][virtual-signal=bte-sgn-glyph-13][virtual-signal=bte-sgn-glyph-19]"
        .. "[virtual-signal=bte-sgn-glyph-31][virtual-signal=bte-sgn-glyph-03][virtual-signal=bte-sgn-glyph-16]"
        .. " [virtual-signal=bte-sgn-origin-nauvis]")
    expect("Nauvis window tooltip", caption and caption.tooltip[1], "bte-sgn-gui.address-tooltip")
    local origins = {}
    for _, name in pairs({"bte-sgn-test-alpha", "bte-sgn-test-beta", "bte-sgn-test-eta"}) do
      local surface = game.planets[name].create_surface()
      local address = test("address", surface.name)
      expect(name .. " has an address", address and address.planet, name)
      expect(name .. " origin signal", address and address.origin_signal, "bte-sgn-origin-" .. name)
      expect(name .. " address has six glyphs", address and #address.coordinates, 6)
      origins[prototypes.virtual_signal[address.origin_signal].name] = true
    end
    expect("colliding planets keep different origin signals", table_size(origins), 3)
    local lab = floor(game.create_surface("bte-sgn-address-lab"))
    expect("a surface that is not a planet has no address", test("address", lab.name), nil)
    expect("a surface that is not a planet has no caption", test("address_caption", lab.name), nil)

    storage.phase = "address book"
    -- A save with no players knows only the planets the force charted (none: headless runs never chart).
    expect("only charted planets are known before any gate", test("address_book", "player"), charted())
    build(floor(game.surfaces.nauvis), "player")
    build(floor(game.surfaces["bte-sgn-test-alpha"]), "player")
    build(lab, "player")
    expect("gates add their planets", test("address_book", "player"), {"bte-sgn-test-alpha", "nauvis"})
  end},
  {1, function()
    -- Headless runs never chart, so seeding from charted planets is not tested here (docs/testing.md).
    storage.phase = "rebuild"
    test("add_known", "player", "bte-sgn-removed-planet")
    test("rebuild_addresses")
    expect("rebuild drops a planet that no longer exists", test("address_book", "player"), {"bte-sgn-test-alpha", "nauvis"})

    storage.phase = "forces"
    game.create_force(OTHER)
    build(floor(game.surfaces["bte-sgn-test-beta"]), OTHER)
    expect("another force knows its own planet", test("address_book", OTHER), {"bte-sgn-test-beta"})
    game.merge_forces(OTHER, "player")
  end},
  -- Forces merge at the end of the tick.
  {1, function()
    storage.phase = "merged"
    expect("a merged force keeps both books", test("address_book", "player"),
      {"bte-sgn-test-alpha", "bte-sgn-test-beta", "nauvis"})
    log("STARGATE_ADDRESS_TEST_PASS: addresses, mod planets, address book, and force merging")
  end}
}

script.on_event(defines.events.on_tick, function()
  storage.step = storage.step or 1
  storage.wait = (storage.wait or 0) + 1
  local step = steps[storage.step]
  if step and storage.wait >= step[1] then
    step[2]()
    storage.step, storage.wait = storage.step + 1, 0
  end
end)
