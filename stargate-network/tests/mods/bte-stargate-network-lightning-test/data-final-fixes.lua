-- No storms on Fulgora: the test calls every strike itself (execute_lightning needs a surface with a
-- lightning generator, which only a planet with lightning_properties has).
data.raw.planet.fulgora.lightning_properties.lightnings_per_chunk_per_tick = 0
-- A consumer that takes whatever its network offers, beside the gate's attractor: the attractor must
-- not join the network and give it the strike.
local sink = table.deepcopy(data.raw["electric-energy-interface"]["electric-energy-interface"])
sink.name = "bte-sgn-test-lightning-sink"
sink.energy_source = {type = "electric", usage_priority = "secondary-input", buffer_capacity = "100GJ",
  input_flow_limit = "100GW", output_flow_limit = "0W"}
sink.energy_production, sink.energy_usage = "0W", "0W"
data:extend({sink})
