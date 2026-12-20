-- The Dial Home Device (PLAN.md, "Dialing"; prototypes/dhd.lua): a pedestal that links to the nearest
-- gate of its force within LINK_RANGE tiles. A gate takes one DHD; a second one near it stays unlinked
-- and says so in its status. A linked, unfrozen DHD makes its gate the planet's primary gate, and the
-- gate dials faster, at less energy, checking the destination first (scripts/gate.lua). Its window
-- is the glyph keypad: an address book of known planets, the 32 coordinate glyphs, and the dome that
-- sets the gate's destination.
--
-- storage.dhds[DHD unit number] = {entity = LuaEntity, gate = gate unit number or nil}
-- The gate's record holds the link back as record.dhd.
local Gate = require("scripts.gate")
local Addresses = require("scripts.addresses")

local Dhd = {}

local NAME = "bte-sgn-dhd"
Dhd.NAME = NAME
-- How far a DHD may stand from the gate's footprint, in tiles, to link to it.
local LINK_RANGE = 6
-- Half the gate's 14-tile footprint, about its centre.
local GATE_HALF = 7
local WINDOW = "bte_sgn_dhd_window"
-- Bumped when the window's layout changes, so a window saved open is rebuilt (docs/dev/factorio-gui.md).
local LAYOUT_VERSION = 1

function Dhd.init_storage()
  storage.dhds = storage.dhds or {}
  storage.dhd_open = storage.dhd_open or {}
  storage.dhd_entered = storage.dhd_entered or {}
end

-- The squared distance from a DHD to the nearest edge of a gate's footprint (0 when touching).
local function distance2(entity, record)
  Gate.geometry(record)
  local dx = math.max(0, math.abs(entity.position.x - record.cx) - GATE_HALF)
  local dy = math.max(0, math.abs(entity.position.y - record.cy) - GATE_HALF)
  return dx * dx + dy * dy
end

local function show_status(entry)
  local entity = entry.entity
  if not entity.valid then
    return
  end
  local gate = entry.gate and Gate.get(entry.gate)
  if gate and entity.frozen then
    entity.custom_status = {diode = defines.entity_status_diode.red, label = {"bte-sgn-dhd.frozen", gate.name}}
  elseif gate then
    entity.custom_status = {diode = defines.entity_status_diode.green, label = {"bte-sgn-dhd.linked", gate.name}}
  else
    entity.custom_status = {diode = defines.entity_status_diode.red, label = {"bte-sgn-dhd.unlinked"}}
  end
end

-- The DHD linked to a gate record, if it is valid.
function Dhd.of_gate(record)
  local entry = record.dhd and storage.dhds and storage.dhds[record.dhd]
  if entry and entry.entity.valid and entry.gate == record.entity.unit_number then
    return entry
  end
  return nil
end

-- Links an unlinked DHD to the nearest gate of its force in range that has no DHD yet, other than
-- `skip` (a gate being removed).
local function link(entry, skip)
  local entity = entry.entity
  local best, best_d
  for id, record in pairs(storage.gates) do
    if id ~= skip and record.entity.valid and record.entity.force == entity.force
        and record.entity.surface == entity.surface and not Dhd.of_gate(record) then
      local d = distance2(entity, record)
      if d <= LINK_RANGE * LINK_RANGE and (not best or d < best_d or (d == best_d and id < best.entity.unit_number)) then
        best, best_d = record, d
      end
    end
  end
  entry.gate = best and best.entity.unit_number or nil
  if best then
    best.dhd = entity.unit_number
    Gate.refresh(best)
  end
  show_status(entry)
end

-- Unlinked DHDs near `record`, nearest first, try to link again (a gate built or freed).
local function relink_near(record)
  local candidates = {}
  for _, entry in pairs(storage.dhds or {}) do
    if entry.entity.valid and not entry.gate and entry.entity.surface == record.entity.surface then
      candidates[#candidates + 1] = entry
    end
  end
  table.sort(candidates, function(a, b)
    local da, db = distance2(a.entity, record), distance2(b.entity, record)
    return da < db or (da == db and a.entity.unit_number < b.entity.unit_number)
  end)
  for _, entry in ipairs(candidates) do
    if Dhd.of_gate(record) then
      return
    end
    link(entry)
  end
end

function Dhd.register(entity)
  if not (entity and entity.valid) then
    return
  end
  Dhd.init_storage()
  -- It never crafts: its machine is only there to freeze on Aquilo.
  entity.disabled_by_script = true
  local entry = storage.dhds[entity.unit_number] or {entity = entity}
  storage.dhds[entity.unit_number] = entry
  if not (entry.gate and Gate.get(entry.gate)) then
    link(entry)
  end
end

function Dhd.removed(entity)
  local entry = storage.dhds and storage.dhds[entity.unit_number]
  if not entry then
    return
  end
  storage.dhds[entity.unit_number] = nil
  local record = entry.gate and Gate.get(entry.gate)
  if record and record.dhd == entity.unit_number then
    record.dhd = nil
    relink_near(record)
    Gate.refresh(record)
  end
end

-- A new gate may take an unlinked DHD nearby.
function Dhd.gate_built(record)
  relink_near(record)
end

-- A gate gone: its DHD looks for another gate.
function Dhd.gate_removed(id)
  for _, entry in pairs(storage.dhds or {}) do
    if entry.gate == id then
      entry.gate = nil
      if entry.entity.valid then
        link(entry, id)
      end
    end
  end
end

-- On init and configuration change: adopt every DHD and check every link.
function Dhd.rebuild()
  Dhd.init_storage()
  for id, entry in pairs(storage.dhds) do
    if not entry.entity.valid then
      storage.dhds[id] = nil
    end
  end
  for _, surface in pairs(game.surfaces) do
    for _, entity in pairs(surface.find_entities_filtered({name = NAME})) do
      Dhd.register(entity)
    end
  end
  for _, record in pairs(storage.gates or {}) do
    if record.dhd and not Dhd.of_gate(record) then
      record.dhd = nil
    end
  end
  for _, entry in pairs(storage.dhds) do
    show_status(entry)
  end
end

-- The window -------------------------------------------------------------------------------------

local function entered(player_index)
  storage.dhd_entered[player_index] = storage.dhd_entered[player_index] or {}
  return storage.dhd_entered[player_index]
end

local function window_of(player)
  local window = player.gui.screen[WINDOW]
  return window and window.valid and window or nil
end

local function close(player)
  local window = window_of(player)
  if window then
    window.destroy()
  end
  storage.dhd_open[player.index] = nil
end

local function find(element, name)
  if element.name == name then
    return element
  end
  for _, child in pairs(element.children) do
    local found = find(child, name)
    if found then
      return found
    end
  end
end

-- The entered glyphs, then the gate's own point of origin, as rich text.
local function entered_caption(player, record)
  local glyphs = entered(player.index)
  if #glyphs == 0 then
    return {"bte-sgn-dhd.nothing-entered"}
  end
  local parts = {}
  for _, number in ipairs(glyphs) do
    parts[#parts + 1] = "[virtual-signal=" .. Addresses.glyph_signal(number) .. "]"
  end
  local _, own = Addresses.of_surface(record and record.entity.surface)
  if #glyphs == 6 and own then
    parts[#parts + 1] = " [virtual-signal=" .. own.origin_signal .. "]"
  end
  return table.concat(parts)
end

local open

local function refresh(player)
  local window = window_of(player)
  if not window then
    return
  end
  local entry = storage.dhds[storage.dhd_open[player.index] or 0]
  if not (entry and entry.entity.valid) then
    -- Its DHD is gone.
    close(player)
    return
  end
  if window.tags.layout_version ~= LAYOUT_VERSION then
    open(player, entry)
    return
  end
  local record = entry.gate and Gate.get(entry.gate)
  find(window, "bte_sgn_dhd_gate").caption = record and {"bte-sgn-dhd.linked", record.name} or {"bte-sgn-dhd.unlinked"}
  find(window, "bte_sgn_dhd_entered").caption = entered_caption(player, record)
  -- What the gate really dials: a wired gate's circuit input overrides its window and this keypad.
  local target = record and Gate.dial_target(record)
  local location = target and prototypes.space_location[target]
  local caption = target and {"bte-sgn-dhd.target", location and location.localised_name or target} or {"bte-sgn-dhd.no-target"}
  if record and target and target ~= record.target then
    caption = {"", caption, " ", {"bte-sgn-dhd.by-circuit"}}
  end
  find(window, "bte_sgn_dhd_target").caption = caption
end

open = function(player, entry)
  close(player)
  local window = player.gui.screen.add({type = "frame", name = WINDOW, direction = "vertical", tags = {layout_version = LAYOUT_VERSION}})
  storage.dhd_entered[player.index] = {}
  local titlebar = window.add({type = "flow", direction = "horizontal"})
  titlebar.drag_target = window
  titlebar.add({type = "label", caption = {"entity-name.bte-sgn-dhd"}, style = "frame_title", ignored_by_interaction = true})
  local filler = titlebar.add({type = "empty-widget", style = "draggable_space_header", ignored_by_interaction = true})
  filler.style.height = 24
  filler.style.horizontally_stretchable = true
  titlebar.add({type = "sprite-button", name = "bte_sgn_dhd_close", style = "frame_action_button",
    sprite = "utility/close", tooltip = {"gui.close-instruction"}})
  local inner = window.add({type = "frame", style = "inside_shallow_frame_with_padding", direction = "vertical"})
  inner.add({type = "label", name = "bte_sgn_dhd_gate"})
  inner.add({type = "label", name = "bte_sgn_dhd_target"})
  -- The address book: clicking a planet presses its six glyphs.
  inner.add({type = "label", caption = {"bte-sgn-dhd.address-book"}, style = "caption_label"}).style.top_margin = 8
  local book = inner.add({type = "table", column_count = 4})
  local record = entry.gate and Gate.get(entry.gate)
  local own = record and Gate.planet_of(record)
  for _, name in ipairs(Addresses.known(entry.entity.force)) do
    local address = Addresses.of_planet(name)
    if address and name ~= own then
      book.add({type = "button", name = "bte_sgn_dhd_planet_" .. name, tags = {planet = name},
        caption = {"", "[virtual-signal=" .. address.origin_signal .. "] ", prototypes.space_location[name].localised_name}})
    end
  end
  -- The keypad: the 32 coordinate glyphs.
  inner.add({type = "label", caption = {"bte-sgn-dhd.keypad"}, style = "caption_label"}).style.top_margin = 8
  local keys = inner.add({type = "table", column_count = 8})
  for n = 1, 32 do
    local signal = Addresses.glyph_signal(n)
    keys.add({type = "sprite-button", name = "bte_sgn_dhd_key_" .. n, tags = {glyph = n},
      sprite = "virtual-signal/" .. signal, tooltip = prototypes.virtual_signal[signal].localised_name})
  end
  local row = inner.add({type = "flow", direction = "horizontal"})
  row.style.top_margin = 8
  row.style.vertical_align = "center"
  row.add({type = "label", name = "bte_sgn_dhd_entered"})
  row.add({type = "empty-widget"}).style.horizontally_stretchable = true
  row.add({type = "button", name = "bte_sgn_dhd_clear", caption = {"bte-sgn-dhd.clear"}})
  row.add({type = "button", name = "bte_sgn_dhd_disengage", caption = {"bte-sgn-dhd.disengage"},
    tooltip = {"bte-sgn-dhd.disengage-tooltip"}})
  row.add({type = "button", name = "bte_sgn_dhd_dome", style = "confirm_button", caption = {"bte-sgn-dhd.dome"},
    tooltip = {"bte-sgn-dhd.dome-tooltip"}})
  storage.dhd_open[player.index] = entry.entity.unit_number
  window.force_auto_center()
  player.opened = window
  refresh(player)
end

-- Presses the dome: the entered glyphs, if they are a planet's address, become the gate's destination.
-- Plays a DHD sound at the DHD, logged like the gate's (Gate.play) for tests.
local function play(entry, name)
  entry.entity.surface.play_sound({path = "bte-sgn-" .. name, position = entry.entity.position})
  if storage.sound_log then
    storage.sound_log[#storage.sound_log + 1] = {tick = game.tick, dhd = entry.entity.unit_number, sound = name}
  end
end

-- The centre dome, pressed: its sound plays whether or not the glyphs dial anything.
function Dhd.press_dome(entry, glyphs)
  play(entry, "dhd-dome")
  local record = entry.gate and Gate.get(entry.gate)
  if not record then
    return false, {"bte-sgn-dhd.unlinked"}
  end
  local planet = Addresses.from_coordinates(glyphs)
  if not planet then
    return false, {"bte-sgn-dhd.no-such-address"}
  end
  if planet == Gate.planet_of(record) then
    return false, {"bte-sgn-gui.status-own-planet"}
  end
  Gate.set_target(record, planet)
  return true
end

function Dhd.on_opened(event)
  local entity = event.entity
  if not (entity and entity.valid and entity.name == NAME) then
    return
  end
  local player = game.get_player(event.player_index)
  player.opened = nil
  local cursor = player.cursor_stack
  if cursor and cursor.valid_for_read then
    return
  end
  local entry = storage.dhds and storage.dhds[entity.unit_number]
  if entry then
    open(player, entry)
  end
end

function Dhd.on_closed(event)
  if event.element and event.element.valid and event.element.name == WINDOW then
    close(game.get_player(event.player_index))
  end
end

function Dhd.on_click(event)
  local element = event.element
  if not (element and element.valid and element.get_mod() == "bte-stargate-network") then
    return
  end
  local name = element.name
  if name:sub(1, 12) ~= "bte_sgn_dhd_" then
    return
  end
  local player = game.get_player(event.player_index)
  local entry = storage.dhds[storage.dhd_open[player.index] or 0]
  -- A DHD removed without an event stays in storage until Dhd.update prunes it.
  if name == "bte_sgn_dhd_close" or not (entry and entry.entity.valid) then
    close(player)
    player.opened = nil
    return
  end
  local glyphs = entered(player.index)
  local tags = element.tags
  if tags.glyph then
    -- No glyph twice, and six at most.
    for _, n in ipairs(glyphs) do
      if n == tags.glyph then
        return
      end
    end
    if #glyphs < 6 then
      glyphs[#glyphs + 1] = tags.glyph
      play(entry, "dhd-key")
    end
  elseif tags.planet then
    local address = Addresses.of_planet(tags.planet)
    storage.dhd_entered[player.index] = address and {table.unpack(address.coordinates)} or {}
  elseif name == "bte_sgn_dhd_clear" then
    storage.dhd_entered[player.index] = {}
  elseif name == "bte_sgn_dhd_disengage" then
    local record = entry.gate and Gate.get(entry.gate)
    if record then
      Gate.set_target(record, nil)
    end
  elseif name == "bte_sgn_dhd_dome" then
    local ok, reason = Dhd.press_dome(entry, glyphs)
    if ok then
      storage.dhd_entered[player.index] = {}
    else
      player.create_local_flying_text({text = reason, create_at_cursor = true})
      player.play_sound({path = "utility/cannot_build"})
    end
  end
  refresh(player)
end

-- A player entering a cutscene (a gate's transit) or moving surface loses the window: a cutscene
-- clears player.opened without on_gui_closed (docs/dev/factorio-gui.md).
function Dhd.on_player_moved(event)
  local player = game.get_player(event.player_index)
  if player and window_of(player) then
    close(player)
  end
end

-- Every half second: drop DHDs removed without an event, link unlinked ones (a gate may have freed
-- up, been built, or changed force), refresh every status (renamed gates, freezing), and keep open
-- windows current.
function Dhd.update()
  for id, entry in pairs(storage.dhds or {}) do
    if not entry.entity.valid then
      storage.dhds[id] = nil
    else
      if not (entry.gate and Gate.get(entry.gate)) then
        entry.gate = nil
        link(entry)
      end
      show_status(entry)
    end
  end
  for index in pairs(storage.dhd_open or {}) do
    local player = game.get_player(index)
    if player and window_of(player) then
      refresh(player)
    else
      storage.dhd_open[index] = nil
    end
  end
end

return Dhd
