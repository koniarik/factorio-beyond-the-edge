-- A short limit (10 s, warnings from 5 s, then critical for 3 s), a fast dial, and a small capacitor, so the 38-minute rule
-- is checked in seconds.
local dialing = data.raw["mod-data"]["bte-sgn-dialing"].data
dialing.limit_ticks, dialing.warning_ticks, dialing.computer_chevron_ticks = 600, 300, 9
-- Critical for 3 s.
dialing.critical_ticks = 180
data.raw["mod-data"]["bte-sgn-power"].data.capacity = 0.3e9
data.raw["mod-data"]["bte-sgn-power"].data.upkeep = 30e6
local source = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
source.name = "bte-sgn-test-overload-power"
source.energy_source.usage_priority = "primary-output"
data:extend({source})
