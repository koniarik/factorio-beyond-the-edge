-- The gate catches lightning (scripts/gate.lua, Gate.update_lightning): in the shows
-- a gate absorbs electrical energy into its stores, and SG-1 dialed one by hand on a lightning bolt.
-- A hidden lightning attractor, copied from Space Age's lightning collector,
-- takes the strikes that land near the gate and keeps all of each strike's energy (efficiency 1, no
-- drain); the script moves it into the gate's capacitor bank. It stands 12 tiles behind the gate's
-- centre, so the ground sparks of each strike fall behind the gate, not on it. It is on no electric
-- network, and is never selected, mined, or blueprinted.
local attractor = table.deepcopy(data.raw["lightning-attractor"]["lightning-collector"])
attractor.name = "bte-sgn-lightning"
attractor.localised_name = {"entity-name.bte-sgn-gate"}
attractor.flags = {"not-on-map", "not-blueprintable", "not-deconstructable", "placeable-off-grid", "not-upgradable",
  "not-rotatable", "hide-alt-info"}
attractor.hidden = true
attractor.minable = nil
attractor.selectable_in_game = false
attractor.collision_mask = {layers = {}}
attractor.collision_box = nil
attractor.selection_box = nil
attractor.efficiency = 1
attractor.energy_source.drain = "0J"
-- It gives nothing to an electric network whose supply area covers it, which would take the strike
-- before the script reads it; room for ten strikes between the script's reads.
attractor.energy_source.output_flow_limit = "0W"
attractor.energy_source.buffer_capacity = "10000MJ"
attractor.working_sound = nil
attractor.chargable_graphics = nil
attractor.water_reflection = nil
attractor.corpse = nil
attractor.dying_explosion = nil
attractor.factoriopedia_simulation = nil
-- Where the bolt is drawn to: forward from the attractor to the vertical middle of the top chevron, as
-- the camera sees it (checked on graphics screenshots). The ring is drawn above lightning, so the
-- bolt seems to enter the chevron.
attractor.lightning_strike_offset = {0, 7.3}
data:extend({attractor})
