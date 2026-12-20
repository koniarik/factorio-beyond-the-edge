-- Three planets as another mod would add them, so the address table must give planets it does not
-- know an address drawn from their names (stargate-network/prototypes/addresses.lua). All three
-- names hash to the same slot of the origin pool, so the second and third must move on to the next
-- free glyph. Copies of Nauvis, moved on the star map so they do not overlap it.
for i, name in ipairs({"bte-sgn-test-alpha", "bte-sgn-test-beta", "bte-sgn-test-eta"}) do
  local planet = table.deepcopy(data.raw.planet.nauvis)
  planet.name = name
  planet.localised_name = "Test planet " .. name:sub(#"bte-sgn-test-" + 1)
  planet.distance = 40 + 5 * i
  planet.orientation = 0.1 * i
  planet.order = "z[bte-sgn-test]-" .. i
  data:extend({planet})
end
