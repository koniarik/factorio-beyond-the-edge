-- Gate addresses at runtime: each planet's address from the bte-sgn-addresses mod-data
-- (prototypes/addresses.lua), and each force's address book of known planets (PLAN.md, "Addresses").
--
-- A planet joins a force's book when one of its players physically arrives on the planet (remote
-- view does not count), or when a gate of the force is built there. When the mod is added to a save,
-- planets whose landing area the force has charted count too. Space platforms and surfaces that are
-- not planets have no address.
--
-- storage.address_book[force index][planet name] = true
local Addresses = {}

-- Read once per load: prototypes cannot change while the game runs, and reading mod-data converts
-- the whole table each time.
local planet_table
local function planets()
  planet_table = planet_table or prototypes.mod_data["bte-sgn-addresses"].data.planets
  return planet_table
end

-- The planet's address, {coordinates = {six glyph numbers}, origin = code point, origin_signal = name}, or nil.
function Addresses.of_planet(name)
  return name and planets()[name] or nil
end

-- The surface's planet name and address, or nil for a surface that is not a planet.
function Addresses.of_surface(surface)
  local planet = surface and surface.valid and surface.planet
  if not planet then
    return nil
  end
  local address = Addresses.of_planet(planet.name)
  return address and planet.name, address
end

-- The planet whose six coordinates are `glyphs` (chevron 1 to 6 -> glyph number), or nil.
function Addresses.from_coordinates(glyphs)
  if not (glyphs[1] and glyphs[2] and glyphs[3] and glyphs[4] and glyphs[5] and glyphs[6]) then
    return nil
  end
  for name, address in pairs(planets()) do
    local c = address.coordinates
    if c[1] == glyphs[1] and c[2] == glyphs[2] and c[3] == glyphs[3] and c[4] == glyphs[4]
        and c[5] == glyphs[5] and c[6] == glyphs[6] then
      return name
    end
  end
  return nil
end

function Addresses.glyph_signal(number)
  return string.format("bte-sgn-glyph-%02d", number)
end

-- The address as rich text: six coordinate glyphs, then the point of origin.
function Addresses.rich_text(address)
  local parts = {}
  for _, number in ipairs(address.coordinates) do
    parts[#parts + 1] = "[virtual-signal=" .. Addresses.glyph_signal(number) .. "]"
  end
  parts[#parts + 1] = " [virtual-signal=" .. address.origin_signal .. "]"
  return table.concat(parts)
end

local function book(force)
  storage.address_book = storage.address_book or {}
  local entry = storage.address_book[force.index]
  if not entry then
    entry = {}
    storage.address_book[force.index] = entry
  end
  return entry
end

-- Adds the surface's planet to the force's address book, if it has an address.
function Addresses.learn(force, surface)
  local name = force and force.valid and Addresses.of_surface(surface)
  if name then
    book(force)[name] = true
  end
end

-- The planet names in the force's address book, sorted.
function Addresses.known(force)
  local names = {}
  for name in pairs(book(force)) do
    names[#names + 1] = name
  end
  table.sort(names)
  return names
end

-- Called on init and configuration change: fills books from where players physically are, from gates,
-- and from planets whose landing area each force has charted (the "visited" rule of
-- scripts/destinations.lua), and drops planets whose mod was removed.
function Addresses.rebuild(gates)
  storage.address_book = storage.address_book or {}
  for _, entry in pairs(storage.address_book) do
    for name in pairs(entry) do
      if not Addresses.of_planet(name) then
        entry[name] = nil
      end
    end
  end
  for _, player in pairs(game.players) do
    Addresses.learn(player.force, player.physical_surface)
  end
  for _, surface in pairs(game.surfaces) do
    if Addresses.of_surface(surface) then
      for _, force in pairs(game.forces) do
        if force.is_chunk_charted(surface, {0, 0}) then
          Addresses.learn(force, surface)
        end
      end
    end
  end
  for _, record in pairs(gates or {}) do
    local entity = record.entity
    if entity and entity.valid then
      Addresses.learn(entity.force, entity.surface)
    end
  end
end

-- For player events (created, changed surface, changed force, changed controller): the planet the
-- player physically stands on joins its force's book. LuaPlayer.surface follows remote view, so a
-- planet only looked at on the map must not count; physical_surface is where the character is.
function Addresses.on_player_event(event)
  local player = game.get_player(event.player_index)
  if player then
    Addresses.learn(player.force, player.physical_surface)
  end
end

-- A merged force keeps every planet either side knew.
function Addresses.forces_merging(source, destination)
  local books = storage.address_book
  local from = books and books[source.index]
  if from then
    local into = book(destination)
    for name in pairs(from) do
      into[name] = true
    end
    books[source.index] = nil
  end
end

return Addresses
