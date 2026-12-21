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
local Gui = require("scripts.gui")
local ConsoleLights = require("scripts.console_lights")

local Dhd = {}

local NAME = "bte-sgn-dhd"
-- Its heat store (prototypes/dhd.lua): a hidden reactor over its footprint, entry.heat_store.
local HEAT_STORE = "bte-sgn-dhd-heat-store"
Dhd.NAME = NAME
-- How far a DHD may stand from the gate's footprint, in tiles, to link to it.
local LINK_RANGE = 6
-- Half the gate's 14-tile footprint, about its centre.
local GATE_HALF = 7
local WINDOW = "bte_sgn_dhd_window"
-- Bumped when the window's layout changes, so a window saved open is rebuilt (docs/dev/factorio-gui.md).
local LAYOUT_VERSION = 4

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

-- Places the console's heat store if it has none: on build, and for consoles from older saves.
local function heat_store(entry)
  local store = entry.heat_store
  if store and store.valid then
    return store
  end
  local entity = entry.entity
  store = entity.surface.create_entity({name = HEAT_STORE, position = entity.position, force = entity.force,
    create_build_effect_smoke = false})
  if store then
    store.destructible = false
  end
  entry.heat_store = store
  return store
end

local function drop_heat_store(entry)
  if entry.heat_store and entry.heat_store.valid then
    entry.heat_store.destroy()
  end
  entry.heat_store = nil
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
  heat_store(entry)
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
  drop_heat_store(entry)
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
      drop_heat_store(entry)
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

-- The planet the DHD stands on (its gate's too) and its address, for the point of origin, the
-- address line, and the book's first entry: there even while the DHD is unlinked.
local function own_address(entry)
  return Addresses.of_surface(entry.entity.surface)
end

-- What the window was built for (its tags): the linked gate (0 for none) and how many planets the
-- force knows. A change in either rebuilds it.
local function built_for(entry, record)
  return record and record.entity.unit_number or 0, #Addresses.known(entry.entity.force)
end

-- An address dialed from here as rich text: six coordinates, then this planet's point of origin.
local function dialed_rich_text(coordinates, own)
  local parts = {}
  for _, number in ipairs(coordinates) do
    parts[#parts + 1] = "[virtual-signal=" .. Addresses.glyph_signal(number) .. "]"
  end
  if own then
    parts[#parts + 1] = " [virtual-signal=" .. own.origin_signal .. "]"
  end
  return table.concat(parts)
end

-- The call-out floating above `entry`'s gate now (Gate.callout_text), shown on the window's top
-- line, or nil.
function Dhd.callout_text(entry)
  local record = entry.gate and Gate.get(entry.gate)
  return record and Gate.callout_text(record)
end

local open

-- The window's top line: the freezing first, then the call-out while one floats above the gate (in
-- the chevrons' colour), else the gate's own status with its lamp, as in the gate window (Gui.status).
local CALLOUT_COLOR = {1, 0.55, 0.15}
-- The address book's width, in pixels at 100 % UI scale.
local BOOK_WIDTH = 320
local function show_status_line(window, entry, record)
  local lamp, label = find(window, "bte_sgn_dhd_lamp"), find(window, "bte_sgn_dhd_status")
  local callout = Dhd.callout_text(entry)
  if entry.entity.frozen then
    lamp.sprite, label.caption, label.style.font_color = "utility/status_not_working", {"bte-sgn-dhd.keypad-frozen"}, {1, 1, 1}
  elseif callout then
    local failed = callout[1] == "bte-sgn-callout.will-not-lock"
    lamp.sprite = failed and "utility/status_not_working" or "utility/status_working"
    label.caption, label.style.font_color = callout, CALLOUT_COLOR
  elseif record then
    local text, sprite = Gui.status(record)
    lamp.sprite, label.caption, label.style.font_color = sprite, text, {1, 1, 1}
  else
    lamp.sprite, label.caption, label.style.font_color = "utility/status_not_working", {"bte-sgn-dhd.unlinked"}, {1, 1, 1}
  end
end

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
  local record = entry.gate and Gate.get(entry.gate)
  local gate, known = built_for(entry, record)
  if window.tags.layout_version ~= LAYOUT_VERSION or window.tags.gate ~= gate or window.tags.known ~= known then
    -- A new layout, a new gate, or a planet learned: built afresh, keeping the glyphs entered and
    -- where the player dragged the window.
    open(player, entry, true)
    return
  end
  -- Refreshed every half second (Dhd.update): a DHD chevron lasts 0.75 s and its call-out 100 ticks,
  -- so every call-out shows.
  show_status_line(window, entry, record)
  find(window, "bte_sgn_dhd_gate").caption = record and {"bte-sgn-dhd.linked", record.name} or {"bte-sgn-dhd.unlinked"}
  -- What the gate really dials: a wired gate's circuit input overrides its window and this keypad.
  local target = record and Gate.dial_target(record)
  local location = target and prototypes.space_location[target]
  local caption = target and {"bte-sgn-dhd.target", location and location.localised_name or target} or {"bte-sgn-dhd.no-target"}
  if record and target and target ~= record.target then
    caption = {"", caption, " ", {"bte-sgn-dhd.by-circuit"}}
  end
  find(window, "bte_sgn_dhd_target").caption = caption
  -- The six glyphs entered so far, in their slots.
  local glyphs = entered(player.index)
  for k = 1, 6 do
    local slot = find(window, "bte_sgn_dhd_slot_" .. k)
    slot.sprite = glyphs[k] and "virtual-signal/" .. Addresses.glyph_signal(glyphs[k]) or nil
  end
end

-- The window, in the game's usual layout: a status line in a subheader; the linked gate, its own
-- address, and its destination; the entered glyphs in six slots and the gate's point of origin; the
-- keypad, with the address book (each planet's icon and the address that dials it) beside it; and a
-- footer with Clear and Disengage on the left and the Dial button on the right.
open = function(player, entry, rebuild)
  local old = window_of(player)
  local location = rebuild and old and old.location
  local glyphs = rebuild and storage.dhd_entered[player.index] or {}
  close(player)
  local record = entry.gate and Gate.get(entry.gate)
  local gate, known = built_for(entry, record)
  local window = player.gui.screen.add({type = "frame", name = WINDOW, direction = "vertical",
    tags = {layout_version = LAYOUT_VERSION, gate = gate, known = known}})
  storage.dhd_entered[player.index] = glyphs
  local titlebar = window.add({type = "flow", direction = "horizontal"})
  titlebar.drag_target = window
  titlebar.add({type = "label", caption = {"entity-name.bte-sgn-dhd"}, style = "frame_title", ignored_by_interaction = true})
  local filler = titlebar.add({type = "empty-widget", style = "draggable_space_header", ignored_by_interaction = true})
  filler.style.height = 24
  filler.style.horizontally_stretchable = true
  titlebar.add({type = "sprite-button", name = "bte_sgn_dhd_close", style = "frame_action_button",
    sprite = "utility/close", tooltip = {"gui.close-instruction"}})

  local body = window.add({type = "frame", style = "inside_shallow_frame", direction = "vertical"})
  local subheader = body.add({type = "frame", style = "subheader_frame", direction = "horizontal"})
  subheader.style.horizontally_stretchable = true
  subheader.style.vertical_align = "center"
  subheader.add({type = "sprite", name = "bte_sgn_dhd_lamp"}).style.left_margin = 8
  local status = subheader.add({type = "label", name = "bte_sgn_dhd_status", style = "bold_label"})
  status.style.left_margin = 4

  local inner = body.add({type = "flow", direction = "vertical"})
  inner.style.padding = 12
  inner.style.vertical_spacing = 4
  inner.add({type = "label", name = "bte_sgn_dhd_gate"})
  local planet, own = own_address(entry)
  local address_row = inner.add({type = "flow", direction = "horizontal"})
  address_row.style.vertical_align = "center"
  address_row.add({type = "label", caption = {"bte-sgn-gui.address"}})
  address_row.add({type = "label", name = "bte_sgn_dhd_address",
    caption = own and Addresses.rich_text(own) or {"bte-sgn-gui.no-address"},
    tooltip = own and Gui.address_tooltip(planet, own) or nil})
  inner.add({type = "label", name = "bte_sgn_dhd_target"})

  local columns = inner.add({type = "flow", direction = "horizontal"})
  columns.style.top_margin = 8
  columns.style.horizontal_spacing = 16
  -- The keypad, with the entered glyphs above it.
  local left = columns.add({type = "flow", direction = "vertical"})
  left.add({type = "label", caption = {"bte-sgn-dhd.keypad"}, style = "caption_label"})
  local slots = left.add({type = "flow", direction = "horizontal"})
  slots.style.vertical_align = "center"
  slots.style.horizontal_spacing = 0
  for k = 1, 6 do
    slots.add({type = "sprite-button", name = "bte_sgn_dhd_slot_" .. k, style = "inventory_slot",
      ignored_by_interaction = true})
  end
  -- The point of origin, which every dial from here ends with.
  local origin = slots.add({type = "sprite-button", style = "inventory_slot", ignored_by_interaction = true,
    sprite = own and "virtual-signal/" .. own.origin_signal or nil})
  origin.style.left_margin = 8
  local keys = left.add({type = "table", column_count = 8})
  keys.style.top_margin = 4
  for n = 1, 32 do
    local signal = Addresses.glyph_signal(n)
    keys.add({type = "sprite-button", name = "bte_sgn_dhd_key_" .. n, tags = {glyph = n},
      sprite = "virtual-signal/" .. signal, tooltip = prototypes.virtual_signal[signal].localised_name})
  end
  -- The address book: each known planet's icon, name, and the address that dials it from here.
  -- Clicking one enters its six glyphs.
  local right = columns.add({type = "flow", direction = "vertical"})
  right.add({type = "label", caption = {"bte-sgn-dhd.address-book"}, style = "caption_label"})
  local book = right.add({type = "frame", style = "deep_frame_in_shallow_frame", direction = "vertical"})
  book.style.minimal_width = BOOK_WIDTH
  book.style.vertically_stretchable = true
  -- One entry: the planet's icon, name, and address, inside a button. A button does not grow to fit
  -- its children: BOOK_WIDTH holds the icon, a name, and seven glyphs, and the addresses sit flush
  -- right, so they line up on both ends. The children ignore the mouse, so the button takes the click.
  local function book_entry(name, caption, glyph_text, enabled, tooltip)
    local button = book.add({type = "button", name = "bte_sgn_dhd_planet_" .. name, tags = {planet = enabled and name or nil},
      style = "list_box_item", tooltip = tooltip, enabled = enabled})
    button.style.width = BOOK_WIDTH
    button.style.height = 36
    local row = button.add({type = "flow", direction = "horizontal", ignored_by_interaction = true})
    row.style.vertical_align = "center"
    row.style.width = BOOK_WIDTH - 16
    -- Each child ignores the mouse too, so a click anywhere on the entry reaches the button.
    row.add({type = "sprite", sprite = "space-location/" .. name, resize_to_sprite = false,
      ignored_by_interaction = true}).style.size = 24
    local label = row.add({type = "label", caption = caption, ignored_by_interaction = true})
    label.style.left_margin = 4
    row.add({type = "empty-widget", ignored_by_interaction = true}).style.horizontally_stretchable = true
    row.add({type = "label", caption = glyph_text, ignored_by_interaction = true})
  end
  -- This planet first, with its own address: a gate cannot dial it, so it is not clickable.
  if planet and own then
    local localised = prototypes.space_location[planet].localised_name
    book_entry(planet, localised, Addresses.rich_text(own), false, {"bte-sgn-dhd.book-here-tooltip"})
  end
  local listed = 0
  for _, name in ipairs(Addresses.known(entry.entity.force)) do
    local address = Addresses.of_planet(name)
    if address and name ~= planet then
      local localised = prototypes.space_location[name].localised_name
      book_entry(name, localised, dialed_rich_text(address.coordinates, own), true, {"bte-sgn-dhd.book-tooltip", localised})
      listed = listed + 1
    end
  end
  if listed == 0 then
    local none = book.add({type = "label", caption = {"bte-sgn-dhd.book-empty"}})
    none.style.padding = 8
    none.style.single_line = false
    none.style.maximal_width = BOOK_WIDTH - 16
  end

  -- The footer, as in the game's dialogs.
  local footer = window.add({type = "flow", style = "dialog_buttons_horizontal_flow", direction = "horizontal"})
  footer.add({type = "button", name = "bte_sgn_dhd_clear", caption = {"bte-sgn-dhd.clear"}})
  footer.add({type = "button", name = "bte_sgn_dhd_disengage", caption = {"bte-sgn-dhd.disengage"},
    tooltip = {"bte-sgn-dhd.disengage-tooltip"}})
  local space = footer.add({type = "empty-widget", style = "draggable_space", ignored_by_interaction = true})
  space.style.horizontally_stretchable = true
  space.style.height = 32
  footer.add({type = "button", name = "bte_sgn_dhd_dome", style = "confirm_button", caption = {"bte-sgn-dhd.dome"},
    tooltip = {"bte-sgn-dhd.dome-tooltip"}})
  storage.dhd_open[player.index] = entry.entity.unit_number
  if location then
    window.location = location
  else
    window.force_auto_center()
  end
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

-- The centre dome, pressed: its sound plays whether or not the glyphs dial anything, unless the
-- console is frozen. A frozen console works like none: its gate gets nothing from it, its keypad
-- included, and its keys are as silent as its dome.
function Dhd.press_dome(entry, glyphs)
  if entry.entity.frozen then
    return false, {"bte-sgn-dhd.keypad-frozen"}
  end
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
  -- A frozen keypad refuses every key, the address book, and Disengage; Close and Clear still work.
  -- The dome refuses in Dhd.press_dome.
  if entry.entity.frozen and (tags.glyph or tags.planet or name == "bte_sgn_dhd_disengage") then
    player.create_local_flying_text({text = {"bte-sgn-dhd.keypad-frozen"}, create_at_cursor = true})
    player.play_sound({path = "utility/cannot_build"})
    return
  end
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
      drop_heat_store(entry)
      storage.dhds[id] = nil
    else
      if not (entry.gate and Gate.get(entry.gate)) then
        entry.gate = nil
        link(entry)
      end
      show_status(entry)
      ConsoleLights.glow(entry, heat_store(entry))
    end
  end
  -- Indices first: a refresh that rebuilds a window closes and reopens it, which edits dhd_open.
  local indices = {}
  for index in pairs(storage.dhd_open or {}) do
    indices[#indices + 1] = index
  end
  for _, index in ipairs(indices) do
    local player = game.get_player(index)
    if player and window_of(player) then
      refresh(player)
    else
      storage.dhd_open[index] = nil
    end
  end
end

return Dhd
