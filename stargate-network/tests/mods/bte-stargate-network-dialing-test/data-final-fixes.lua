-- A small capacitor, so a gate charges in a fraction of a second. The dialing figures stay as
-- shipped (7 chevrons of 150 ticks at 10 % extra energy), since they are what this test checks.
data.raw["mod-data"]["bte-sgn-power"].data.capacity = 0.3e9
data.raw["mod-data"]["bte-sgn-power"].data.upkeep = 30e6
-- A power source that feeds tertiary consumers such as the gate's capacitor.
local source = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
source.name = "bte-sgn-test-dial-power"
source.energy_source.usage_priority = "primary-output"
data:extend({source})
-- Stands in for another mod's hidden part: a building placed by no item, which the kawoosh spares.
local helper = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
helper.name = "bte-test-hidden-helper"
helper.minable = nil
data:extend({helper})
