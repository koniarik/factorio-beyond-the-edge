-- Finished gates: their names, dialing and connections, on/off switch, power, lights, and sending travellers.
-- A gate is an assembling machine running a hidden no-op recipe on a void energy source
-- (prototypes/entities.lua), so the engine applies its circuit condition and loops its working sound
-- while this module lets it work, which is while its portal is open. Its power is a companion
-- electric energy interface, the capacitor, which charges from spare power whenever it can. A
-- switched-on gate whose circuit condition allows it, and that has a destination planet, dials it once
-- the capacitor is full: seven chevrons, drawing the activation energy as they encode. At the last
-- chevron it locks onto the destination's primary gate unless a rule stops it (PLAN.md, "One Active Gate
-- per Planet"). Then both gates form their veils. The dialing gate draws UPKEEP from its store and
-- closes the connection when it is switched off, closed by the circuit, or the store runs dry.
-- Its status lights, on its body and top companions, turn red while a switched-on gate charges or an
-- open one gets less than its upkeep.
-- Every TRANSFER_TICKS this module hands any traveller (character, vehicle, or enemy) entering the
-- front of a dialing gate's portal to scripts/transfer.lua, which sends it to the front of the
-- receiving gate (record.partner). Travel is one way: whatever enters the receiving gate's portal is
-- destroyed, and the back of either ring does nothing. A receiving gate needs no power and may be off.
local PowerBank = require("scripts.power_bank")
local Addresses = require("scripts.addresses")

local Gate = {}
local ChevronTips = require("scripts.chevron_tips")
local Radio = require("scripts.radio")
local Ring = require("scripts.ring")
local ConsoleLights = require("scripts.console_lights")

local GATE = "bte-sgn-gate"
local EXPERIMENTAL_TECH = "bte-sgn-experimental-gates"
local RAIL_TECH = "bte-sgn-rail-transit"
-- The building's centre is one tile south-east of its position (prototypes/entities.lua).
local CENTER = 1
-- The ring stands this far south of the centre (tools/sprites/lib/stargate-parts.js, RING_Z).
-- Invisible blocks (prototypes/entities.lua, BARRIERS below) cover only the machinery: the west and
-- east strips from PORTAL_HALF_WIDTH out, and the two front corners' cabinet and rack. Characters walk
-- anywhere else, through the ring and behind it, and vehicles go everywhere. A traveller is in the
-- portal, from either side, when its centre lies within PORTAL_HALF_WIDTH of the centre line (the
-- whole gap between the side blocks, so neither people nor vehicles hugging the side slip past) and
-- from PORTAL_BACK to PORTAL_FRONT about the ring's plane. The zone is 2.5 tiles deep, more than a
-- fast car on refined concrete covers between two checks (TRANSFER_TICKS). Travellers arrive in front
-- of the partner's ring, just clear of its zone, and beside the rails on a station gate (Gate.arrival).
local RING_Z = 2
local PORTAL_HALF_WIDTH = 3
local PORTAL_BACK = -1
local PORTAL_FRONT = 1.5
-- How far beyond the portal, on both sides, the travel scan looks, so it sees which side of the ring
-- a traveller comes from (entering()): more than the fastest traveller moves in TRANSFER_TICKS.
local SIDE_MARGIN = 4
-- A character (box 0.2 from its centre) arrives 1.9 tiles south of the ring; on a single-track
-- station gate, where the rail runs down the middle, arrivals step out beside it (-2.5); two-track
-- gates keep the centre strip between the two lanes.
local ARRIVAL_MARGIN = 0.2
local SINGLE_ARRIVAL_DX = -2.5
-- Each block's prototype and centre, in tiles from the building's centre.
local BARRIERS = {
  west = {"bte-sgn-side-block", -4.975, -1.675},
  east = {"bte-sgn-side-block", 4.975, -1.675},
  cabinet = {"bte-sgn-cabinet-block", -5.4, 6.1},
  rack = {"bte-sgn-rack-block", 5.4, 5.65}
}
local CAPACITOR = "bte-sgn-capacitor"
local OUTPUT = "bte-sgn-output"
local OPEN_TICKS = {type = "virtual", name = "bte-sgn-open-ticks", quality = "normal"}
-- The gate's state signals, in the output combinator's slots 2 to 9 (write_outputs).
local STATE_SIGNALS = {}
for slot, name in ipairs({"kawoosh-ticks", "chevrons", "dialing", "connected", "receiving", "train-passing",
    "iris-closed", "critical-ticks"}) do
  STATE_SIGNALS[slot + 1] = {type = "virtual", name = "bte-sgn-" .. name, quality = "normal"}
end
-- How often a gate past the warning time alerts its force's players.
local ALERT_TICKS = 300
local BODY = "bte-sgn-body"
local TOP = "bte-sgn-top"
-- The veil's back part, under every entity, and its front part over them all (prototypes/entities.lua).
local VEIL = {veil = "bte-sgn-veil", veil_top = "bte-sgn-veil-top"}
-- The open veil's loop (prototypes/entities.lua): VEIL_FRAMES frames every VEIL_TICKS ticks, one
-- companion variation per starting frame.
local VEIL_FRAMES, VEIL_TICKS = 48, 192
-- The open veil's cyan light on its surroundings, centred where the veil's middle is drawn: the
-- ring's centre stands 2.8 tiles high on the ring's line, about 1.6 tiles up on screen.
local VEIL_LIGHT = {sprite = "utility/light_medium", scale = 5, intensity = 0.55, color = {0.2, 0.8, 1}}
local VEIL_LIGHT_UP = 1.6
-- The gate's power (prototypes/entities.lua): the store's capacity, the open portal's upkeep
-- (1 GW), and the most a closed gate charges at (charge_rate) or an open one refills at beyond its
-- upkeep (refill), both on top of the leak: 1.05 GW while charging, 1.25 GW while open and refilling.
-- Cached: reading `data` converts the whole prototype table to Lua on every call, and the power is
-- read for every gate every tick. Prototypes cannot change while a save runs, and the cache is a
-- module local rebuilt with the script on every load.
local power_data
local function power()
  power_data = power_data or prototypes.mod_data["bte-sgn-power"].data
  return power_data
end
local function capacity()
  return power().capacity
end
-- A capacitor this close to its size counts as full, against rounding in the energy network.
local FULL = 0.999
Gate.TRANSFER_TICKS = 3

-- What can travel: characters on foot, cars and tanks (car), spidertrons (spider-vehicle), and
-- biters, spitters, and pentapods (unit, spider-unit) of any force.
local TRAVELLERS = {"character", "car", "spider-vehicle", "unit", "spider-unit"}

-- The kawoosh (PLAN.md, "Wormhole Rules"): the unstable vortex bursting out of both gates of a
-- connection as it locks. For kawoosh_ticks (bte-sgn-dialing mod data, 90) it destroys whatever
-- stands, drives, or lies within kawoosh_reach tiles (12) in front of the ring plane, as wide as the
-- portal: every building there too (agreed 2026-12-19; destroyed buildings leave ghosts for robots to
-- rebuild), but never the gates' own entities (named bte-sgn-*). Tests can shorten or switch it off.
-- A demolisher (segmented-unit) dies whole if its head is in the zone; its body segments are not looked at.
local KAWOOSH_VICTIMS = {"character", "car", "spider-vehicle", "unit", "spider-unit", "segmented-unit",
  "locomotive", "cargo-wagon", "fluid-wagon", "artillery-wagon", "infinity-cargo-wagon", "item-entity",
  "construction-robot", "logistic-robot", "combat-robot"}
-- The vehicles among them, and how many seats each has (driver, and passenger).
local KAWOOSH_SEATS = {car = 2, ["spider-vehicle"] = 2, locomotive = 1, ["cargo-wagon"] = 1, ["fluid-wagon"] = 1,
  ["artillery-wagon"] = 1, ["infinity-cargo-wagon"] = 1}
-- The jet's length over the kawoosh, as tools/sprites/models/sgn-kawoosh.js draws it (BURST 36, HOLD
-- 56 of its 90 ticks, BURST_EASE 1.7): out in 0.4 of the time, held, and drawn back from 0.62. The
-- deadly reach follows it, so nothing dies before the vortex reaches it or after it has gone.
local KAWOOSH_BURST, KAWOOSH_HOLD, KAWOOSH_EASE = 36 / 90, 56 / 90, 1.7

function Gate.init_storage()
  storage.gates = storage.gates or {}
  storage.active_gates = storage.active_gates or {}
end

-- Gates whose power bank needs per-tick work (charging, refilling, or leaking down). Built lazily
-- if missing so existing saves reloaded without a version bump migrate on their first tick.
local function active_gates()
  local active = storage.active_gates
  if not active then
    active = {}
    for id, record in pairs(storage.gates or {}) do
      if record.entity.valid then
        active[id] = record
      end
    end
    storage.active_gates = active
  end
  return active
end

local function wake(record)
  if record and record.entity and record.entity.valid then
    active_gates()[record.entity.unit_number] = record
  end
end

-- A new gate's name: its planet and the lowest number no gate or train stop on that surface uses
-- ("Nauvis gate 1"), so station gates start with the unique names dispatchers need.
local function default_name(surface)
  local planet = (surface.name:gsub("[-_]", " "):gsub("^%l", string.upper))
  local taken = {}
  for _, record in pairs(storage.gates) do
    if record.entity.valid and record.entity.surface == surface then
      taken[record.name] = true
    end
  end
  for _, stop in pairs(game.train_manager.get_train_stops({surface = surface})) do
    taken[stop.backer_name] = true
  end
  local index = 1
  while taken[planet .. " gate " .. index] do
    index = index + 1
  end
  return planet .. " gate " .. index
end

function Gate.get(unit_number)
  local record = storage.gates[unit_number]
  if record and record.entity.valid then
    return record
  end
end

local function place_barrier(record, name, dx, dy)
  local gate = record.entity
  local barrier = gate.surface.create_entity({
    name = name, position = {gate.position.x + CENTER + dx, gate.position.y + CENTER + dy},
    force = gate.force, create_build_effect_smoke = false
  })
  if barrier then
    barrier.destructible = false
  end
  return barrier
end

local function destroy_barrier(barrier)
  if barrier and barrier.valid then
    barrier.destroy()
  end
end

local function remove_barriers(record)
  for _, barrier in pairs(record.barriers or {}) do
    destroy_barrier(barrier)
  end
  record.barriers = nil
end

-- Places the barriers over the machinery, once; gates from before this layout get the new set.
local function sync_barriers(record)
  local barriers = record.barriers
  if barriers and not barriers.cabinet then
    remove_barriers(record)
    barriers = nil
  end
  if not barriers then
    barriers = {}
    for key, spec in pairs(BARRIERS) do
      barriers[key] = place_barrier(record, spec[1], spec[2], spec[3])
    end
    record.barriers = barriers
  end
end

-- The gate's circuit outputs: a hidden constant combinator on the gate, wired by script wires to the
-- Status post of its west circuit unit alone (scripts/radio.lua), on both colours, so the player reads
-- them there and they never mix with the gate's input.
local function output(record)
  local unit = record.output
  if unit and unit.valid then
    return unit
  end
  local gate = record.entity
  unit = gate.surface.create_entity({name = OUTPUT, position = gate.position, force = gate.force,
    create_build_effect_smoke = false})
  if not unit then
    return nil
  end
  unit.destructible = false
  -- A new combinator holds nothing: write every value afresh.
  record.shown_outputs = nil
  record.output = unit
  Radio.ensure(record)
  Radio.wire_output(record, unit)
  return unit
end

-- The gate's outputs, on its red wire: how long its connection has been open (slot 1), and its state
-- (slots 2 to 9): the ticks left of the kawoosh, the chevrons lit, whether it is dialing, connected, or
-- receiving, whether a train is being sent through it (scripts/railway.lua), so a circuit can wait for
-- the last carriage before it closes the gate, whether its iris is not fully open, and the ticks left
-- before a critical gate explodes. Written only when a value changes.
-- The IDC signal (a code the dialing gate sent across) was removed on 2026-12-21, a v2 idea (PLAN.md);
-- it sat in slot 9, which moved the critical countdown from slot 10 to slot 9. OLD_SLOTS clears what
-- a gate from before shows past the last slot (write_outputs).
local OLD_SLOTS = 10

local function write_outputs(record, now)
  local unit = output(record)
  if not unit then
    return
  end
  local connected = record.partner or record.incoming
  local values = {
    connected and record.connected_tick and (now - record.connected_tick) or 0,
    -- Counted down behind a closed iris too (kawoosh_held_until), so circuits can wait it out.
    math.max(0, (record.kawoosh_until or record.kawoosh_held_until or now) - now),
    record.chevron_lights and #record.chevron_lights or 0,
    record.dial_until and 1 or 0,
    connected and 1 or 0,
    record.incoming and 1 or 0,
    Gate.in_rail_transfer and Gate.in_rail_transfer(record) and 1 or 0,
    record.iris and record.iris.progress > 0 and 1 or 0,
    -- The ticks left before a critical gate explodes (Gate.go_critical).
    record.critical and math.max(0, record.critical - now) or 0,
  }
  local shown = record.shown_outputs
  local section
  -- Slots past the last, as a gate from before IDC's removal shows them, are cleared first, so a
  -- signal moving down a slot never meets its old copy. With no record of what is shown (a new
  -- combinator, or Gate.rebuild on a configuration change), they are cleared whatever they hold.
  for slot = #values + 1, OLD_SLOTS do
    if not shown or shown[slot] ~= nil then
      section = section or unit.get_or_create_control_behavior().get_section(1)
      section.clear_slot(slot)
      if shown then
        shown[slot] = nil
      end
    end
  end
  shown = shown or {}
  for slot, value in ipairs(values) do
    if shown[slot] ~= value then
      section = section or unit.get_or_create_control_behavior().get_section(1)
      if value ~= 0 then
        section.set_slot(slot, {value = slot == 1 and OPEN_TICKS or STATE_SIGNALS[slot], min = value})
      else
        section.clear_slot(slot)
      end
      shown[slot] = value
    end
  end
  record.shown_outputs = shown
end

-- The gate's heat store (bte-sgn-heat-store, prototypes/entities.lua): every finished gate has one,
-- on every planet, placed on first use. It fills only through its heat ports, and the gate draws
-- HEAT_DRAW from it all the time, worked out here from the ticks since the last look (1.4 GJ a degree:
-- HEAT_CAPACITY, the prototype's specific heat). Where entities need heating it decides whether the
-- gate is frozen; elsewhere it only makes the gate glow (show_glow) and holds heat for the base.
local HEAT_STORE = "bte-sgn-heat-store"
local HEAT_WARM, HEAT_COLD = 30, 15
local HEAT_DRAW, HEAT_CAPACITY = 5e6, 1.4e9
Gate.HEAT_WARM = HEAT_WARM
-- `holder` keeps the store (heat_store, heat_tick): a gate's record, or the footprint a site and its
-- assembling gate share (scripts/construction.lua), which hands its store to the gate built there.
local function heat_store(record, entity)
  local gate = entity or record.entity
  local now = game.tick
  local heat = record.heat_store
  if not (heat and heat.valid) then
    -- The store of the site and assembling gate this gate was built from, offered while it registers
    -- (scripts/construction.lua, finish).
    local offer = storage.heat_handover
    local key = gate.surface_index .. ":" .. gate.position.x .. ":" .. gate.position.y
    if offer and offer.key == key and offer.store and offer.store.valid then
      heat = offer.store
      record.heat_store, record.heat_tick = heat, offer.tick or now
      storage.heat_handover = nil
    else
      heat = gate.surface.create_entity({name = HEAT_STORE, position = gate.position, force = gate.force,
        create_build_effect_smoke = false})
      if not heat then
        return nil
      end
      heat.destructible = false
      record.heat_store, record.heat_tick = heat, now
    end
  end
  local elapsed = now - (record.heat_tick or now)
  if elapsed > 0 then
    record.heat_tick = now
    -- No write for a store already as cold as it gets: every idle gate off Aquilo.
    if heat.temperature > HEAT_COLD then
      heat.temperature = math.max(HEAT_COLD, heat.temperature - HEAT_DRAW * elapsed / 60 / HEAT_CAPACITY)
    end
  end
  return heat
end

-- The heat store of a site or a gate under construction, kept by `holder` (its footprint's entry in
-- storage.cold) and placed over `entity`; scripts/construction.lua freezes them by it.
Gate.heat_store = heat_store

-- Takes over `store` (with its heat) for the gate of `record`, built where it stood: the site's and
-- the assembling gate's, so heat piped in during construction stays in the finished gate.
function Gate.adopt_heat_store(record, store, tick)
  if not (store and store.valid) then
    return
  end
  if record.heat_store and record.heat_store.valid and record.heat_store ~= store then
    record.heat_store.destroy()
  end
  record.heat_store, record.heat_tick = store, tick or game.tick
end

-- Whether the gate is frozen now: only where entities need heating, by its heat store, warm at
-- HEAT_WARM or more.
function Gate.frozen_now(record)
  if record.can_freeze == false then
    return false
  end
  if record.can_freeze == nil then
    local planet = record.entity.surface.planet
    record.can_freeze = planet ~= nil and planet.prototype.entities_require_heating
    if not record.can_freeze then
      return false
    end
  end
  local heat = heat_store(record)
  return heat ~= nil and heat.temperature < HEAT_WARM
end

local function partner_of(record)
  return record.partner and Gate.get(record.partner)
end

-- Static geometry for an immovable gate, cached on the record so the frequent portal scan never
-- crosses into C++ for position or surface or allocates search tables.
local function geometry(record)
  if not record.search_filter or not record.count_filter or record.can_freeze == nil then
    local gate = record.entity
    local surface = gate.surface
    local planet = surface.planet
    local position = gate.position
    local cx, cy = position.x + CENTER, position.y + CENTER
    local ry = cy + RING_Z
    local area = {{cx - PORTAL_HALF_WIDTH, ry + PORTAL_BACK - SIDE_MARGIN}, {cx + PORTAL_HALF_WIDTH, ry + PORTAL_FRONT + SIDE_MARGIN}}
    record.unit_number = gate.unit_number
    record.surface = surface
    record.can_freeze = planet ~= nil and planet.prototype.entities_require_heating
    record.cx, record.cy = cx, cy
    record.center = {x = cx, y = ry - RING_Z}
    record.search_filter = {type = TRAVELLERS, area = area}
    record.count_filter = {type = TRAVELLERS, area = area, limit = 1}
  end
  return record.center
end

-- The hot gate (bte-sgn-gate-heat, prototypes/entities.lua): its hoses, conduits, feed cables, and
-- vents glowing as heat pipes do, and the address glyphs on its ring's track (scripts/ring.lua). Drawn over
-- every picture of the gate, on every planet. It fades in from 350 °C, about where a heat pipe starts
-- to glow, and is at full strength from 1,000 °C, the store's top. record.glow_fx is the drawing.
local GLOW_FROM, GLOW_FULL = 350, 1000
local function glow_level(temperature)
  return math.max(0, math.min(1, (temperature - GLOW_FROM) / (GLOW_FULL - GLOW_FROM)))
end
local function show_glow(record, level)
  local fx = record.glow_fx
  -- The glyphs turn with the ring's track, and glow with it (scripts/ring.lua).
  Ring.glow(record, level)
  if level <= 0.01 then
    if fx and fx.valid then
      fx.destroy()
    end
    record.glow_fx = nil
    return
  end
  local colour = {r = level, g = level, b = level, a = level}
  if fx and fx.valid then
    if record.glow_level ~= level then
      fx.color = colour
    end
    record.glow_level = level
    return
  end
  record.glow_level = level
  geometry(record)
  -- Above the top picture (bte-sgn-top, elevated-object), so the arch glows too.
  -- `tint`: draw_sprite ignores a `color` key, which drew a new glow at full strength until the next
  -- update set the object's colour (seen as a flash in the heat film).
  record.glow_fx = rendering.draw_sprite({sprite = "bte-sgn-gate-heat", target = {record.cx, record.cy},
    surface = record.surface, render_layer = "elevated-higher-object", tint = colour})
end

-- Every UPDATE_TICKS (control.lua): each gate's glow by its heat store, which this also places on a
-- gate that has none yet, on any planet. A critical gate's glow is drawn by heat() instead, every
-- update.
function Gate.update_glow()
  for _, record in pairs(storage.gates or {}) do
    if record.entity.valid and not record.critical then
      local store = heat_store(record)
      local level = store and glow_level(store.temperature) or 0
      if level > 0 or record.glow_fx then
        show_glow(record, level)
      end
    end
  end
end

local function center(record)
  return geometry(record)
end

-- The capacitor, placed (or replaced) on demand so gates from older versions get one too.
local function capacitor(record)
  if not (record.capacitor and record.capacitor.valid) then
    local gate = record.entity
    record.capacitor = gate.surface.create_entity({name = CAPACITOR, position = center(record), force = gate.force})
    record.capacitor.destructible = false
    record.capacitor_idle = nil
    if record.bank then
      record.bank.applied = nil
    end
  end
  return record.capacitor
end

-- Removes station mode's rails and stop (scripts/railway.lua), and any carriage on those rails first:
-- a rail cannot be removed from under one.
function Gate.remove_railway(record)
  record.exit_missing, record.exit_no_lane = nil, nil
  for _, rail in pairs(record.rails or {}) do
    if rail.valid then
      for _, car in pairs(rail.surface.find_entities_filtered({type = {"locomotive", "cargo-wagon", "fluid-wagon",
          "artillery-wagon", "infinity-cargo-wagon"}, area = rail.bounding_box})) do
        car.destroy()
      end
      rail.destroy()
    end
  end
  if record.station and record.station.valid then
    record.station.destroy()
  end
  for _, signal in pairs(record.signals or {}) do
    if signal.valid then
      signal.destroy()
    end
  end
  if record.entry_control and record.entry_control.valid then
    record.entry_control.destroy()
  end
  if storage.station_gates then
    local id = record.unit_number or (record.entity and record.entity.valid and record.entity.unit_number)
    if id then
      storage.station_gates[id] = nil
    end
  end
  record.rails, record.edge_rail, record.arrive_rail, record.arrive_direction, record.station = nil, nil, nil, nil, nil
  record.signals, record.exit_signal, record.entry_control, record.entry_open = nil, nil, nil, nil
  record.depart_filter, record.depart_edge_y = nil, nil
end

local function stop_transition(record)
  for _, fx in pairs(record.veil_fx or {}) do
    if fx.valid then
      fx.destroy()
    end
  end
  record.veil_fx = nil
end

local function remove_companions(record)
  Radio.destroy(record)
  Ring.destroy(record)
  -- Its console survives it; its lights must not (they are drawn on the console).
  ConsoleLights.clear(record)
  for _, pair in pairs(record.chevron_lights or {}) do
    for _, object in pairs(pair) do
      if object.valid then
        object.destroy()
      end
    end
  end
  if record.callout and record.callout.valid then
    record.callout.destroy()
  end
  record.chevron_lights, record.callout = nil, nil
  if record.iris_fx and record.iris_fx.valid then
    record.iris_fx.destroy()
  end
  if record.heat_fx and record.heat_fx.valid then
    record.heat_fx.destroy()
  end
  if record.glow_fx and record.glow_fx.valid then
    record.glow_fx.destroy()
  end
  record.heat_fx, record.glow_fx = nil, nil
  if record.heat_store and record.heat_store.valid then
    record.heat_store.destroy()
  end
  record.heat_store, record.heat_tick = nil, nil
  if record.lightning and record.lightning.valid then
    record.lightning.destroy()
  end
  record.lightning = nil
  -- An empty fitting site goes with its gate; one holding materials stays, an ordinary chest, so they
  -- are not lost.
  if record.iris_site and record.iris_site.valid and record.iris_site.get_inventory(defines.inventory.chest).is_empty() then
    record.iris_site.destroy()
  end
  record.iris_fx, record.iris_site = nil, nil
  if record.output and record.output.valid then
    record.output.destroy()
  end
  record.output, record.shown_outputs = nil, nil
  Gate.remove_railway(record)
  if record.capacitor and record.capacitor.valid then
    record.capacitor.destroy()
  end
  stop_transition(record)
  -- Render objects of earlier versions (lights_high) go too.
  for _, key in pairs({"body", "top", "veil", "veil_top", "veil_light", "lights", "lights_high", "map"}) do
    if record[key] and record[key].valid then
      record[key].destroy()
    end
  end
  record.capacitor, record.capacitor_idle = nil, nil
  record.body, record.lights, record.lights_high, record.lights_state, record.top = nil, nil, nil, nil, nil
  record.veil, record.veil_top, record.veil_light, record.map = nil, nil, nil, nil
end

-- The gate's store is a power bank (scripts/power_bank.lua, the original, which Stargate copies; see
-- docs/power.md): charged through the capacitor, leaking 0.5 % of its size a second, with an
-- adaptive request. Opening spends 80 % of a full store; the rest is the reserve the upkeep runs
-- from while the network refills it. While a closed gate is not charging, its capacitor is zeroed
-- once and its exponential leak is evaluated analytically on demand (decay_from), so inactive gates
-- leave storage.active_gates on the next tick instead of ticking for an hour until empty.
local DECAY_PER_TICK = 1 - PowerBank.LEAK_PER_SECOND / 60
local VEIL_FORM_TICKS = 120

-- open means passage is available. These deadlines survive saving mid-startup.
function Gate.starting(record)
  return record.dial_until ~= nil or (not record.open and record.veil_from ~= nil)
end

local function sync_decay(store)
  local from = store.decay_from
  if from then
    local now = game.tick
    local dt = now - from
    if dt > 0 then
      local next_charge = (store.charge or 0) * (DECAY_PER_TICK ^ dt)
      store.charge = next_charge < 1 and 0 or next_charge
      store.received = 0
      store.delivered_ticks = (store.delivered_ticks or 0) + dt
    end
    store.decay_from = (store.charge or 0) > 0 and now or nil
    store.tick = now
  end
  return store
end

local function bank(record)
  local store = record.bank
  if not store then
    -- Gates from before the bank kept their charge on the record.
    store = {charge = record.charge or 0}
    record.bank = store
    record.charge, record.request, record.step, record.applied, record.received = nil, nil, nil, nil, nil
    record.hold_until, record.charge_tick = nil, nil
  elseif store.decay_from then
    sync_decay(store)
  end
  return store
end

-- One tick of an active gate's power: a gate that is switched off, or closed by its circuit,
-- charges only if set to keep charged; otherwise its capacitor is zeroed once and its decay runs
-- analytically via decay_from, so both direct and idle gates leave storage.active_gates immediately.
local OPTIONS = {}
local function collect(id, record, active)
  local spec = power()
  local cap = spec.capacity
  -- record.ready is the switch and circuit condition as apply() last read them, every few ticks.
  -- A frozen gate (Aquilo, unheated) does not charge at all; its store leaks down.
  local charging = (record.keep_charged and not record.frozen) or record.ready
  local load = record.open and spec.upkeep or 0
  local refill = record.open and spec.refill or spec.charge_rate
  local options = OPTIONS
  local store = bank(record)
  options.capacity, options.load = cap, load
  options.max_draw = charging and PowerBank.max_draw(cap, load, refill) or 0
  -- The ignition pulse comes from storage alone. While the veil forms the grid
  -- may cover leakage; normal upkeep and refilling begin when passage opens.
  if record.dial_until then options.max_draw = 0
  elseif record.veil_from and not record.open then options.max_draw = PowerBank.leak(store.charge or 0) end
  if store.direct then
    -- The engine draws the steady need (PowerBank.enter_direct) and Gate.check_power watches it; a
    -- change of state, or opening spending the store, ends that.
    if store.direct == PowerBank.direct_need(options) and store.charge >= cap * FULL then
      active[id] = nil
      return
    end
    PowerBank.leave_direct(store, record.capacitor)
    record.capacitor_idle = nil
  end
  if not charging and not record.open then
    if not record.capacitor_idle then
      local unit = capacitor(record)
      PowerBank.tick(store, unit, options)
      record.capacitor_idle = true
    end
    if (store.charge or 0) >= 1 then
      store.decay_from = game.tick
    else
      store.charge, store.decay_from = 0, nil
    end
    active[id] = nil
    return
  end
  store.decay_from = nil
  record.capacitor_idle = nil
  local unit = capacitor(record)
  local requested = store.applied or 0
  local delivered = PowerBank.tick(store, unit, options) * 60
  if delivered == 0 and not record.open and not Gate.starting(record) and not unit.is_connected_to_electric_network() then
    record.offgrid = true
    if (store.charge or 0) >= 1 then
      store.decay_from = game.tick
    else
      store.charge, store.decay_from = 0, nil
    end
    active[id] = nil
    return
  end
  -- The first open ticks draw on the reserve while the adaptive request climbs
  -- from leakage to upkeep. A grid meeting those requests is not in brownout.
  -- Judge the request that produced this delivery, not the next tick's request.
  if record.upkeep_ramping and (delivered >= spec.upkeep * 0.999
      or delivered < math.min(spec.upkeep, requested) * 0.999) then
    record.upkeep_ramping = nil
  end
  if PowerBank.ready_for_direct(store, options) then
    PowerBank.enter_direct(store, unit, PowerBank.direct_need(options), cap)
    active[id] = nil
  end
end

-- Once a second: compares what each network's capacitors drew, from its flow statistics, with what
-- the gates' banks assumed (PowerBank.expected), and charges any shortfall to the direct banks there,
-- returning them to the adaptive request. The statistics are per network and prototype, so the
-- gates of one network are judged together: in a shortage the engine gives each the same share.
-- A network seen for the first time, or after it changed, is only measured, not judged.
local function network_statistics(record)
  local sub = record.capacitor and record.capacitor.electric_network
  return sub and sub.parent_network.statistics
end

function Gate.check_power()
  local networks = {}
  for _, record in pairs(storage.gates) do
    local store = record.bank
    if store and record.entity.valid and record.capacitor and record.capacitor.valid then
      local id = record.capacitor.electric_network_id
      if not id then
        -- Off every network: it draws nothing, so it cannot stay direct.
        PowerBank.expected(store)
        if store.direct then
          PowerBank.leave_direct(store, record.capacitor)
          record.capacitor_idle = nil
          wake(record)
        end
      else
        local network = networks[id] or {records = {}, expected = 0, direct = 0}
        networks[id] = network
        local joules = PowerBank.expected(store)
        network.records[#network.records + 1] = {record = record, joules = joules}
        network.expected = network.expected + joules
        if store.direct then
          network.direct = network.direct + joules
          network.any_direct = true
        end
      end
    end
  end
  local counts = {}
  for id, network in pairs(networks) do
    local stats = network_statistics(network.records[1].record)
    local count = stats and stats.get_input_count(CAPACITOR)
    counts[id] = count
    local last = storage.power_counts and storage.power_counts[id]
    if network.any_direct and count and last then
      local missing = network.expected - (count - last)
      -- Smart banks' figures are exact, so what is missing is the direct banks'; a tick's worth of
      -- timing slack is allowed.
      if missing > network.direct / 60 + 1e3 then
        for _, entry in pairs(network.records) do
          local store = entry.record.bank
          if store.direct then
            PowerBank.shortfall(store, entry.record.capacitor, missing * entry.joules / network.direct)
            entry.record.capacitor_idle = nil
            wake(entry.record)
          end
        end
      end
    elseif network.any_direct and not count then
      for _, entry in pairs(network.records) do
        if entry.record.bank.direct then
          PowerBank.leave_direct(entry.record.bank, entry.record.capacitor)
          entry.record.capacitor_idle = nil
          wake(entry.record)
        end
      end
    end
  end
  storage.power_counts = counts
end

-- Runs every tick: advances only the gates whose banks are actively charging or leaking down.
function Gate.collect()
  local active = active_gates()
  if not next(active) then
    return
  end
  for id, record in pairs(active) do
    if record.entity.valid then
      collect(id, record, active)
    else
      active[id] = nil
    end
  end
end

-- Lightning (prototypes/lightning.lua): a hidden attractor takes the strikes near the gate and keeps
-- all of each one, 1 GJ from Space Age's lightning. It stands LIGHTNING_BACK tiles behind the gate's
-- centre, so the bolt's ground sparks fall behind the gate, and the prototype's strike offset draws the
-- bolt down onto the top chevron. It is on no electric network: every UPDATE_TICKS this moves what it
-- caught into the capacitor bank, up to full; a full or frozen bank takes nothing and the rest is lost. Placed
-- on demand on every planet, so gates from older versions get one, and any planet with lightning works.
local LIGHTNING = "bte-sgn-lightning"
local LIGHTNING_BACK = 12
local function attractor(record)
  local unit = record.lightning
  if not (unit and unit.valid) then
    local gate = record.entity
    local c = center(record)
    unit = gate.surface.create_entity({name = LIGHTNING, position = {c.x, c.y - LIGHTNING_BACK},
      force = gate.force, create_build_effect_smoke = false})
    if not unit then
      return nil
    end
    unit.destructible = false
    record.lightning = unit
  end
  return unit
end

function Gate.update_lightning()
  for id, record in pairs(storage.gates or {}) do
    if record.entity.valid then
      local unit = attractor(record)
      local caught = unit and unit.energy or 0
      if caught > 0 then
        unit.energy = 0
        local store = bank(record)
        -- A bank in direct mode is full (PowerBank.enter_direct). A frozen gate does not charge, from
        -- lightning or the grid (collect).
        if not store.direct and not record.frozen then
          local cap = capacity()
          store.charge = math.min(cap, (store.charge or 0) + caught)
          -- An idle gate's charge decays analytically from decay_from (sync_decay, already run by bank).
          if not active_gates()[id] then
            store.decay_from = game.tick
          end
        end
      end
    end
  end
end

-- Empties the store, wakes the bank, and returns what arrived from the network in the last update.
function Gate.take_charge(record)
  local store = bank(record)
  store.charge = 0
  store.decay_from = nil
  if store.direct then
    PowerBank.leave_direct(store, record.capacitor)
  end
  record.capacitor_idle = nil
  wake(record)
  return store.received or 0
end

-- Whether an open gate's store is draining: the network gave less than the upkeep last tick.
function Gate.short_of_power(record)
  return record.open and not record.upkeep_ramping and (bank(record).received or 0) * 60 < power().upkeep * 0.999
end

-- What the gate draws from the network, in watts, split by use: the open portal's upkeep, the
-- store's leak, and charging. The draw covers the upkeep first and
-- the leak next; what is left charges the store. Averaged since the last call (a direct bank draws
-- its steady need), and kept for the rest of the tick so every open window shows the same figures.
function Gate.power_flow(record)
  local flow = record.flow
  if flow and flow.tick == game.tick then
    return flow
  end
  local store = bank(record)
  local drawn = PowerBank.delivered(store)
  if store.direct then
    drawn = store.direct
  end
  local upkeep = math.min(drawn, record.open and power().upkeep or 0)
  local leak = math.min(drawn - upkeep, PowerBank.leak(store.charge or 0))
  flow = {tick = game.tick, upkeep = upkeep, leak = leak, charging = math.max(0, drawn - upkeep - leak)}
  record.flow = flow
  return flow
end

-- The store's fill, 0 to 1.
function Gate.charge(record)
  return (bank(record).charge or 0) / capacity()
end

-- Whether a red or green wire reaches the gate: the window shows the circuit condition only then.
-- Whether a player wired the gate: its Control post (scripts/radio.lua), which script wires join to
-- the gate's connectors, or the gate itself, wired before no wire reached it (prototypes/entities.lua,
-- circuit_wire_max_distance). Script wires do not count.
function Gate.wired(record)
  if Radio.control_wired(record) then
    return true
  end
  local entity = record.entity
  for _, id in pairs({defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green}) do
    local connector = entity.get_wire_connector(id, false)
    if connector then
      for _, connection in pairs(connector.connections) do
        if connection.origin ~= defines.wire_origin.script then
          return true
        end
      end
    end
  end
  return false
end

-- Whether the circuit condition, if the gate uses one, lets it open. A condition left on a gate whose
-- wires were removed is ignored rather than read against no signals.
function Gate.circuit_allows(record)
  local behavior = record.entity.get_control_behavior()
  return not (behavior and behavior.circuit_enable_disable and behavior.disabled and Gate.wired(record))
end

-- Ground layouts each have cyan, alarm and frozen variations, then one unlit variation per layout
-- and one yellow (starting up) variation per layout (prototypes/entities.lua). The top companion has
-- the same five states.
-- Open/close changes the veil alone; the wall under the fading surface never changes layer.
local LAYOUT = {single = 1, right = 2, left = 3}
local function show_body(record, red, dark, starting)
  local layout = LAYOUT[record.railway] or 0
  local state = record.frozen and 3 or dark and 4 or starting and 5 or red and 2 or 1
  local variation = state == 4 and 13 + layout or state == 5 and 17 + layout or 3 * layout + state
  for key, name in pairs({body = BODY, top = TOP}) do
    local entity = record[key]
    -- Earlier versions kept a render object under `top`.
    if entity and entity.valid and entity.object_name ~= "LuaEntity" then
      entity.destroy()
      entity = nil
    end
    if not (entity and entity.valid) then
      for _, old in pairs({"lights", "lights_high"}) do
        if record[old] and record[old].valid then
          record[old].destroy()
        end
        record[old] = nil
      end
      record.lights_state = nil
      local gate = record.entity
      local c = center(record)
      entity = gate.surface.create_entity({
        name = name, position = {c.x, c.y + RING_Z}, force = gate.force, create_build_effect_smoke = false
      })
      entity.destructible = false
      record[key] = entity
    end
    local wanted = key == "body" and variation or state
    if entity.graphics_variation ~= wanted then
      entity.graphics_variation = wanted
    end
  end
end

-- Plays the portal forming or collapsing once (prototypes/entities.lua: opening forward over 128
-- ticks, closing as the same 15 frames in reverse over 72 ticks).
local TRANSITIONS = {opening = {frames = 16, ticks = 128}, closing = {frames = 15, ticks = 72}}
local function play_transition(record, name)
  stop_transition(record)
  local spec = TRANSITIONS[name]
  local speed = spec.frames / spec.ticks
  record.veil_fx = {
    rendering.draw_animation({
      animation = "bte-sgn-" .. name, target = record.entity, surface = record.entity.surface,
      render_layer = "elevated-higher-object", animation_speed = speed,
      -- Starts on the first frame whatever the tick.
      animation_offset = (spec.frames - (game.tick * speed) % spec.frames) % spec.frames,
      time_to_live = spec.ticks
    })
  }
end

-- The open portal's veil (prototypes/entities.lua): two companions on the ring's line, its back
-- part under every entity and its front part over them all, present only while open, once
-- the opening animation has played (record.veil_from); closing plays its collapse instead.
local function shows(record)
  return record.open or record.receiving
end

local function show_veil(record, was_visible)
  local visible = shows(record) or record.veil_from ~= nil
  if visible and not was_visible then
    play_transition(record, "opening")
  elseif was_visible and not visible then
    play_transition(record, "closing")
  end
  for key, name in pairs(VEIL) do
    local entity = record[key]
    if shows(record) and game.tick >= (record.veil_from or 0) and not (entity and entity.valid) then
      local gate = record.entity
      local c = center(record)
      entity = gate.surface.create_entity({
        name = name, position = {c.x, c.y + RING_Z}, force = gate.force, create_build_effect_smoke = false
      })
      entity.destructible = false
      -- The variation whose loop shows its first frame now (its frame is the tick's, at
      -- VEIL_FRAMES / VEIL_TICKS a tick), which the opening's last frame leads into; the opening
      -- itself stops here, so the two never overlap.
      entity.graphics_variation = math.floor(game.tick * VEIL_FRAMES / VEIL_TICKS) % VEIL_FRAMES + 1
      record[key] = entity
      stop_transition(record)
    elseif not shows(record) and entity then
      if entity.valid then
        entity.destroy()
      end
      record[key] = nil
    end
  end
end

local function smoothstep(t) return t * t * (3 - 2 * t) end

-- Crest as the aperture fills, then ease into the steady cyan pool.
local function veil_intensity(settles_at, now)
  if not settles_at then return VEIL_LIGHT.intensity end
  local t = math.max(0, math.min(1, 1 - (settles_at - now) / VEIL_FORM_TICKS))
  local crest, peak = 0.8, 0.70
  if t <= crest then return peak * smoothstep(t / crest) end
  return peak + (VEIL_LIGHT.intensity - peak) * smoothstep((t - crest) / (1 - crest))
end

local function veil_glow(record, now)
  local light = record.veil_light
  if record.veil_from or shows(record) then
    local intensity = veil_intensity(record.veil_from, now)
    if light and light.valid then
      light.intensity = intensity
      return
    end
    local c = center(record)
    record.veil_light = rendering.draw_light({sprite = VEIL_LIGHT.sprite, scale = VEIL_LIGHT.scale,
      intensity = intensity, color = VEIL_LIGHT.color, surface = record.entity.surface,
      target = {c.x, c.y + RING_Z - VEIL_LIGHT_UP}})
  elseif light then
    if light.valid then
      light.destroy()
    end
    record.veil_light = nil
  end
end

-- The gate's picture on the map: the icon's model over its 14x14 footprint (256 px at 32 px a tile
-- is 8 tiles, so scale 1.75), with the veil while open. Map view shows no entity sprites. On the
-- lowest layer, so the station's train stop icon stays on top (the default `arrow` layer covered it).
local MAP_SCALE = 14 / 8
local function show_map(record)
  local sprite = shows(record) and "bte-sgn-map-open" or "bte-sgn-map"
  local map = record.map
  if not (map and map.valid) then
    record.map = rendering.draw_sprite({sprite = sprite, target = center(record), surface = record.entity.surface,
      x_scale = MAP_SCALE, y_scale = MAP_SCALE, render_mode = "chart", render_layer = "zero"})
  else
    if map.sprite ~= sprite then
      map.sprite = sprite
    end
    -- Gates drawn before the layer was set.
    if map.render_layer ~= "zero" then
      map.render_layer = "zero"
    end
  end
end

-- Read once per load: prototypes cannot change while the game runs, and reading mod-data converts
-- the whole table each time.
local dialing_data
local function dialing()
  dialing_data = dialing_data or prototypes.mod_data["bte-sgn-dialing"].data
  return dialing_data
end

-- The planet a gate stands on, or nil on a surface that is not a planet. A gate never moves, so it
-- is cached on the record (false for no planet).
local function planet_of(record)
  if record.planet_name == nil then
    local planet = record.entity.valid and record.entity.surface.planet
    record.planet_name = planet and planet.name or false
  end
  return record.planet_name or nil
end
Gate.planet_of = planet_of

-- Whether a gate on `planet`, other than `except`, holds a connection (dialing out or receiving). A
-- planet has one active gate at a time ("Watergate"); the network is shared by every force.
local function planet_busy(planet, except)
  for _, other in pairs(storage.gates) do
    if other ~= except and (other.partner or other.incoming) and other.entity.valid and planet_of(other) == planet then
      return true
    end
  end
  return false
end
Gate.planet_busy = planet_busy

-- The DHD linked to the gate (scripts/dhd.lua keeps storage.dhds and record.dhd), if it is valid.
-- Read here directly: scripts/dhd.lua requires this module.
local function dhd_of(record)
  local entry = record.dhd and storage.dhds and storage.dhds[record.dhd]
  if entry and entry.entity.valid and entry.gate == record.entity.unit_number then
    return entry.entity
  end
  return nil
end

-- Whether the gate dials with a DHD: linked, and not frozen.
local function dials_with_dhd(record)
  local dhd = dhd_of(record)
  return dhd ~= nil and not dhd.frozen
end
Gate.dials_with_dhd = dials_with_dhd

-- The gate every dial to `planet` reaches, of any force: the oldest gate whose circuit input carries
-- the Primary signal above 0 (PLAN.md, "Automation"); without one, the oldest gate with a linked,
-- unfrozen DHD; without any, the oldest gate. "Oldest" is the lowest unit number, so the one built
-- first. A frozen DHD works like none. A player picks the receiving gate by circuit, so a planet with
-- a rail gate and a belt gate can switch between them.
local PRIMARY_SIGNAL = {type = "virtual", name = "bte-sgn-primary"}
local function rank(record)
  local claimed = record.entity.get_signal(PRIMARY_SIGNAL, defines.wire_connector_id.circuit_red,
    defines.wire_connector_id.circuit_green) > 0
  return (claimed and 2 or 0) + (dials_with_dhd(record) and 1 or 0)
end
function Gate.primary(planet)
  local best, best_rank
  for id, other in pairs(storage.gates) do
    if other.entity.valid and planet_of(other) == planet then
      local r = rank(other)
      if not best or r > best_rank or (r == best_rank and id < best.entity.unit_number) then
        best, best_rank = other, r
      end
    end
  end
  return best
end

local WIRES = {defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green}
-- The dial target of a gate with a test link (record.test_partner, set only by the runtime tests'
-- remote interface): it dials that gate directly, skipping the planet rules.
local TEST_LINK = "<test link>"
Gate.TEST_LINK = TEST_LINK
local GLYPH_PREFIX = "bte-sgn-glyph-"

-- The planet the gate dials. A wired gate reads its circuit input first: a planet signal (the
-- strongest positive one, ties by name), else glyph signals whose values give their chevron (1 to 6)
-- and that spell a planet's six coordinates. Otherwise the planet chosen in its window.
function Gate.dial_target(record)
  if record.test_partner then
    return TEST_LINK
  end
  if Gate.wired(record) then
    local signals = record.entity.get_signals(WIRES[1], WIRES[2])
    if signals then
      local best, best_count, glyphs = nil, 0, {}
      for _, signal in pairs(signals) do
        local id, count = signal.signal, signal.count
        if id.type == "space-location" then
          if count > 0 and Addresses.of_planet(id.name)
              and (count > best_count or (count == best_count and id.name < best)) then
            best, best_count = id.name, count
          end
        elseif id.type == "virtual" and count >= 1 and count <= 6 and id.name:sub(1, #GLYPH_PREFIX) == GLYPH_PREFIX then
          glyphs[count] = tonumber(id.name:sub(#GLYPH_PREFIX + 1))
        end
      end
      if best then
        return best
      end
      local planet = Addresses.from_coordinates(glyphs)
      if planet then
        return planet
      end
    end
  end
  return record.target
end

-- How far the jet reaches, as a share of kawoosh_reach, a share `elapsed` (0 to 1) into the kawoosh.
local function kawoosh_extent(elapsed)
  if elapsed < KAWOOSH_BURST then
    return 1 - (1 - elapsed / KAWOOSH_BURST) ^ KAWOOSH_EASE
  elseif elapsed < KAWOOSH_HOLD then
    return 1
  end
  return math.max(0, 1 - ((elapsed - KAWOOSH_HOLD) / (1 - KAWOOSH_HOLD)) ^ 2.1)
end
Gate.kawoosh_extent = kawoosh_extent

-- The kawoosh's zone at a gate: up to kawoosh_reach tiles (times `extent`, default 1) forward of the
-- ring plane, as wide as the portal.
local function kawoosh_area(record, extent)
  geometry(record)
  local ry = record.cy + RING_Z
  return {{record.cx - PORTAL_HALF_WIDTH, ry}, {record.cx + PORTAL_HALF_WIDTH, ry + dialing().kawoosh_reach * (extent or 1)}}
end
Gate.kawoosh_area = kawoosh_area

-- Kills one victim of the kawoosh, and the characters riding in it: a vehicle's or carriage's dying
-- would only throw them out. A player driving by remote (get_driver gives a LuaPlayer, not a
-- character) is left alone: their body is elsewhere, and the dying vehicle ejects them. Items on the
-- ground have no health and are removed.
local function kill_one(entity)
  if not entity.valid or entity.name:sub(1, 8) == "bte-sgn-" then
    return
  end
  local seats = KAWOOSH_SEATS[entity.type]
  if seats then
    -- get_driver and get_passenger raise on anything but a vehicle; only cars and Spidertrons have a
    -- passenger seat.
    for _, rider in pairs({entity.get_driver(), seats == 2 and entity.get_passenger() or nil}) do
      if rider.object_name == "LuaEntity" and rider.valid and rider.type == "character" then
        rider.die()
      end
    end
  end
  if not entity.valid then
    return
  end
  if entity.is_entity_with_health and entity.health then
    entity.die()
  else
    entity.destroy({raise_destroy = true})
  end
end

-- Kills a victim; a carriage takes its whole train with it, so no wrecked half stays on the lane.
local function kawoosh_kill(entity)
  if entity.valid and KAWOOSH_SEATS[entity.type] and entity.type ~= "car" and entity.type ~= "spider-vehicle" and entity.train then
    for _, carriage in pairs(entity.train.carriages) do
      kill_one(carriage)
    end
  else
    kill_one(entity)
  end
end

-- The kawoosh's picture at a gate: its animation (prototypes/entities.lua, KAWOOSH_FRAMES frames)
-- over the kawoosh_ticks it lasts, and a cyan light over its zone so it shows at night.
local KAWOOSH_FRAMES = 36
local function show_kawoosh(record)
  local ticks = dialing().kawoosh_ticks
  local speed = KAWOOSH_FRAMES / ticks
  local animation = rendering.draw_animation({
    animation = "bte-sgn-kawoosh", target = record.entity, surface = record.entity.surface,
    render_layer = "explosion", animation_speed = speed,
    -- Starts on the first frame whatever the tick.
    animation_offset = (KAWOOSH_FRAMES - (game.tick * speed) % KAWOOSH_FRAMES) % KAWOOSH_FRAMES,
    time_to_live = ticks
  })
  local area = kawoosh_area(record)
  local light = rendering.draw_light({sprite = "utility/light_medium", surface = record.entity.surface, scale = 6,
    intensity = 0.8, color = {0.35, 0.75, 1}, target = {record.cx, (area[1][2] + area[2][2]) / 2}, time_to_live = ticks})
  record.kawoosh_fx = {animation, light}
end

-- Ends a gate's kawoosh at once, picture and all: its connection broke during it.
local function stop_kawoosh(record)
  for _, object in pairs(record.kawoosh_fx or {}) do
    if object.valid then
      object.destroy()
    end
  end
  record.kawoosh_until, record.kawoosh_from, record.kawoosh_fx = nil, nil, nil
  record.kawoosh_held_until = nil
end

local VICTIM_TYPES = {}
for _, name in pairs(KAWOOSH_VICTIMS) do
  VICTIM_TYPES[name] = true
end
-- Buildings with no item to place them that the kawoosh still destroys (agreed 2026-12-19): rocks and
-- ruins (simple-entity), nests, and worms, when the map generator places them (an autoplace
-- specification), so another mod's hidden part of these types is spared. Landmines are not buildings
-- to the engine (is_building), so doomed_building names them; they are placed from an item.
local WILD_BUILDINGS = {["simple-entity"] = true, ["unit-spawner"] = true, turret = true}

-- Whether the kawoosh destroys a building of this prototype: anything placed from an item (a
-- player's building), and WILD_BUILDINGS. Other mods' hidden parts have no item, and are spared,
-- since nothing could rebuild them. Cached by name: prototypes cannot change while the game runs.
local building_cache = {}
local function doomed_building(entity)
  local name = entity.name
  local doomed = building_cache[name]
  if doomed == nil then
    local prototype = entity.prototype
    local items = prototype.items_to_place_this
    local wild = WILD_BUILDINGS[prototype.type] and prototype.autoplace_specification ~= nil
    doomed = (prototype.is_building or prototype.type == "land-mine")
      and (wild or (items ~= nil and #items > 0)) or false
    building_cache[name] = doomed
  end
  return doomed and entity.destructible
end

-- One pass of the kawoosh at a gate while it lasts (record.kawoosh_until): the moving things first,
-- then the buildings, so a carriage is never left behind by the rail it stands on. Ghosts, corpses
-- (a dead engineer's inventory), ore, trees, cliffs, and the like are left.
local function kawoosh(record, now)
  if not (record.kawoosh_until and now <= record.kawoosh_until) then
    record.kawoosh_until, record.kawoosh_from, record.kawoosh_fx = nil, nil, nil
    return
  end
  local from = record.kawoosh_from or now
  local extent = kawoosh_extent((now - from) / math.max(1, dialing().kawoosh_ticks))
  if extent <= 0 then
    return
  end
  local buildings = {}
  for _, entity in pairs(record.surface.find_entities_filtered({area = kawoosh_area(record, extent)})) do
    if entity.valid then
      if VICTIM_TYPES[entity.type] then
        kawoosh_kill(entity)
      elseif entity.name:sub(1, 8) ~= "bte-sgn-" and doomed_building(entity) then
        buildings[#buildings + 1] = entity
      end
    end
  end
  for _, entity in pairs(buildings) do
    kawoosh_kill(entity)
  end
end
Gate.kawoosh = kawoosh
Gate.kill = kawoosh_kill
-- One entity and its riders, never the rest of its train.
Gate.kill_one = kill_one

-- The iris (PLAN.md, "Iris and IDC"): built at a fitting site behind the gate (Gate.start_iris_site),
-- then fitted for good (Gate.fit_iris). It closes
-- while its window says so or while the gate's circuit input carries the Iris signal above 0, taking
-- IRIS_TICKS to close or open. record.iris = {closed = window setting, progress = 0 open to 1 closed,
-- tick = last update, frame = the picture's frame last drawn}. Fully closed at the lock, it blocks the gate's kawoosh; not fully open, the gate
-- sends nothing and whatever arrives through it dies (scripts/transfer.lua, scripts/railway.lua).
local IRIS_TICKS = 90
local IRIS_FRAMES = 24
local IRIS_SIGNAL = {type = "virtual", name = "bte-sgn-iris"}
Gate.IRIS_TICKS = IRIS_TICKS

-- Building the iris (prototypes/iris.lua, "bte-sgn-iris" mod data): the gate window places a fitting
-- site, a chest behind the gate's back edge (record.iris_site). Once its filtered slots hold the whole
-- bill, its contents are used up and the iris builds for build_ticks (record.iris_build, the tick it is
-- done), then Gate.fit_iris fits it for good. Mining the site cancels, returning what was delivered.
-- Prototype data, read once per session (it cannot change while the game runs).
local iris_bill_data
local function iris_bill()
  iris_bill_data = iris_bill_data or prototypes.mod_data["bte-sgn-iris"].data
  return iris_bill_data
end

function Gate.start_iris_site(record)
  if record.iris or record.iris_build or (record.iris_site and record.iris_site.valid) then
    return nil
  end
  geometry(record)
  local gate = record.entity
  local position = {record.cx, gate.position.y - 6.5}
  -- A site left standing, still holding materials, when an earlier gate here was lost is taken over.
  local site = gate.surface.find_entities_filtered({name = "bte-sgn-iris-site", position = position, radius = 0.5,
    force = gate.force, limit = 1})[1]
  if not site then
    if not gate.surface.can_place_entity({name = "bte-sgn-iris-site", position = position, force = gate.force}) then
      return nil
    end
    site = gate.surface.create_entity({name = "bte-sgn-iris-site", position = position, force = gate.force})
    if not site then
      return nil
    end
  end
  -- Not destroyed with what it holds, by the overload's blast or anything else; it can only be mined.
  site.destructible = false
  local inventory = site.get_inventory(defines.inventory.chest)
  for _, requirement in ipairs(iris_bill().requirements) do
    for slot = requirement.first_slot, requirement.first_slot + requirement.slots - 1 do
      inventory.set_filter(slot, {name = requirement.name, quality = "normal", comparator = ">="})
    end
  end
  record.iris_site = site
  return site
end

-- How far the iris's build is, 0 to 1, or nil while none is building.
function Gate.iris_build_share(record, now)
  if not record.iris_build then
    return nil
  end
  local ticks = iris_bill().build_ticks
  return math.max(0, math.min(1, 1 - (record.iris_build - (now or game.tick)) / ticks))
end

local function build_iris(record, now)
  local site = record.iris_site
  if site and not site.valid then
    record.iris_site = nil
  elseif site then
    local counts = {}
    for _, item in pairs(site.get_inventory(defines.inventory.chest).get_contents()) do
      counts[item.name] = (counts[item.name] or 0) + item.count
    end
    local complete = true
    for _, requirement in ipairs(iris_bill().requirements) do
      complete = complete and (counts[requirement.name] or 0) >= requirement.amount
    end
    if complete then
      -- Anything beyond the bill is spilled beside the site, not lost with it.
      local needed = {}
      for _, requirement in ipairs(iris_bill().requirements) do
        needed[requirement.name] = requirement.amount
      end
      -- The lowest quality is used first and better items are returned.
      local contents = site.get_inventory(defines.inventory.chest).get_contents()
      table.sort(contents, function(a, b)
        return prototypes.quality[a.quality or "normal"].level < prototypes.quality[b.quality or "normal"].level
      end)
      for _, item in pairs(contents) do
        local used = math.min(item.count, needed[item.name] or 0)
        needed[item.name] = (needed[item.name] or 0) - used
        if item.count > used then
          site.surface.spill_item_stack({position = site.position, stack = {name = item.name, count = item.count - used,
            quality = item.quality}, enable_looted = false, allow_belts = false})
        end
      end
      site.destroy()
      record.iris_site, record.iris_build = nil, now + iris_bill().build_ticks
    end
  end
  if record.iris_build and now >= record.iris_build then
    record.iris_build = nil
    Gate.fit_iris(record)
  end
end

function Gate.fit_iris(record)
  if record.iris then
    return false
  end
  record.iris = {closed = false, progress = 0, tick = game.tick}
  return true
end

function Gate.set_iris_closed(record, closed)
  if record.iris then
    record.iris.closed = closed == true
  end
end

-- Whether the iris lets anything through: none fitted, or fully open.
function Gate.iris_open(record)
  return record.iris == nil or record.iris.progress <= 0
end

-- Whether the iris is fully closed, so it blocks the kawoosh.
function Gate.iris_closed(record)
  return record.iris ~= nil and record.iris.progress >= 1
end

-- What the iris is moving to: the window's setting, or the circuit's Iris signal above 0.
local function iris_wanted(record)
  local iris = record.iris
  local held = record.kawoosh_held_until
  if held then
    if game.tick <= held then
      return 1
    end
    record.kawoosh_held_until = nil
  end
  if iris.closed then
    return 1
  end
  local entity = record.entity
  local value = entity.get_signal(IRIS_SIGNAL, defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green)
  return value > 0 and 1 or 0
end

-- Moves the iris towards what is wanted, and shows it: a held frame of bte-sgn-iris, picked by progress.
-- The first frame, fully open, still shows the bezel, so a fitted iris is seen. Drawn over the veil
-- ("wires-above"): the veil's front and the transitions draw on elevated-higher-object.
local function update_iris(record, now)
  if record.iris_site or record.iris_build then
    build_iris(record, now)
  end
  local iris = record.iris
  if not iris then
    return
  end
  local wanted = iris_wanted(record)
  local step = (now - (iris.tick or now)) / IRIS_TICKS
  iris.tick = now
  if iris.progress < wanted then
    iris.progress = math.min(wanted, iris.progress + step)
  elseif iris.progress > wanted then
    iris.progress = math.max(wanted, iris.progress - step)
  end
  local fx = record.iris_fx
  local frame = math.floor(iris.progress * (IRIS_FRAMES - 1) + 0.5)
  if fx and fx.valid and iris.frame == frame then
    return
  end
  iris.frame = frame
  if not (fx and fx.valid) then
    fx = rendering.draw_animation({animation = "bte-sgn-iris", target = record.entity, surface = record.entity.surface,
      render_layer = "wires-above", animation_speed = 0, animation_offset = frame})
    record.iris_fx = fx
  else
    fx.animation_offset = frame
  end
end

-- Plays one of the gate's sounds (resources/audio/generate.py) at the centre of the ring. Tests can
-- read what played and when (storage.sound_log, set by the test interface's record_sounds): headless
-- runs cannot hear.
local function play(record, name)
  geometry(record)
  record.surface.play_sound({path = "bte-sgn-" .. name, position = {record.cx, record.cy}})
  if storage.sound_log then
    storage.sound_log[#storage.sound_log + 1] = {tick = game.tick, gate = record.entity.unit_number, sound = name}
  end
end
Gate.play = play

-- The ring's spin to the next glyph and each part of the rumble last one chevron of the shipped dial
-- times: 0.75 s with a DHD, 2.5 s with the dialing computer.
local function dial_length(record)
  return record.dial_dhd and "short" or "long"
end

-- Ends the display link of a dial (record.dial_target_id, see show_chevrons). An idle shown gate
-- goes dark now: a switched-off gate is not polled afterwards, so it would keep its lights.
local function release_shown(record)
  local shown = record.dial_target_id and storage.gates[record.dial_target_id]
  record.dial_target_id = nil
  if not (shown and shown.incoming_dial == record.entity.unit_number) then
    return
  end
  shown.incoming_dial = nil
  if shown.entity.valid and not (shown.partner or shown.incoming or shown.dial_until) then
    Gate.clear_chevrons(shown)
    -- Its chevron count too: an idle gate is not polled afterwards.
    write_outputs(shown, game.tick)
    if shown.callout and shown.callout.valid then
      shown.callout.destroy()
    end
  end
end

-- Ends a dial in progress. The energy already drawn stays spent; the rest stays in the store.
local function cancel_dial(record, reason, now)
  if record.dial_until then
    record.dial_failure = reason and {reason = reason, planet = record.dial_planet, tick = now or game.tick} or nil
  end
  release_shown(record)
  record.dial_until, record.dial_tick, record.dial_start, record.dial_planet, record.dial_dhd = nil, nil, nil, nil, nil
end

-- The chevron being encoded (1 to 7) while dialing, or nil.
function Gate.chevron(record, now)
  if not record.dial_until then
    return nil
  end
  local total = record.dial_until - record.dial_start
  local done = math.min(total, (now or game.tick) - record.dial_start)
  return math.min(dialing().chevrons, math.floor(done * dialing().chevrons / total) + 1)
end

-- Ends a connection from its dialing gate, and the receiving gate's side of it.
-- The 38-minute limit (PLAN.md, "Wormhole Rules"): the dialing gate goes critical, and explodes
-- critical_ticks (2 minutes) later. Meanwhile nothing can stop it: it cannot be destroyed or mined, and
-- its connection stays open whatever its switch, circuit, destination, or charge say (apply). It heats
-- up in sight: a glow on its ring (graphics/overload/generate.py) that brightens from dull red to
-- yellow-white and pulses faster, and smoke in the last third. record.critical is the tick it explodes,
-- record.critical_from the tick it went critical; both outlive its connection.
local HEAT_SMOKE = "smoke-building"
local CRITICAL_HEAT = 9000
function Gate.go_critical(record, now)
  if record.critical then
    return
  end
  record.critical_from, record.critical = now, now + dialing().critical_ticks
  local entity = record.entity
  entity.destructible = false
  entity.minable_flag = false
  for _, player in pairs(entity.force.players) do
    player.add_custom_alert(entity, STATE_SIGNALS[10], {"bte-sgn-gui.critical-alert", record.name}, true)
  end
end

-- The heat, every update while critical.
local function heat(record, now)
  local span = record.critical - record.critical_from
  local t = span > 0 and math.min(1, (now - record.critical_from) / span) or 1
  -- Pulses from one every 2 s to four a second, as the blast nears.
  local phase = (now - record.critical_from) / 60 * (0.5 + 3.5 * t * t) * 2 * math.pi
  local level = (0.2 + 0.8 * t) * (0.75 + 0.25 * math.sin(phase))
  local colour = {r = level, g = level * (0.25 + 0.6 * t), b = level * (0.08 + 0.45 * t * t), a = level}
  -- The gate's own heat, on every planet: far past the store's 1,000 °C (to CRITICAL_HEAT by the
  -- blast), from what the store held or the ground's 15 °C. Lore only: the store keeps its cap, and the
  -- whole gate glows from this, at full strength and pulsing with the ring once past 1,000 °C.
  local store = record.heat_store
  local start = store and store.valid and store.temperature or HEAT_COLD
  local temperature = start + (CRITICAL_HEAT - start) * t ^ 1.5
  -- Past 1,000 °C it pulses with the ring, blended in over the next 500 degrees so it never steps.
  local over = 1 - 0.15 * (1 - math.sin(phase)) * math.max(0, math.min(1, (temperature - GLOW_FULL) / 500))
  show_glow(record, glow_level(temperature) * over)
  local fx = record.heat_fx
  if not (fx and fx.valid) then
    geometry(record)
    fx = rendering.draw_sprite({sprite = "bte-sgn-heat-glow", target = {record.cx, record.cy}, surface = record.surface,
      render_layer = "wires-above", tint = colour})
    record.heat_fx = fx
  else
    fx.color = colour
  end
  if t > 2 / 3 and now % 6 == 0 then
    local a = math.random() * math.pi
    geometry(record)
    record.surface.create_trivial_smoke({name = HEAT_SMOKE, position = {record.cx + 5 * math.cos(a), record.cy - 4.2 * math.sin(a)}})
  end
end

-- Critical time over: the dialing gate explodes (prototypes/overload.lua) and is destroyed, which
-- ends the connection through Gate.removed.
local function overload(record)
  local entity = record.entity
  local c = center(record)
  entity.destructible, entity.minable_flag = true, true
  if record.heat_fx and record.heat_fx.valid then
    record.heat_fx.destroy()
  end
  if record.glow_fx and record.glow_fx.valid then
    record.glow_fx.destroy()
  end
  record.heat_fx, record.glow_fx = nil, nil
  -- Launched a tile from its target, so it arrives on the next tick. Its blast waves then take tens of
  -- ticks to spread (about 40 to reach 20 tiles, tests/mods/bte-stargate-network-overload-test).
  entity.surface.create_entity({name = "bte-sgn-overload", position = {c.x, c.y - 1}, target = c, speed = 1, force = "neutral"})
  if entity.valid and not entity.die() and entity.valid then
    entity.destroy({raise_destroy = true})
  end
end

function Gate.disconnect(record)
  local target = record.partner and storage.gates[record.partner]
  stop_kawoosh(record)
  if target then
    stop_kawoosh(target)
  end
  record.partner, record.open, record.veil_from, record.connected_tick, record.dial_planet = nil, false, nil, nil, nil
  -- Cleared now: a switched-off gate is not polled afterwards.
  if record.entity.valid then
    write_outputs(record, game.tick)
  end
  if target then
    target.incoming, target.receiving, target.veil_from, target.connected_tick = nil, nil, nil, nil
    if target.entity.valid then
      write_outputs(target, game.tick)
      Gate.refresh(target)
    end
  end
end

-- Locks a connection from `record` to `target`: both gates form their veils, and the connection
-- cancels any dial in progress on the receiving planet.
function Gate.connect(record, target, now)
  now = now or game.tick
  local planet = planet_of(target)
  record.partner, target.incoming = target.entity.unit_number, record.entity.unit_number
  -- The dial's display link is replaced by the connection itself. Released only now, so a target
  -- that was shown keeps its lights (it is no longer idle) and locks its seventh in step.
  release_shown(record)
  record.connected_tick, target.connected_tick = now, now
  record.veil_from, target.veil_from = now + VEIL_FORM_TICKS, now + VEIL_FORM_TICKS
  -- The kawoosh bursts from both rings. It strikes from Gate.update's loop, not from here, so the
  -- deaths it raises never run inside a half-made connection: both gates in the same update, or the
  -- far gate at the next (3 ticks on). It always ends before the veils form, so it can never meet a
  -- traveller sent through (tests/prototypes.py checks kawoosh_ticks against VEIL_FORM_TICKS).
  if dialing().kawoosh_reach > 0 then
    local ends = math.min(now + dialing().kawoosh_ticks, now + VEIL_FORM_TICKS - 1)
    for _, gate in pairs({record, target}) do
      -- A fully closed iris blocks it at that gate, but it still runs its time behind the iris,
      -- which cannot open until it is over (iris_wanted). The far gate's iris is brought up to this
      -- tick first: polled every 3 ticks, one closing at the lock would read short of closed.
      if gate.iris then
        update_iris(gate, now)
      end
      if not Gate.iris_closed(gate) then
        gate.kawoosh_from, gate.kawoosh_until = now, ends
        show_kawoosh(gate)
      else
        gate.kawoosh_held_until = ends
      end
    end
  end
  record.dial_failure, target.dial_failure = nil, nil
  record.dial_planet = record.dial_planet or (record.test_partner and TEST_LINK) or planet
  cancel_dial(target, "incoming", now)
  -- Test links (TEST_LINK) skip the planet rules, so they cancel no other dials.
  if record.dial_planet ~= TEST_LINK then
    for _, other in pairs(storage.gates) do
      if other.dial_until and other ~= record and other.entity.valid and planet_of(other) == planet then
        cancel_dial(other, "incoming", now)
        wake(other)
      end
    end
  end
  wake(target)
  Gate.refresh(target)
end

-- The last chevron: lock onto the planet's primary gate, or fail with "Chevron seven will not lock".
-- Called by Gate.update for every gate whose dial is complete, oldest gate first, so two dials that
-- complete on the same tick resolve in favour of the older dialing gate.
local function lock(record, now)
  if record.dial_planet == TEST_LINK then
    local target = Gate.get(record.test_partner)
    if not target then
      cancel_dial(record, "no-gate", now)
      return
    end
    record.dial_until, record.dial_tick, record.dial_start = nil, nil, nil
    Gate.connect(record, target, now)
    Gate.chevron_locked(record)
    return
  end
  local planet, home = record.dial_planet, planet_of(record)
  local target = Gate.primary(planet)
  local reason = not target and "no-gate"
    or planet_busy(planet) and "busy"
    or planet_busy(home, record) and "home-busy"
    or nil
  if reason then
    cancel_dial(record, reason, now)
    Gate.callout(record, {"bte-sgn-callout.will-not-lock"})
    play(record, "dial-fail")
    play(record, "voice-will-not-lock")
    return
  end
  record.dial_until, record.dial_tick, record.dial_start = nil, nil, nil
  Gate.connect(record, target, now)
  Gate.chevron_locked(record)
end

-- Advance at most one phase per refresh: idle, dialing, forming, open. A receiving gate only forms
-- and shows its veil; the dialing gate pays for both.
local function advance_activation(record, store, spec, ready, now)
  local cap = spec.capacity
  if record.incoming then
    local from = storage.gates[record.incoming]
    if not (from and from.entity.valid and from.partner == record.entity.unit_number) then
      record.incoming, record.receiving, record.veil_from, record.connected_tick = nil, nil, nil, nil
      return
    end
    if record.veil_from and now >= record.veil_from then
      record.veil_from = nil
    end
    record.receiving = record.veil_from == nil
    return
  end
  record.receiving = nil
  if record.dial_until then
    -- Debit elapsed ticks only: refreshes from the GUI, circuits or save repair can occur on the
    -- same tick. The lock itself is Gate.update's (lock()), so a complete dial waits here for it.
    -- The dialing computer draws the plain activation share (80 % of the store, which leaves the
    -- reserve the upkeep starts from). The computer costs computer_cost (10 %) more than a DHD, so a
    -- DHD draws the share divided by 1 + computer_cost.
    local share = PowerBank.ACTIVATION_SHARE / (record.dial_dhd and (1 + dialing().computer_cost) or 1)
    local through = math.min(now, record.dial_until)
    local total = math.max(1, record.dial_until - record.dial_start)
    store.charge = math.max(0, store.charge - (through - record.dial_tick) * cap * share / total)
    record.dial_tick = through
    if not ready or store.charge <= 1 then
      cancel_dial(record, nil, now)
    elseif Gate.dial_target(record) ~= record.dial_planet then
      cancel_dial(record, "changed", now)
    elseif record.dial_planet ~= TEST_LINK and planet_busy(planet_of(record), record) then
      cancel_dial(record, "home-busy", now)
    end
    return
  end
  local target = record.partner and storage.gates[record.partner]
  if record.partner then
    local keep = ready and (store.charge or 0) > 1 and target and target.entity.valid
      and Gate.dial_target(record) == record.dial_planet
    -- A critical gate's connection stays open to the end (Gate.go_critical).
    if not keep and not record.critical then
      -- The wormhole closes at once (PLAN.md, "Wormhole Rules", the cut): a train passing through is
      -- cut by Railway.update, which finds the connection gone.
      Gate.disconnect(record)
    elseif record.veil_from then
      record.open = false
      if now >= record.veil_from then
        record.open, record.veil_from = true, nil
      end
    else
      record.open = true
    end
    local held = now - (record.connected_tick or now)
    if held >= dialing().limit_ticks then
      Gate.go_critical(record, now)
    elseif held >= dialing().warning_ticks and (record.next_alert or 0) <= now then
      record.next_alert = now + ALERT_TICKS
      for _, player in pairs(record.entity.force.players) do
        player.add_custom_alert(record.entity, OPEN_TICKS, {"bte-sgn-gui.overload-alert", record.name}, true)
      end
    end
    return
  end
  record.open = false
  if ready and (store.charge or 0) >= cap * FULL then
    local planet, home = Gate.dial_target(record), planet_of(record)
    if planet == TEST_LINK or (planet and home and planet ~= home and Addresses.of_planet(planet)
        and Addresses.of_planet(home) and not planet_busy(home, record)) then
      local with_dhd = planet ~= TEST_LINK and dials_with_dhd(record)
      -- A DHD checks the destination before any energy is spent; the dialing computer finds out
      -- only at the last chevron.
      local refusal = with_dhd and (not Gate.primary(planet) and "no-gate" or planet_busy(planet) and "busy") or nil
      if refusal then
        record.dial_failure = {reason = "dhd-" .. refusal, planet = planet, tick = now}
        return
      end
      record.dial_planet, record.dial_failure, record.dial_dhd = planet, nil, with_dhd or nil
      record.dial_start, record.dial_tick = now, now
      local ticks = with_dhd and dialing().dhd_chevron_ticks or dialing().computer_chevron_ticks
      record.dial_until = now + dialing().chevrons * ticks
      play(record, "dial-spin-" .. dial_length(record))
      -- The gate the dial would reach lights its chevrons in step, if it is free now. The lock
      -- itself still picks the primary gate afresh (lock()).
      local shown = planet == TEST_LINK and Gate.get(record.test_partner) or Gate.primary(planet)
      -- A gate already showing another live dial keeps it.
      local busy = shown and shown.incoming_dial and storage.gates[shown.incoming_dial]
      busy = busy and busy.entity.valid and busy.dial_until and busy.dial_target_id == shown.entity.unit_number
      if shown and not (shown.partner or shown.incoming or shown.dial_until or busy) then
        record.dial_target_id, shown.incoming_dial = shown.entity.unit_number, record.entity.unit_number
      end
    end
  end
end

-- The chevrons (PLAN.md, "Dial Sequence"): 1 to 7 clockwise from the top, skipping the two bottom
-- tips (4 and 5), which double track hides and which chevrons 8 and 9 would use.
local CHEVRON_TIPS = {0, 8, 7, 6, 3, 2, 1}
local CHEVRON_COLOR = {1, 0.55, 0.15}
local CALLOUT_TICKS = 100

-- Floats one call-out above the ring, replacing the gate's last one.
local function callout(record, text)
  if record.callout and record.callout.valid then
    record.callout.destroy()
  end
  geometry(record)
  record.callout = rendering.draw_text({text = text, surface = record.surface, target = {record.cx, record.cy - 6},
    color = CHEVRON_COLOR, scale = 1.6, alignment = "center", vertical_alignment = "middle", time_to_live = CALLOUT_TICKS})
end

-- How many chevrons the gate shows locked: those completed by its dial, those of the dial coming in
-- to it (record.incoming_dial, set at dial start), or all seven while connected.
local function chevrons_shown(record, now)
  if record.partner or record.incoming then
    return #CHEVRON_TIPS
  end
  local dialer = record
  if not record.dial_until and record.incoming_dial then
    dialer = storage.gates[record.incoming_dial]
    if not (dialer and dialer.entity.valid and dialer.dial_until and dialer.dial_target_id == record.entity.unit_number) then
      record.incoming_dial = nil
      return 0
    end
  end
  if not dialer.dial_until then
    return 0
  end
  local total = math.max(1, dialer.dial_until - dialer.dial_start)
  local shown = math.min(#CHEVRON_TIPS, math.floor((now - dialer.dial_start) * #CHEVRON_TIPS / total))
  -- A gate being dialed lights its seventh only once the connection exists (record.incoming): a lock
  -- that fails, or goes to another gate, never shows it.
  return dialer == record and shown or math.min(shown, #CHEVRON_TIPS - 1)
end

local function clear_chevrons(record)
  ConsoleLights.clear(record)
  for _, pair in pairs(record.chevron_lights or {}) do
    for _, object in pairs(pair) do
      if object.valid then
        object.destroy()
      end
    end
  end
  record.chevron_lights = nil
end

-- The sounds and call-out of chevron k lighting up, one step after the last (scripts and timing in
-- docs/architecture.md, "Dial sounds"). The dialing gate clunks, speaks the chevron on a dialing-
-- computer dial (a DHD dial is too fast for the voice, and the shows call out only from the computer),
-- spins its inner ring on to the next glyph (a heavy ratchet), and plays a part of the rumble from
-- chevron four. A gate being dialed clunks in step, sounds its alarm and "Incoming wormhole" at its
-- first, and locks with the connection.
local function chevron_effects(record, k, own_dial)
  if own_dial then
    if k >= #CHEVRON_TIPS then
      return
    end
    callout(record, {"bte-sgn-callout.encoded-" .. k})
    play(record, "dial-chevron")
    if not record.dial_dhd then
      play(record, "voice-encoded-" .. k)
    end
    play(record, "dial-spin-" .. dial_length(record))
    -- The rumble rises over chevrons four to six in three parts, one per chevron, so a cancelled
    -- dial falls quiet within a chevron: a sound already playing cannot be stopped.
    if k >= 4 then
      play(record, "dial-rumble-" .. dial_length(record) .. "-" .. (k - 3))
    end
  elseif record.incoming_dial or record.incoming then
    if k == #CHEVRON_TIPS then
      play(record, "dial-lock")
      return
    end
    play(record, "dial-chevron")
    if k == 1 then
      callout(record, {"bte-sgn-callout.incoming"})
      play(record, "dial-incoming")
      play(record, "voice-incoming")
    end
  end
end

-- Lights the gate's chevrons to match chevrons_shown, one light at each tip (record.chevron_lights,
-- one {sprite, light} pair per chevron). Only a single step (one more chevron than before) plays its
-- effects (chevron_effects), so a gate whose lights are rebuilt or jump at once stays quiet.
local function show_chevrons(record, now)
  local want = chevrons_shown(record, now)
  if want == 0 and not record.chevron_lights then
    return
  end
  local lights = record.chevron_lights or {}
  if #lights == want then
    -- Unchanged chevrons, but the console may have frozen, thawed, or been built or relinked since:
    -- ConsoleLights.show does nothing when nothing changed.
    ConsoleLights.show(record, want)
    return
  end
  if want < #lights then
    clear_chevrons(record)
    lights = {}
  end
  geometry(record)
  local own_dial = record.dial_until ~= nil
  local step = want == #lights + 1
  for k = #lights + 1, want do
    local tip_index = CHEVRON_TIPS[k]
    local tip = ChevronTips.tip(tip_index)
    local target = {record.cx + tip[1], record.cy + tip[2]}
    lights[k] = {
      rendering.draw_sprite({sprite = "bte-sgn-chevron-glow", target = target, surface = record.surface,
        x_scale = 1.4, y_scale = 1.4, render_layer = "elevated-higher-object"}),
      rendering.draw_light({sprite = "utility/light_small", target = target, surface = record.surface,
        scale = 1.8, intensity = 0.85, color = CHEVRON_COLOR})
    }
    if step then
      chevron_effects(record, k, own_dial)
    end
  end
  record.chevron_lights = lights
  ConsoleLights.show(record, want)
end
Gate.clear_chevrons = clear_chevrons
Gate.callout = callout

-- The call-out floating above the gate now, as a localised string, or nil once it has faded (its
-- time_to_live, CALLOUT_TICKS) or been cleared. The DHD window shows it on its call-out line.
function Gate.callout_text(record)
  local object = record.callout
  return object and object.valid and object.text or nil
end

-- Chevron seven locks: its call-out, its heavy clunk, and the voice on the dialing gate, on DHD and
-- computer dials alike. The gate it reached locks its own seventh with the connection (chevron_effects).
function Gate.chevron_locked(record)
  callout(record, {"bte-sgn-callout.locked-7"})
  play(record, "dial-lock")
  play(record, "voice-locked-7")
end

-- Sync companions only when the displayed state changes on frequent (quick)
-- updates. The forming veil is the exception: its illumination changes with time.
local SHOWN_RAILWAY = {single = 8, right = 16, left = 24}
local function apply(record, quick, now)
  if not quick then capacitor(record) end
  if record.can_freeze == nil then geometry(record) end
  now = now or game.tick
  local was_ready, was_open, was_receiving = record.ready, record.open, record.receiving
  -- What this function last showed, not what the state says now: Gate.connect sets veil_from before
  -- the gate is refreshed, and the opening must still play.
  local was_visible = record.visible_shown == true
  local was_starting = Gate.starting(record)
  local was_offgrid = record.offgrid
  local frozen = Gate.frozen_now(record)
  local ready = record.enabled and Gate.circuit_allows(record) and not frozen
  record.frozen, record.ready = frozen, ready
  local store, spec = bank(record), power()
  update_iris(record, now)
  advance_activation(record, store, spec, ready, now)
  show_chevrons(record, now)
  geometry(record)
  Ring.update(record, now)
  -- Every update, not only while polled: a gate going idle (a dial cancelled before its first chevron,
  -- a connection closed) is not polled afterwards, and its outputs must already read 0.
  write_outputs(record, now)
  local starting = not frozen and Gate.starting(record)
  -- Unlit while no power reaches a closed gate: it stands off the grid, or it is charging and the
  -- network delivered nothing on its last tick. Before its first tick (received nil) it is not judged.
  local offgrid = false
  if not frozen and not record.open and not record.receiving and not starting then
    local unit = record.capacitor
    offgrid = not (unit and unit.valid and unit.is_connected_to_electric_network())
  end
  record.offgrid = offgrid
  if not quick or ready ~= was_ready or record.open ~= was_open or record.receiving ~= was_receiving
      or Gate.starting(record) ~= was_starting
      or (was_offgrid and not offgrid and (ready or (record.keep_charged and not frozen))) then
    wake(record)
  end
  if was_open ~= record.open or not quick then
    record.entity.disabled_by_script = not record.open
  end
  if record.open and not was_open then record.upkeep_ramping = true
  elseif not record.open then record.upkeep_ramping = nil end
  -- Red while a switched-on gate charges, or while an open one is short of power.
  -- A receiving gate needs no power, so it is neither red nor dark.
  local red = record.enabled and not frozen and not record.receiving and (Gate.short_of_power(record)
    or (not record.open and not starting and (store.charge or 0) < spec.capacity * FULL))
  local dark = not frozen and not record.open and not record.receiving and not starting
    and (offgrid or (red and store.received == 0))
  -- Everything the companions show, packed as an integer so the 3-tick poll allocates no strings.
  local shown = (SHOWN_RAILWAY[record.railway] or 0) + (red and 4 or 0) + (shows(record) and 2 or 0)
    + (record.veil_from and 1 or 0) + (frozen and 32 or 0) + (dark and 64 or 0) + (starting and 128 or 0)
  if quick and shown == record.shown and was_open == record.open and was_receiving == record.receiving then
    if record.veil_from then veil_glow(record, now) end
    return
  end
  record.shown = shown
  show_body(record, red, dark, starting)
  show_veil(record, was_visible)
  veil_glow(record, now)
  show_map(record)
  local visible = shows(record) or record.veil_from ~= nil
  record.visible_shown = visible
  if visible ~= was_visible then
    play(record, visible and "open" or "close")
  end
  sync_barriers(record)
end

-- Brings a gate's state and companions up to date, as after a change of station mode.
Gate.refresh = apply
Gate.geometry = geometry

function Gate.register(entity)
  if not (entity and entity.valid) or storage.gates[entity.unit_number] then
    return
  end
  local record = {entity = entity, name = default_name(entity.surface), enabled = true, open = false}
  geometry(record)
  storage.gates[entity.unit_number] = record
  apply(record)
end

function Gate.partner(record)
  return partner_of(record)
end

-- The gate dialing into this one, or nil.
function Gate.incoming(record)
  local from = record.incoming and Gate.get(record.incoming)
  return from
end

-- The planet chosen in the window, or nil; a wired gate's circuit input overrides it (Gate.dial_target).
function Gate.set_target(record, planet)
  record.target = planet
  apply(record)
end

function Gate.set_enabled(record, enabled)
  record.enabled = enabled
  apply(record)
end

function Gate.set_keep_charged(record, keep)
  record.keep_charged = keep
  wake(record)
end

function Gate.set_name(record, name)
  record.name = name
  -- The station of a gate in station mode carries its name (scripts/railway.lua).
  if record.station and record.station.valid and record.station.backer_name ~= name then
    record.station.backer_name = name
  end
end

-- Drops records of gates that are gone, ending their connections.
local function prune(on_removed)
  for id, record in pairs(storage.gates) do
    if not record.entity.valid then
      remove_barriers(record)
      if on_removed then
        on_removed(id, record)
      end
      remove_companions(record)
      storage.gates[id] = nil
      if storage.active_gates then
        storage.active_gates[id] = nil
      end
      for _, other in pairs(storage.gates) do
        if other.partner == id or other.incoming == id then
          if other.partner == id then
            Gate.disconnect(other)
          else
            other.incoming, other.receiving, other.veil_from, other.connected_tick = nil, nil, nil, nil
          end
          if other.entity.valid then
            apply(other)
          end
        end
      end
    end
  end
end

function Gate.rebuild(on_removed)
  Gate.init_storage()
  prune(on_removed)
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = GATE})) do
      Gate.register(entity)
    end
  end
  for _, record in pairs(storage.gates) do
    -- Placed afresh, so a configuration change also repairs any that went missing.
    record.search_filter, record.count_filter, record.can_freeze = nil, nil, nil
    -- Every output slot rewritten, in case the signals changed with the mod.
    record.shown_outputs = nil
    geometry(record)
    remove_barriers(record)
    apply(record)
  end
end

function Gate.surface_deleted(surface_index, on_removed)
  local to_remove = {}
  for _, record in pairs(storage.gates or {}) do
    if record.entity.valid and record.entity.surface_index == surface_index then
      to_remove[#to_remove + 1] = record.entity
    end
  end
  for _, entity in ipairs(to_remove) do
    Gate.removed(entity, on_removed)
  end
  prune(on_removed)
end

function Gate.removed(entity, on_removed)
  local id = entity.unit_number
  local record = storage.gates[id]
  if record then
    if record.partner then
      Gate.disconnect(record)
    end
    local from = record.incoming and storage.gates[record.incoming]
    if from and from.entity.valid then
      Gate.disconnect(from)
      apply(from)
    end
    remove_barriers(record)
    if on_removed then
      on_removed(id, record)
    end
    remove_companions(record)
    storage.gates[id] = nil
    if storage.active_gates then
      storage.active_gates[id] = nil
    end
  end
end

-- Whether the gate sends: its wormhole formed (record.open, which also keeps the veil, the upkeep,
-- and the hum going) and its iris fully open. Behind its own closed iris a gate stays connected and
-- pays its upkeep, but sends nothing.
function Gate.is_open(record)
  if not (record.open and Gate.iris_open(record)) then
    return false
  end
  return partner_of(record) ~= nil
end

-- Whether a position is in the portal, and whether it is on the front (south) side of the ring plane.
local function in_portal(record, position)
  geometry(record)
  local dy = position.y - (record.cy + RING_Z)
  return math.abs(position.x - record.cx) < PORTAL_HALF_WIDTH and dy > PORTAL_BACK and dy < PORTAL_FRONT, dy >= 0
end

-- How far a traveller's collision box reaches from its centre in any direction.
local extents = {}
local function extent(name)
  local cached = extents[name]
  if not cached then
    local box = prototypes.entity[name].collision_box
    cached = math.max(-box.left_top.x, -box.left_top.y, box.right_bottom.x, box.right_bottom.y)
    extents[name] = cached
  end
  return cached
end

-- Where a gate receives a traveller (a prototype name, "character" by default): in front of its
-- portal, its box just clear of the zone, at the nearest free spot for its kind. Third result is true
-- when a non-colliding spot fit. `dx` is how far east of the centre it comes out: the mirror image of
-- where it went in at the far gate, as someone walking through sees it (what went in on the east comes
-- out on the west), kept within the portal. On a single-track station gate it comes out beside the
-- centre rail, east of it for a positive dx and west of it otherwise; on a two-track one, on the clear
-- strip between the rails, all of the traveller clear of them.
-- Half the traveller's width (its collision box across x), for keeping it clear of rails and side blocks.
local widths = {}
local function half_width(name)
  local cached = widths[name]
  if not cached then
    local box = prototypes.entity[name].collision_box
    cached = math.max(-box.left_top.x, box.right_bottom.x)
    widths[name] = cached
  end
  return cached
end
-- The two-track gate's clear strip: its rails run from 1 to 3 tiles either side of the centre.
local DOUBLE_CLEAR = 1
function Gate.arrival(target, name, dx)
  name = name or "character"
  geometry(target)
  local surface = target.surface
  dx = dx or 0
  if target.railway == "single" then
    dx = dx > 0.05 and -SINGLE_ARRIVAL_DX or SINGLE_ARRIVAL_DX
  elseif target.railway then
    local reach = math.max(0, DOUBLE_CLEAR - half_width(name) - 0.1)
    dx = math.max(-reach, math.min(reach, dx))
  else
    -- A margin from the side blocks at the portal's edges, so the free-spot search keeps the spot.
    local reach = math.max(0, PORTAL_HALF_WIDTH - half_width(name) - 0.4)
    dx = math.max(-reach, math.min(reach, dx))
  end
  local front = {x = target.cx + dx, y = target.cy + RING_Z + PORTAL_FRONT + extent(name) + ARRIVAL_MARGIN}
  local position = surface.find_non_colliding_position(name, front, 8, 0.1)
    or surface.find_non_colliding_position(name, front, 24, 0.5)
  return surface, position or front, position ~= nil
end

-- Where a character at `position` in front of the ring plane of an open, connected gate is sent, or nil
-- outside the portal or behind the plane.
function Gate.destination(record, position)
  local partner = partner_of(record)
  local inside, front = in_portal(record, position)
  if not (record.open and Gate.iris_open(record) and partner and inside and front) then
    return nil
  end
  return Gate.arrival(partner, nil, record.cx - position.x)
end

-- How long a traveller that came out of a gate is safe from that gate's horizon: while it runs out,
-- or while a Spidertron's legs settle and its body dips back into the ring.
local ARRIVAL_GUARD_TICKS = 180

-- Called by scripts/transfer.lua as a traveller comes out of a receiving gate.
function Gate.protect(entity)
  if entity and entity.valid and entity.unit_number then
    storage.arrival_guard = storage.arrival_guard or {}
    storage.arrival_guard[entity.unit_number] = game.tick + ARRIVAL_GUARD_TICKS
  end
end

local function protected(entity)
  local guard = storage.arrival_guard
  local until_tick = guard and guard[entity.unit_number]
  if not until_tick then
    return false
  end
  if game.tick <= until_tick then
    return true
  end
  guard[entity.unit_number] = nil
  return false
end

-- The travellers entering an open gate's portal through its front. The scan reaches SIDE_MARGIN
-- tiles beyond the portal on both sides, and record.sides remembers, by unit number, which side of
-- the ring plane each traveller was last seen on (true for the front): a traveller in the portal
-- counts as entering from the front only if it last stood in front, so one coming through the back
-- of the ring passes through without travelling, however fast it moves between scans.
local function entering(record)
  geometry(record)
  local surface = record.surface
  local found, sides = {}, {}
  local seen = record.sides or {}
  if surface.count_entities_filtered(record.count_filter) > 0 then
    for _, entity in pairs(surface.find_entities_filtered(record.search_filter)) do
      if entity.valid and not (entity.type == "character" and entity.vehicle) then
        local inside, front = in_portal(record, entity.position)
        local id = entity.unit_number
        if inside then
          local from_front = seen[id]
          if from_front == nil then
            from_front = front
          end
          sides[id] = from_front
          if from_front then
            found[#found + 1] = entity
          end
        else
          sides[id] = front
        end
      end
    end
  end
  record.sides = next(sides) and sides or nil
  return found
end

-- Matter only travels from the dialing gate: whatever enters a receiving gate's horizon is destroyed,
-- except a traveller that just came out of it.
local function destroy_entering(record)
  for _, entity in pairs(entering(record)) do
    if entity.valid and not protected(entity) then
      if entity.is_entity_with_health then
        entity.die()
      else
        entity.destroy()
      end
    end
  end
end

-- Updates every gate's barriers, locks every complete dial (oldest gate first, so same-tick dials
-- resolve in its favour), calls `enter(entity, record)` for each traveller entering the front of a
-- dialing gate's open portal, and destroys what enters a receiving gate. A character in a vehicle
-- travels with the vehicle.
-- Every tick: the track of each dialing gate (scripts/ring.lua), so it turns smoothly.
function Gate.turn_rings()
  local now = game.tick
  for _, record in pairs(storage.gates or {}) do
    if record.dial_until and record.entity.valid then
      Ring.update(record, now)
    end
  end
end

function Gate.update(enter)
  local now = game.tick
  local gates = storage.gates
  -- Same-version installs do not raise on_configuration_changed. Even an idle, disabled gate
  -- must select its new layout once; Factorio already removed the obsolete companion prototypes.
  -- Once, for gates from before the turning ring (scripts/ring.lua): a switched-off idle gate is not
  -- polled, and same-version installs raise no on_configuration_changed.
  if not storage.ring_drawn then
    for _, record in pairs(gates) do
      if record.entity.valid then
        geometry(record)
        record.frozen = Gate.frozen_now(record)
        Ring.update(record, now)
      end
    end
    storage.ring_drawn = true
  end
  if not storage.flat_gate_art then
    for _, record in pairs(gates) do
      record.shown, record.tracks, record.frost = nil, nil, nil
    end
    storage.flat_gate_art = true
  end
  local due = {}
  for _, record in pairs(gates) do
    if record.dial_until and now >= record.dial_until and record.entity.valid then
      due[#due + 1] = record
    end
  end
  if #due > 0 then
    table.sort(due, function(a, b) return a.entity.unit_number < b.entity.unit_number end)
    for _, record in ipairs(due) do
      -- Debits the dial's last ticks and applies its checks first; it may be cancelled.
      apply(record, true, now)
      if record.dial_until then
        lock(record, now)
        apply(record, true, now)
      end
    end
  end
  for _, record in pairs(gates) do
    -- A switched-off gate is looked at too when it freezes or thaws, or joins or leaves a network,
    -- for its pictures, and a receiving gate whatever its switch.
    local unit = record.capacitor
    if record.entity.valid and (record.enabled or record.open or record.partner or record.incoming or record.incoming_dial
        -- record.iris also keeps a gate polled while its kawoosh is held (kawoosh_held_until).
        or record.kawoosh_until or record.critical or record.iris or record.iris_site or record.iris_build or (Gate.in_rail_transfer and Gate.in_rail_transfer(record))
        or not record.shown
        or (record.can_freeze ~= false and Gate.frozen_now(record) ~= record.frozen)
        or (unit and unit.valid and unit.is_connected_to_electric_network() == (record.offgrid or false))) then
      apply(record, true, now)
      if record.critical then
        if now >= record.critical then
          overload(record)
          goto continue
        end
        heat(record, now)
      end
      if record.kawoosh_until then
        kawoosh(record, now)
      end
      if record.open and Gate.iris_open(record) and partner_of(record) ~= nil then
        for _, entity in pairs(entering(record)) do
          if entity.valid then
            enter(entity, record)
          end
        end
      elseif record.receiving then
        destroy_entering(record)
      else
        record.sides = nil
      end
    end
    ::continue::
  end
end

Gate.prune = prune

return Gate
