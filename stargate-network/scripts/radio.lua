-- The gate's circuit units (PLAN.md, "Automation"; prototypes/radio.lua; drawn in the gate's picture by
-- tools/sprites/lib/sgn-radio.js), one on each side, each with a red post at its back end and a green
-- post at its front end:
--
-- - The west unit is the gate's own. Control (red) is joined to the gate's circuit connectors by script
--   wires on both colours, so a wire to it is a wire to the gate's input: what the gate dials, Engage
--   when, the iris, IDC, and Primary. Status (green) carries the gate's outputs (scripts/gate.lua,
--   write_outputs), its hidden output combinator wired to it alone, so inputs and outputs never mix.
--   A circuit that reads the outputs to drive the input (such as closing the gate on its open time)
--   joins the two posts with a wire of its own.
-- - The east unit is the radio: while a wormhole is open, signals pass through it both ways, as radio
--   does in the shows. Every tick, what reaches one gate's Transmit (red) is written into the other
--   gate's Receive (green), so it reads there on the next tick, as through a combinator. A closed iris
--   does not stop it: radio passes the iris in the shows, as the IDC does. When the connection closes,
--   Receive is cleared.
--
-- record.radio = {control, status, transmit, receive, shown, slots}.
local Radio = {}

local NAMES = {control = "bte-sgn-gate-control", status = "bte-sgn-gate-status",
  transmit = "bte-sgn-radio-transmit", receive = "bte-sgn-radio-receive"}
-- Each post, in tiles from the gate's centre (one tile south-east of its position): on the side's edge
-- column, the red post at the unit's back end and the green post at its front end. Kept in step with
-- tools/sprites/lib/sgn-radio.js.
local SIDE_X, BACK_Z, FRONT_Z, CENTER = 6.5, 4.72, 6.08, 1
local PLACES = {control = {-SIDE_X, BACK_Z}, status = {-SIDE_X, FRONT_Z}, transmit = {SIDE_X, BACK_Z}, receive = {SIDE_X, FRONT_Z}}
local RED, GREEN = defines.wire_connector_id.circuit_red, defines.wire_connector_id.circuit_green
local SCRIPT = defines.wire_origin.script

local function valid(radio)
  if not radio then
    return false
  end
  for key in pairs(NAMES) do
    if not (radio[key] and radio[key].valid) then
      return false
    end
  end
  return true
end

local function destroy(record)
  local radio = record.radio
  if not radio then
    return
  end
  for key in pairs(NAMES) do
    if radio[key] and radio[key].valid then
      radio[key].destroy()
    end
  end
  record.radio = nil
end
Radio.destroy = destroy

-- Wires the gate's hidden output combinator to the Status post alone, on both colours, taking it off
-- the gate's own connectors (where earlier versions wired it).
function Radio.wire_output(record, output)
  local radio = record.radio
  if not (radio and radio.status and radio.status.valid and output and output.valid) then
    return
  end
  for _, id in pairs({RED, GREEN}) do
    local connector = output.get_wire_connector(id, true)
    connector.disconnect_all(SCRIPT)
    connector.connect_to(radio.status.get_wire_connector(id, true), false, SCRIPT)
  end
end

-- The script wires joining the Control post to the gate's own connectors, remade if any is missing:
-- the gate takes no player wire (prototypes/entities.lua, circuit_wire_max_distance), so these are the
-- only way its input is read, and nothing else would notice them gone.
local function wire_control(gate, control)
  for _, id in pairs({RED, GREEN}) do
    local own, post = gate.get_wire_connector(id, true), control.get_wire_connector(id, true)
    if not post.is_connected_to(own, SCRIPT) then
      post.connect_to(own, false, SCRIPT)
    end
  end
end

-- A gate's posts, placed if it has none (or lost one of them), and wired.
local function ensure(record)
  local radio = record.radio
  if valid(radio) then
    wire_control(record.entity, radio.control)
    return radio
  end
  destroy(record)
  local gate = record.entity
  local surface, position = gate.surface, gate.position
  local cx, cy = position.x + CENTER, position.y + CENTER
  radio = {}
  for key, name in pairs(NAMES) do
    local place = PLACES[key]
    local entity = surface.create_entity({name = name, position = {cx + place[1], cy + place[2]}, force = gate.force,
      create_build_effect_smoke = false})
    if not entity then
      record.radio = radio
      destroy(record)
      return nil
    end
    entity.destructible, entity.operable = false, false
    radio[key] = entity
  end
  wire_control(gate, radio.control)
  record.radio = radio
  Radio.wire_output(record, record.output)
  return radio
end
Radio.ensure = ensure

-- Whether a player wired the gate's Control post.
function Radio.control_wired(record)
  local radio = record.radio
  local control = radio and radio.control
  if not (control and control.valid) then
    return false
  end
  for _, id in pairs({RED, GREEN}) do
    local connector = control.get_wire_connector(id, false)
    if connector then
      for _, connection in pairs(connector.connections) do
        if connection.origin ~= SCRIPT then
          return true
        end
      end
    end
  end
  return false
end

-- Every UPDATE_TICKS (control.lua): every finished gate has its posts.
function Radio.maintain()
  for _, record in pairs(storage.gates or {}) do
    if record.entity.valid then
      ensure(record)
    end
  end
end

-- What reaches a gate's Transmit post, as the filters of a constant combinator section, and a key that
-- changes only when they do. The post's own output is empty, so this is the player's network alone.
local function heard(radio)
  local signals = radio.transmit.get_signals(RED, GREEN)
  local filters, parts = {}, {}
  for i, s in ipairs(signals or {}) do
    local signal = s.signal
    local quality = signal.quality or "normal"
    filters[i] = {value = {type = signal.type or "item", name = signal.name, quality = quality}, min = s.count}
    parts[i] = (signal.type or "item") .. ":" .. signal.name .. ":" .. quality .. "=" .. s.count
  end
  return filters, table.concat(parts, ",")
end

-- Writes `filters` into a gate's Receive post, slot by slot, unless it already shows them (`key`).
local function show(radio, filters, key)
  if radio.shown == key then
    return
  end
  local behavior = radio.receive.get_or_create_control_behavior()
  if behavior.sections_count == 0 then
    behavior.add_section()
  end
  local section = behavior.get_section(1)
  for i, filter in ipairs(filters) do
    section.set_slot(i, filter)
  end
  for i = #filters + 1, radio.slots or 0 do
    section.clear_slot(i)
  end
  radio.slots = #filters
  radio.shown = key
end

-- Every tick (control.lua): each open connection's radio, both ways; a gate no longer connected has its
-- Receive cleared once.
function Radio.update()
  local gates = storage.gates
  if not gates then
    return
  end
  local live = {}
  for id, record in pairs(gates) do
    local target = record.partner and gates[record.partner]
    if target and record.entity.valid and target.entity.valid then
      local a, b = ensure(record), ensure(target)
      if a and b then
        local filters, key = heard(a)
        show(b, filters, key)
        filters, key = heard(b)
        show(a, filters, key)
        live[id], live[record.partner] = true, true
      end
    end
  end
  for id, record in pairs(gates) do
    local radio = record.radio
    if not live[id] and radio and radio.shown and radio.shown ~= "" and radio.receive and radio.receive.valid then
      show(radio, {}, "")
    end
  end
end

return Radio
