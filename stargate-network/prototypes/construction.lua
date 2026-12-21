-- How a Stargate is built. data-final-fixes.lua turns this into the construction site's filtered
-- slots and a mod-data prototype the runtime reads. Quantities are provisional first-experiment balance.
--
-- The high-end parts go into the construction kit (prototypes/recipes.lua). The site takes the bulk, and every amount is a whole number of stacks, so each material's slots hold exactly
-- the amount needed and a delivery can never overshoot the bill. Keep it that way when editing: the
-- prototype tests check the alignment against the game's stack sizes.
return {
  -- Ticks from a complete delivery to a finished gate.
  build_ticks = 60 * 60,
  -- Pictures the gate passes through while it is built, one per equal share of the build time. The first
  -- is the construction site's own, so nothing changes the moment the delivery is complete; the rest are
  -- graphics/entity/assembling/assembling-<n>-* (see prototypes/entities.lua).
  stages = 6,
  -- What a gate destroyed in each picture leaves (prototypes/entities.lua; three wrecks, picked on
  -- 2026-12-21): the site and stages 1 and 2 the pit, stages 3 and 4 the half ring, stage 5 the
  -- finished gate's. The construction site's own corpse is the first; scripts/construction.lua places
  -- the assembling gate's by the picture it shows, since a prototype has only one corpse.
  remnants = {"bte-sgn-remnants-pit", "bte-sgn-remnants-pit", "bte-sgn-remnants-pit",
    "bte-sgn-remnants-half", "bte-sgn-remnants-half", "bte-sgn-remnants"},
  requirements = {
    {name = "tungsten-plate", amount = 250},
    -- 250 asked for, rounded up to whole stacks of 100.
    {name = "holmium-plate", amount = 300},
    {name = "superconductor", amount = 200},
    {name = "supercapacitor", amount = 200}
  }
}
