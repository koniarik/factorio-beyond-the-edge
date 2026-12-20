-- A short limit (10 s, warnings from 5 s, critical for 3 s), a 3.5 s dial (longer than the iris's
-- 1.5 s close, as a real dial is), and a small capacitor, so the scenarios run in seconds.
local dialing = data.raw["mod-data"]["bte-sgn-dialing"].data
dialing.limit_ticks, dialing.warning_ticks, dialing.computer_chevron_ticks = 600, 300, 30
dialing.critical_ticks = 180
data.raw["mod-data"]["bte-sgn-power"].data.capacity = 0.3e9
data.raw["mod-data"]["bte-sgn-power"].data.upkeep = 30e6
local source = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
source.name = "bte-sgn-test-automation-power"
source.energy_source.usage_priority = "primary-output"
data:extend({source})
