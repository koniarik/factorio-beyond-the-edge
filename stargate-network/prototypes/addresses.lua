-- Gate addresses (PLAN.md, "Addresses"). An address names a planet: six coordinate glyphs of the
-- Fulgoran script (prototypes/glyphs.lua) fix it, and a point-of-origin glyph of its own names it as
-- the dialing side. The table is built once at the end of the data stage, so planets from every mod
-- are in it, and published as the bte-sgn-addresses mod-data the runtime reads (scripts/addresses.lua).
--
-- Every save with the same mods gets the same table:
--   * Space Age planets have the hand-picked addresses and origins of prototypes/glyphs.lua.
--   * Every other planet, in name order, gets six different coordinates drawn from a hash of its
--     name. An address already taken is drawn again with the next attempt number.
--   * Its origin is a hash of its name into the origin pool, moving on to the next free glyph. With
--     more such planets than the pool holds, later planets share origins (their addresses still differ).
-- tests/prototypes.py repeats the hash in Python, so the two must change together.
local glyphs = require("prototypes.glyphs")

local Addresses = {}

local TWO_32 = 4294967296

-- FNV-1a, 32 bit. Factorio's Lua numbers are doubles, so the multiply by the FNV prime
-- (2^24 + 403) is split into a shift and a small product, both exact below 2^53.
local function fnv(text)
  local hash = 2166136261
  for i = 1, #text do
    hash = bit32.bxor(hash, text:byte(i))
    hash = (bit32.lshift(hash, 24) + hash * 403) % TWO_32
  end
  return hash
end

-- One xorshift32 step: the next draw from a seed. A zero seed would stay zero, so it becomes one.
local function xorshift(x)
  if x == 0 then
    x = 1
  end
  x = bit32.bxor(x, bit32.lshift(x, 13))
  x = bit32.bxor(x, bit32.rshift(x, 17))
  return bit32.bxor(x, bit32.lshift(x, 5))
end

-- Six different coordinate glyph numbers for a planet name and attempt.
function Addresses.draw(name, attempt)
  local left = {}
  for n = 1, #glyphs.coordinates do
    left[n] = n
  end
  local seed = fnv(name .. "#" .. attempt)
  local coordinates = {}
  for k = 1, 6 do
    seed = xorshift(seed)
    coordinates[k] = table.remove(left, seed % #left + 1)
  end
  return coordinates
end

function Addresses.origin_signal(planet)
  return "bte-sgn-origin-" .. planet
end

-- Names in byte order. Lua's < on strings may follow the C library's collation, which could differ
-- between machines; byte order matches tests/prototypes.py (UTF-8 bytes sort as code points).
local function byte_order(a, b)
  for i = 1, math.min(#a, #b) do
    local x, y = a:byte(i), b:byte(i)
    if x ~= y then
      return x < y
    end
  end
  return #a < #b
end

local function key(coordinates)
  return table.concat(coordinates, ",")
end

-- planet name -> {coordinates = {six glyph numbers}, origin = code point}
function Addresses.build(planet_names)
  local result, taken, origin_taken = {}, {}, {}
  local others = {}
  for _, name in pairs(planet_names) do
    if glyphs.addresses[name] then
      result[name] = {coordinates = glyphs.addresses[name], origin = glyphs.origins[name]}
      taken[key(glyphs.addresses[name])] = true
    else
      others[#others + 1] = name
    end
  end
  -- Fixed addresses and origins are reserved even when their planet is missing.
  for _, coordinates in pairs(glyphs.addresses) do
    taken[key(coordinates)] = true
  end
  table.sort(others, byte_order)
  local pool = glyphs.origin_pool
  for _, name in ipairs(others) do
    local attempt, coordinates = 0, Addresses.draw(name, 0)
    while taken[key(coordinates)] do
      attempt = attempt + 1
      coordinates = Addresses.draw(name, attempt)
    end
    taken[key(coordinates)] = true
    local start = fnv(name .. "#origin") % #pool
    local index = start
    for step = 0, #pool - 1 do
      local candidate = (start + step) % #pool
      if not origin_taken[candidate] then
        index = candidate
        break
      end
    end
    origin_taken[index] = true
    result[name] = {coordinates = coordinates, origin = pool[index + 1]}
  end
  return result
end

return Addresses
