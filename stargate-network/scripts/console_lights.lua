-- The dialing console's lights (prototypes/dhd.lua: its glow sprites, one a key and one a rim lens),
-- drawn as its gate dials. Its rim lenses light with its gate's chevrons, chevron k with the gate's
-- k-th; on its own gate's dial, the key of each chevron's glyph lights as that chevron encodes and
-- the centre lens lights at "Chevron seven locked"; its cyan lamp lights with the first chevron.
-- All of it goes dark with the gate's chevrons (Gate's clear_chevrons). A frozen console stays
-- dark: it works like no console. The console is found through its gate's link (record.dhd);
-- gate.lua calls this module, which never requires gate.lua or dhd.lua (dhd.lua requires gate.lua).
--
-- record.console_lights = {console = unit number, count = chevrons shown, objects = {LuaRenderObject}}
local Addresses = require("scripts.addresses")

local ConsoleLights = {}

local SPRITE = "bte-sgn-dhd-"
-- Chevrons one to six encode the address's six coordinates; the seventh locks the point of origin,
-- which is the centre lens, not a key.
local COORDINATES = 6

-- The gate's console, if it is still linked to this gate (as Gate's dhd_of checks): a stale
-- record.dhd must never light another gate's console.
local function console(record)
  local entry = record.dhd and storage.dhds and storage.dhds[record.dhd]
  local entity = entry and entry.gate == record.entity.unit_number and entry.entity
  return entity and entity.valid and entity or nil
end

-- Drawn just over the building, with the entity as its target, so it goes when the console does.
-- "higher-object-under" lies above every object, so the lights also draw over a character or
-- building standing just south of the console, as the gate's chevron lights do over the gate.
local function draw(entity, layer)
  return rendering.draw_sprite({sprite = SPRITE .. layer, target = entity, surface = entity.surface,
    render_layer = "higher-object-under"})
end

function ConsoleLights.clear(record)
  for _, object in pairs(record.console_lights and record.console_lights.objects or {}) do
    if object.valid then
      object.destroy()
    end
  end
  record.console_lights = nil
end

--- Shows `lit` chevrons on the gate's console. The keys and the centre lens are its own dial's: shown
--- while the gate has a dial target (record.dial_planet), from the first chevron until the connection
--- closes, so a console thawed or rebuilt after the lock still shows its address.
function ConsoleLights.show(record, lit)
  local entity = console(record)
  if not entity or lit == 0 or entity.frozen then
    ConsoleLights.clear(record)
    return
  end
  local shown = record.console_lights
  if shown and (shown.console ~= entity.unit_number or lit < shown.count) then
    ConsoleLights.clear(record)
    shown = nil
  end
  shown = shown or {console = entity.unit_number, count = 0, objects = {}}
  local own_dial = record.dial_planet ~= nil
  local address = own_dial and Addresses.of_planet(record.dial_planet)
  local coordinates = address and address.coordinates
  if shown.count == 0 then
    shown.objects[#shown.objects + 1] = draw(entity, "glow-lights")
  end
  for k = shown.count + 1, lit do
    shown.objects[#shown.objects + 1] = draw(entity, "chevron-" .. k)
    if coordinates and k <= COORDINATES and coordinates[k] then
      shown.objects[#shown.objects + 1] = draw(entity, "key-" .. coordinates[k])
    elseif own_dial and k == COORDINATES + 1 then
      shown.objects[#shown.objects + 1] = draw(entity, "glow-dome")
    end
  end
  shown.count = lit
  record.console_lights = shown
end

-- The hot console: its hose and glyphs glowing as a heated pipe does (prototypes/dhd.lua,
-- bte-sgn-dhd-heat and bte-sgn-dhd-heat-glyphs), by its heat store's temperature, as the gate's glow
-- is (Gate's show_glow): fading in from 350 °C, full at 1,000 °C. entry.glow_fx holds the two drawings.
local GLOW_FROM, GLOW_FULL = 350, 1000
function ConsoleLights.glow(entry, store)
  local level = store and store.valid and math.max(0, math.min(1, (store.temperature - GLOW_FROM) / (GLOW_FULL - GLOW_FROM))) or 0
  local fx = entry.glow_fx
  local drawn = fx and fx[1].valid and fx[2].valid
  if level <= 0.01 then
    for _, object in pairs(fx or {}) do
      if object.valid then object.destroy() end
    end
    entry.glow_fx, entry.glow_level = nil, nil
    return
  end
  local colour = {r = level, g = level, b = level, a = level}
  if drawn then
    if entry.glow_level ~= level then
      fx[1].color, fx[2].color = colour, colour
    end
  else
    local entity = entry.entity
    -- `tint`, as for the gate's glow: draw_sprite ignores a `color` key.
    fx = {}
    for _, layer in ipairs({"heat", "heat-glyphs"}) do
      fx[#fx + 1] = rendering.draw_sprite({sprite = SPRITE .. layer, target = entity, surface = entity.surface,
        render_layer = "higher-object-under", tint = colour})
    end
  end
  entry.glow_fx, entry.glow_level = fx, level
end

return ConsoleLights
