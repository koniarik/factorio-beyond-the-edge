require("prototypes.items")
require("prototypes.velarium")
require("prototypes.entities")
require("prototypes.rails")
require("prototypes.recipes")
require("prototypes.technologies")
require("prototypes.gui")
require("prototypes.signals")
require("prototypes.dhd")
require("prototypes.overload")
require("prototypes.iris")
require("prototypes.radio")
require("prototypes.lightning")
require("prototypes.track")

-- How a gate dials (scripts/gate.lua, PLAN.md "Dialing"): the chevrons of an address, ticks per chevron
-- with the gate's own dialing computer and with a DHD, and how much more the computer costs than a DHD. Activation
-- energy (PowerBank.ACTIVATION_SHARE of the store) is drawn evenly across the chevrons.
data:extend({{
  type = "mod-data",
  name = "bte-sgn-dialing",
  -- A gate with a linked DHD dials at dhd_chevron_ticks a chevron, 0.75 s. A connection open for
  -- limit_ticks (38 minutes) sends its dialing gate critical, and it explodes critical_ticks (2
  -- minutes) later; warnings start at warning_ticks (35 minutes).
  -- The kawoosh destroys what is within kawoosh_reach tiles of the ring's front for kawoosh_ticks.
  data = {chevrons = 7, computer_chevron_ticks = 150, dhd_chevron_ticks = 45, computer_cost = 0.1,
    limit_ticks = 38 * 60 * 60, warning_ticks = 35 * 60 * 60, critical_ticks = 2 * 60 * 60, kawoosh_reach = 12, kawoosh_ticks = 90}
}})

-- The construction site's bill of materials, published so other mods (overhauls) can replace it in
-- their data or data-updates stage: data.raw["mod-data"]["bte-sgn-construction-bill"].data.requirements,
-- a list of {name = <item>, amount = <count>}. data-final-fixes.lua lays out the site from it.
data:extend({{
  type = "mod-data",
  name = "bte-sgn-construction-bill",
  data = {requirements = require("prototypes.construction").requirements}
}})
