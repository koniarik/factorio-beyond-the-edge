-- A generous power source for the filmed gate (stargate-network/tests/mods/bte-stargate-network-screenshot-test).
local source = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
source.name = "bte-sgn-screenshot-power"
source.energy_source.usage_priority = "primary-output"
data:extend({source})
