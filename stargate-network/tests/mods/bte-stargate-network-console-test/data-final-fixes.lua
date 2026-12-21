-- A small capacitor, so a gate charges in a fraction of a second; the dial times stay as shipped
-- (the dialing computer's 150-tick chevrons against the dialing console's 45), since the test
-- tells them apart.
data.raw["mod-data"]["bte-sgn-power"].data.capacity = 0.3e9
data.raw["mod-data"]["bte-sgn-power"].data.upkeep = 30e6
local source = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
source.name = "bte-sgn-test-console-power"
source.energy_source.usage_priority = "primary-output"
data:extend({source})
