-- A generous power source for the filmed gate (stargate-network/tests/mods/bte-stargate-network-screenshot-test).
local source = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
source.name = "bte-sgn-screenshot-power"
source.energy_source.usage_priority = "primary-output"
data:extend({source})
-- The overload test's short limit (10 s, warnings from 5 s) and a quicker dial, to film the 38-minute rule.
local dialing = data.raw["mod-data"]["bte-sgn-dialing"].data
dialing.limit_ticks, dialing.warning_ticks, dialing.computer_chevron_ticks = 600, 300, 30
-- Critical for 6 s, to film its heat.
dialing.critical_ticks = 360
