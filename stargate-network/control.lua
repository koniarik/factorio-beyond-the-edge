local Construction = require("scripts.construction")
local Gate = require("scripts.gate")
local Gui = require("scripts.gui")
local Transfer = require("scripts.transfer")
local Railway = require("scripts.railway")
local Addresses = require("scripts.addresses")
local Dhd = require("scripts.dhd")
local Belts = require("scripts.belts")
local Radio = require("scripts.radio")

-- A gate going: its rails are cleared while its entity is still valid.
local function gate_removed(id, record)
  Railway.gate_removed(id, record)
  Belts.gate_removed(id, record)
  Dhd.gate_removed(id)
end

local UPDATE_TICKS = 30
local SITE = "bte-sgn-construction-site"
local ASSEMBLING = "bte-sgn-assembling"
local GATE = "bte-sgn-gate"
local COMPANIONS = {
  "bte-sgn-side-block", "bte-sgn-cabinet-block", "bte-sgn-rack-block",
  "bte-sgn-body", "bte-sgn-top", "bte-sgn-veil", "bte-sgn-veil-top",
  "bte-sgn-site-frost", "bte-sgn-capacitor",
  "bte-sgn-rail", "bte-sgn-rail-hidden", "bte-sgn-station",
  "bte-sgn-exit-signal", "bte-sgn-entry-signal", "bte-sgn-entry-control",
  "bte-sgn-tug", "bte-sgn-output", "bte-sgn-iris-site", "bte-sgn-heat-store",
  "bte-sgn-radio-transmit", "bte-sgn-radio-receive", "bte-sgn-gate-control", "bte-sgn-gate-status",
  "bte-sgn-lightning"
}
-- The belt slots' hidden runs and linked belts, one pair for every belt tier (prototypes/belts.lua).
for name in pairs(prototypes.get_entity_filtered({{filter = "type", type = {"transport-belt", "linked-belt"}}})) do
  if name:find("^bte%-sgn%-belt%-") then
    COMPANIONS[#COMPANIONS + 1] = name
  end
end
local CLONED = {
  {filter = "name", name = SITE},
  {filter = "name", name = ASSEMBLING},
  {filter = "name", name = GATE}
}
for i = 1, #COMPANIONS do
  CLONED[#CLONED + 1] = {filter = "name", name = COMPANIONS[i]}
end
CLONED[#CLONED + 1] = {filter = "name", name = Dhd.NAME}
-- A cloned console places a heat store of its own (Dhd.register); the cloned store is destroyed
-- below, or it would stay behind, hidden and still heating, once the cloned console went.
CLONED[#CLONED + 1] = {filter = "name", name = "bte-sgn-dhd-heat-store"}
local BUILT = {
  {filter = "name", name = SITE},
  {filter = "name", name = ASSEMBLING},
  {filter = "name", name = GATE},
  {filter = "name", name = Dhd.NAME}
}
local REMOVED = {
  {filter = "name", name = SITE},
  {filter = "name", name = ASSEMBLING},
  {filter = "name", name = GATE},
  {filter = "name", name = Dhd.NAME}
}
-- The player's belts, which set up the gates' belt slots (scripts/belts.lua).
for _, type in pairs(Belts.BELT_TYPES) do
  BUILT[#BUILT + 1] = {filter = "type", type = type}
  REMOVED[#REMOVED + 1] = {filter = "type", type = type}
end
-- Belt deaths need no handler: Belts.maintain finds them, and keeps their slots while ghosts wait.
local DIED = {}
for _, filter in pairs(REMOVED) do
  if filter.filter == "name" then
    DIED[#DIED + 1] = filter
  end
end
Railway.on_mode_changed = Belts.refresh
local BELT_TYPE = {}
for _, type in pairs(Belts.BELT_TYPES) do
  BELT_TYPE[type] = true
end
local function rebuild()
  Construction.rebuild()
  Gate.rebuild(gate_removed)
  Gui.init_storage()
  Transfer.init_storage()
  Railway.rebuild()
  Addresses.rebuild(storage.gates)
  Dhd.rebuild()
  Belts.rebuild()
end

script.on_init(rebuild)
script.on_configuration_changed(rebuild)

local function built(entity)
  if BELT_TYPE[entity.type] then
    Belts.built(entity)
  elseif entity.name == GATE then
    Gate.register(entity)
    Addresses.learn(entity.force, entity.surface)
    local record = Gate.get(entity.unit_number)
    if record then
      Dhd.gate_built(record)
      Belts.refresh(record)
    end
  elseif entity.name == Dhd.NAME then
    Dhd.register(entity)
  elseif entity.name == ASSEMBLING then
    Construction.register_assembling(entity)
  else
    Construction.register(entity)
  end
end

local function removed(entity, mined)
  if BELT_TYPE[entity.type] then
    Belts.removed(entity, mined)
  elseif entity.name == GATE then
    Gate.removed(entity, gate_removed)
  elseif entity.name == SITE or entity.name == ASSEMBLING then
    Construction.removed(entity)
  elseif entity.name == Dhd.NAME then
    Dhd.removed(entity)
  end
end

for _, event in pairs({
  defines.events.on_built_entity,
  defines.events.on_robot_built_entity,
  defines.events.on_space_platform_built_entity,
  defines.events.script_raised_built,
  defines.events.script_raised_revive
}) do
  script.on_event(event, function(event_data)
    built(event_data.entity)
  end, BUILT)
end

for _, event in pairs({
  defines.events.on_entity_died,
  defines.events.script_raised_destroy,
  defines.events.on_player_mined_entity,
  defines.events.on_robot_mined_entity,
  defines.events.on_space_platform_mined_entity
}) do
  -- Only a belt mined clears its gate slot; one the kawoosh destroys leaves it for robots to rebuild.
  local mined = event ~= defines.events.on_entity_died
  script.on_event(event, function(event_data)
    if not mined and event_data.entity.name == ASSEMBLING then
      Construction.died(event_data.entity)
    end
    removed(event_data.entity, mined)
  end, mined and REMOVED or DIED)
end

script.on_event(defines.events.on_entity_cloned, function(event_data)
  local entity = event_data.destination
  if not (entity and entity.valid) then
    return
  end
  local name = entity.name
  if name == Dhd.NAME then
    Dhd.register(entity)
  elseif name == GATE or name == SITE or name == ASSEMBLING then
    -- Clear any companions cloned in the same batch before registering fresh ones.
    local p = entity.position
    for _, stray in pairs(entity.surface.find_entities_filtered({
        name = COMPANIONS, area = {{p.x - 6, p.y - 6}, {p.x + 8, p.y + 8}}})) do
      if stray.valid then
        stray.destroy()
      end
    end
    built(entity)
  else
    entity.destroy()
  end
end, CLONED)

script.on_nth_tick(UPDATE_TICKS, function()
  Construction.update()
  Gate.prune(gate_removed)
  Railway.maintain()
  Dhd.update()
  Belts.maintain()
  Gate.update_glow()
  Gate.update_lightning()
  Radio.maintain()
  Gui.update()
end)
-- Gates fed in full run their steady draw without the script (scripts/power_bank.lua, direct mode);
-- this checks the network gave it.
script.on_nth_tick(60, Gate.check_power)
script.on_nth_tick(Gate.TRANSFER_TICKS, function()
  Gate.update(Transfer.start)
  Railway.check()
  Belts.sync()
end)
script.on_event(defines.events.on_player_rotated_entity, function(event_data)
  if BELT_TYPE[event_data.entity.type] then
    Belts.built(event_data.entity)
  end
end)
-- Gates charge every tick. Ripples, arrivals, and the run out of the ring are timed per tick,
-- only while someone travels.
script.on_event(defines.events.on_tick, function()
  Gate.collect()
  Gate.turn_rings()
  Radio.update()
  if (storage.transfers and next(storage.transfers)) or (storage.exits and next(storage.exits)) then
    Transfer.update()
  end
  if Railway.active() then
    Railway.update()
  end
end)

script.on_event({defines.events.on_cutscene_cancelled, defines.events.on_cutscene_finished}, Transfer.on_cutscene_cancelled)
script.on_event(defines.events.on_gui_opened, function(event_data)
  Gui.on_opened(event_data)
  Dhd.on_opened(event_data)
end)
-- A gate's station renamed (by a mod, or from the train stop window) renames the gate.
script.on_event(defines.events.on_entity_renamed, function(event_data)
  local entity = event_data.entity
  if not entity.valid then
    return
  end
  local record = entity.name == "bte-sgn-station" and Railway.gate_of(entity)
  if record then
    Gate.set_name(record, entity.backer_name)
  end
end)
script.on_event(defines.events.on_gui_closed, function(event_data)
  Gui.on_closed(event_data)
  Dhd.on_closed(event_data)
end)
script.on_event(defines.events.on_gui_click, function(event_data)
  Gui.on_click(event_data)
  Dhd.on_click(event_data)
end)
script.on_event(defines.events.on_gui_text_changed, Gui.on_text_changed)
script.on_event(defines.events.on_gui_confirmed, Gui.on_confirmed)
script.on_event(defines.events.on_gui_selection_state_changed, Gui.on_selection_changed)
script.on_event(defines.events.on_gui_elem_changed, Gui.on_elem_changed)
script.on_event(defines.events.on_gui_checked_state_changed, Gui.on_checked)
script.on_event(defines.events.on_player_changed_surface, function(event_data)
  Addresses.on_player_event(event_data)
  Gui.on_surface_changed(event_data)
  Dhd.on_player_moved(event_data)
end)
script.on_event({defines.events.on_player_created, defines.events.on_player_changed_force}, Addresses.on_player_event)
script.on_event(defines.events.on_player_controller_changed, function(event_data)
  Addresses.on_player_event(event_data)
  Gui.on_controller_changed(event_data)
  Dhd.on_player_moved(event_data)
  Transfer.on_controller_changed(event_data)
end)
script.on_event({defines.events.on_player_display_resolution_changed, defines.events.on_player_display_scale_changed}, Gui.on_display_changed)
script.on_event(defines.events.on_research_finished, function()
  Gui.update()
end)
script.on_event(defines.events.on_pre_surface_deleted, function(event_data)
  Construction.surface_deleted(event_data.surface_index)
  Gate.surface_deleted(event_data.surface_index, gate_removed)
end)
script.on_event(defines.events.on_forces_merging, function(event_data)
  Addresses.forces_merging(event_data.source, event_data.destination)
end)

-- Lets the headless runtime tests drive what the window does; registered only alongside their helper mods.
if script.active_mods["bte-stargate-network-runtime-test"] or script.active_mods["bte-stargate-network-address-test"]
    or script.active_mods["bte-stargate-network-dialing-test"] or script.active_mods["bte-stargate-network-overload-test"]
    or script.active_mods["bte-stargate-network-screenshot-test"]
    or script.active_mods["bte-stargate-network-kawoosh-test"]
    or script.active_mods["bte-stargate-network-iris-test"]
    or script.active_mods["bte-stargate-network-belt-test"]
    or script.active_mods["bte-stargate-network-automation-test"]
    or script.active_mods["bte-stargate-network-lightning-test"]
    or script.active_mods["bte-stargate-network-console-test"] or (function()
      -- The film scenes (tests/films/), one helper mod each.
      for name in pairs(script.active_mods) do
        if name:find("^bte%-stargate%-network%-film%-") then
          return true
        end
      end
    end)() then

  remote.add_interface("bte-sgn-test", {
    set_name = function(id, name)
      Gate.set_name(Gate.get(id), name)
    end,
    address = function(surface_name)
      local planet, address = Addresses.of_surface(game.get_surface(surface_name))
      return address and {planet = planet, coordinates = address.coordinates, origin_signal = address.origin_signal}
    end,
    address_book = function(force)
      return Addresses.known(game.forces[force])
    end,
    -- What the gate window's address row shows for a surface: its caption and tooltip.
    address_caption = function(surface_name)
      local planet, address = Addresses.of_surface(game.get_surface(surface_name))
      return address and {caption = Addresses.rich_text(address), tooltip = Gui.address_tooltip(planet, address)}
    end,
    -- Puts a planet name into a force's book, as an old save would hold for a removed planet mod.
    add_known = function(force, planet)
      storage.address_book[game.forces[force].index][planet] = true
    end,
    rebuild_addresses = function()
      Addresses.rebuild(storage.gates)
    end,
    state = function(id)
      local record = Gate.get(id)
      return record and {name = record.name, partner = record.partner, incoming = record.incoming,
        enabled = record.enabled, open = record.open, receiving = record.receiving == true,
        target = record.target, dial_planet = record.dial_planet, chevron = Gate.chevron(record),
        failure = record.dial_failure and record.dial_failure.reason, exit_missing = record.exit_missing,
        critical = record.critical, frozen = record.frozen, dial_dhd = record.dial_dhd}
    end,
    -- A gate's circuit posts (scripts/radio.lua): control, status, transmit, and receive.
    posts = function(id)
      local record = Gate.get(id)
      local radio = record and Radio.ensure(record)
      return radio and {control = radio.control, status = radio.status, transmit = radio.transmit, receive = radio.receive}
    end,
    -- The iris: fit one, set its window switch, and read how far it is closed (nil without one).
    fit_iris = function(id)
      return Gate.fit_iris(Gate.get(id))
    end,
    start_iris_site = function(id)
      return Gate.start_iris_site(Gate.get(id))
    end,
    iris_build = function(id)
      return Gate.iris_build_share(Gate.get(id))
    end,
    set_iris = function(id, closed)
      Gate.set_iris_closed(Gate.get(id), closed)
    end,
    iris = function(id)
      local record = Gate.get(id)
      return record and record.iris and record.iris.progress
    end,
    -- The locale key of a gate's status line in its window.
    status_key = function(id)
      local line = Gui.status(Gate.get(id))
      return line and line[1]
    end,
    -- A test link: gate `a` dials gate `b` as soon as it can, skipping the planet rules, so the transfer
    -- and railway cases can use two gates on one surface. With `b` nil the link and any connection end.
    pair = function(a, b)
      local record = Gate.get(a)
      if not record then
        return false
      end
      -- Refused while a train passes through the gate: re-linking an open test link switches it at once,
      -- with no cut, so the train in transit would be lost.
      local busy = Railway.in_transfer(record) or (record.partner and Gate.get(record.partner)
        and Railway.in_transfer(Gate.get(record.partner)))
      if busy and b ~= record.test_partner then
        return false
      end
      record.test_partner = b
      if record.partner and record.partner ~= b then
        -- An open gate switches to the new gate at once, veil formed, as Stargate 0.1's pairing did,
        -- so the suite's timings hold when it re-links a gate that is already open.
        local was_open = record.open
        Gate.disconnect(record)
        local target = b and Gate.get(b)
        if was_open and target and not target.partner and not target.incoming then
          record.dial_planet = Gate.TEST_LINK
          Gate.connect(record, target)
          record.veil_from, record.open = nil, true
          target.veil_from, target.receiving = nil, true
          Gate.refresh(target)
        end
      end
      Gate.refresh(record)
      return true
    end,
    set_target = function(id, planet)
      Gate.set_target(Gate.get(id), planet)
    end,
    dhd = function(id)
      local entry = storage.dhds and storage.dhds[id]
      local callout = entry and Dhd.callout_text(entry)
      local store = entry and entry.heat_store
      return entry and {gate = entry.gate, status = entry.entity.valid and entry.entity.custom_status
        and entry.entity.custom_status.label[1], callout = callout and callout[1],
        frozen = entry.entity.valid and entry.entity.frozen, glow = entry.glow_level,
        heat = store and store.valid and store.temperature or nil}
    end,
    -- The lights drawn on a gate's dialing console (scripts/console_lights.lua): the chevrons shown
    -- and the sprite of each light still drawn, in order.
    console_lights = function(id)
      local record = Gate.get(id)
      local lights = record and record.console_lights
      if not lights then return nil end
      local sprites = {}
      for _, object in pairs(lights.objects) do
        if object.valid then sprites[#sprites + 1] = object.sprite end
      end
      return {count = lights.count, sprites = sprites}
    end,
    -- The ring's turning track (scripts/ring.lua): the frame shown, whether it is turning for a dial,
    -- and which of its drawings are valid.
    ring = function(id)
      local record = Gate.get(id)
      local ring = record and record.ring
      local drawn = {}
      for key, object in pairs(record and record.ring_fx or {}) do
        drawn[key] = object.valid
      end
      return ring and {frame = ring.frame, turning = ring.plan ~= nil, drawn = drawn}
    end,
    press_dome = function(id, glyphs)
      return Dhd.press_dome(storage.dhds[id], glyphs)
    end,
    -- Why the dome refused (remote.call returns only the first value).
    press_dome_reason = function(id, glyphs)
      local _, reason = Dhd.press_dome(storage.dhds[id], glyphs)
      return reason
    end,
    -- Starts a fresh log of the gate sounds played (Gate.play); `sounds` returns it.
    record_sounds = function()
      storage.sound_log = {}
    end,
    sounds = function()
      return storage.sound_log
    end,
    chevrons = function(id)
      local record = Gate.get(id)
      return record and #(record.chevron_lights or {}) or 0
    end,
    wired = function(id)
      return Gate.wired(Gate.get(id))
    end,
    primary = function(planet)
      local record = Gate.primary(planet)
      return record and record.entity.unit_number
    end,
    can_station = function(force)
      return Railway.can_enable(game.forces[force])
    end,
    rebuild = rebuild,
    -- A gate's outputs as a save from before IDC's removal left them: the critical countdown in slot
    -- 10, and no record of what is shown (Gate.rebuild clears it on a configuration change).
    legacy_outputs = function(id)
      local record = Gate.get(id)
      local unit = record and record.output
      if not (unit and unit.valid) then
        return false
      end
      unit.get_or_create_control_behavior().get_section(1).set_slot(10,
        {value = {type = "virtual", name = "bte-sgn-critical-ticks", quality = "normal"}, min = 77})
      record.shown_outputs = nil
      return true
    end,
    output_slot = function(id, slot)
      local record = Gate.get(id)
      local unit = record and record.output
      local filter = unit and unit.valid and unit.get_or_create_control_behavior().get_section(1).get_slot(slot)
      return filter and filter.value and filter.value.name or nil
    end,
    force_legacy_state = function(a, b, mode)
      local ra = Gate.get(a)
      if ra and mode then
        ra.railway = mode
      end
    end,
    set_enabled = function(id, enabled)
      Gate.set_enabled(Gate.get(id), enabled)
    end,
    set_keep_charged = function(id, keep)
      Gate.set_keep_charged(Gate.get(id), keep)
    end,
    rail_transfers = function()
      return #storage.rail_transfers
    end,
    rail_guards = function()
      return table_size(storage.rail_guard or {})
    end,
    active_gates = function()
      return table_size(storage.active_gates or {})
    end,
    exits = function()
      return table_size(storage.exits or {})
    end,
    keep_charged = function(id)
      local record = Gate.get(id)
      return record and record.keep_charged == true
    end,
    write_condition_values = function(id, signal, comparator_index, constant_text)
      Gui.write_condition_values(Gate.get(id), signal, comparator_index, constant_text)
    end,
    set_station = function(id, mode)
      return Railway.set_mode(Gate.get(id), mode)
    end,
    -- Makes a station gate look built by an earlier layout: no hidden rails, the station at the ring.
    forget_layout = function(id)
      local record = Gate.get(id)
      for _, rail in pairs(record.rails) do
        if rail.valid and rail.name == "bte-sgn-rail-hidden" then
          rail.destroy()
        end
      end
      record.station.teleport({record.station.position.x, record.station.position.y - 4})
      record.rail_layout = nil
    end,
    station = function(id)
      return Railway.station(Gate.get(id))
    end,
    can_enter = function(entity, id)
      return Transfer.can_enter(entity, {entity = {unit_number = id}})
    end,
    mark_arrived = function(entity, id)
      Transfer.mark_arrived(entity, Gate.get(id).entity)
    end,
    is_open = function(id)
      return Gate.is_open(Gate.get(id))
    end,
    circuit_allows = function(id)
      return Gate.circuit_allows(Gate.get(id))
    end,
    charge = function(id)
      return Gate.charge(Gate.get(id))
    end,
    -- Empties the store and returns what arrived from the network in the last update.
    take_charge = function(id)
      return Gate.take_charge(Gate.get(id))
    end,
    set_charge = function(id, joules)
      local store = Gate.get(id).bank
      store.charge = joules
      store.decay_from = nil
    end,
    bank = function(id)
      return Gate.get(id).bank
    end,
    -- A belt slot: {"send" or "receive", the tier, whether it is linked}, or {} when empty.
    belt_slot = function(id, slot)
      local mode, tier, linked = Belts.slot(Gate.get(id), slot)
      return mode and {mode, tier, linked} or {}
    end,
    power_flow = function(id)
      return Gate.power_flow(Gate.get(id))
    end,
    destination = function(id, x, y)
      local surface, position = Gate.destination(Gate.get(id), {x = x, y = y})
      return surface and {surface = surface.name, x = position.x or position[1], y = position.y or position[2]}
    end
  })
end
