-- A small capacitor and a short dial (7 x 9 ticks), as in the runtime test, so a gate charges and
-- locks within a second. The kawoosh keeps its shipped reach and length.
data.raw["mod-data"]["bte-sgn-power"].data.capacity = 0.3e9
data.raw["mod-data"]["bte-sgn-power"].data.upkeep = 30e6
data.raw["mod-data"]["bte-sgn-dialing"].data.computer_chevron_ticks = 9
data.raw["mod-data"]["bte-sgn-dialing"].data.computer_cost = 0
local source = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
source.name = "bte-sgn-test-kawoosh-power"
source.energy_source.usage_priority = "primary-output"
data:extend({source})
