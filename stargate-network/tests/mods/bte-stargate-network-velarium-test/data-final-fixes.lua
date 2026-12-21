-- A generous power source for the test's machines.
local source = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
source.name = "bte-sgn-test-velarium-power"
source.energy_source.usage_priority = "primary-output"
data:extend({source})
