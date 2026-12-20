-- Belts through the gate (stargate-network/README.md, "Belts"): a player's belt at a slot outside the
-- gate's front sets the slot up, sending or receiving by its direction and at its tier; the slots back
-- up until a connection opens, then carry items to the far gate; the kawoosh destroys the player's
-- belts but not the slots, which carry on once robots rebuild them; a closed iris or the connection's
-- end unlinks them, and travel is one way; a mined belt clears its slot; an underground entrance
-- pointing in sets up none; a station mode's rails take slots and give them back; a belt turned by a
-- script turns its slot; and a gate removed takes its runs. Fails loudly
-- on the first deviation.
local GATE = "bte-sgn-gate"
local N, S = defines.direction.north, defines.direction.south
-- Slot x positions on a gate at {0, 0} (centre {1, 1}), and the tile just outside its front.
local SLOT_X = {-1.5, -0.5, 0.5, 1.5, 2.5, 3.5}
local OUTSIDE_Y = 8.5
local FAR_Y = 30.5

local function fail(message)
  error("STARGATE_BELT_TEST_FAIL [" .. (storage.phase or "setup") .. "]: " .. message)
end

local function expect(label, actual, expected)
  local a, e = serpent.line(actual), serpent.line(expected)
  if a ~= e then
    fail(label .. ": expected " .. e .. ", got " .. a)
  end
end

local function test(name, ...)
  return remote.call("bte-sgn-test", name, ...)
end

local function lab(name)
  local surface = game.create_surface(name)
  surface.generate_with_lab_tiles = true
  surface.request_to_generate_chunks({0, 16}, 3)
  surface.force_generate_chunk_requests()
  return surface
end

-- A straight line of belts at x from the gate's front to FAR_Y.
local function line(surface, name, x, direction)
  for y = OUTSIDE_Y, FAR_Y do
    surface.create_entity({name = name, position = {x, y}, direction = direction, force = "player", raise_built = true})
  end
end

local function items(surface, x)
  local n = 0
  for _, belt in pairs(surface.find_entities_filtered({type = "transport-belt", area = {{x - 0.4, OUTSIDE_Y - 0.4}, {x + 0.4, FAR_Y + 0.4}}})) do
    for l = 1, 2 do
      n = n + #belt.get_transport_line(l)
    end
  end
  return n
end

local function slot(gate, i)
  return test("belt_slot", gate.unit_number, i)
end

-- The belt pictures a gate draws on `surface`: four tiles a slot, the top one stretched to the deck.
local function pictures(surface)
  local drawn, stretched = 0, 0
  for _, object in pairs(rendering.get_all_objects("bte-stargate-network")) do
    if object.type == "animation" and object.surface == surface and object.animation == "bte-sgn-belt-conveyor" then
      drawn = drawn + 1
      stretched = stretched + ((object.y_scale or 1) > 1.1 and 1 or 0)
    end
  end
  return drawn, stretched
end

-- How many of the drawings named `name` (or starting with it, `prefix`) a gate draws on `surface`, and
-- how many show.
local function drawn(surface, name, prefix)
  local count, shown = 0, 0
  for _, object in pairs(rendering.get_all_objects("bte-stargate-network")) do
    local id = object.type == "sprite" and object.sprite or object.type == "animation" and object.animation
    if id and object.surface == surface and (id == name or (prefix and id:find(name, 1, true) == 1)) then
      count = count + 1
      shown = shown + (object.visible and 1 or 0)
    end
  end
  return count, shown
end

-- The frost a gate draws over its slots' belts on `surface`: how many, and how many show.
local function frost(surface)
  return drawn(surface, "bte-sgn-belt-frozen-", true)
end

local function revive(surface)
  for _, ghost in pairs(surface.find_entities_filtered({name = "entity-ghost"})) do
    ghost.revive({raise_revive = true})
  end
end

local steps = {
  {1, function()
    for _, name in pairs({"bte-sgn-experimental-gates", "construction-robotics", "bte-sgn-rail-transit", "bte-sgn-iris"}) do
      game.forces.player.technologies[name].researched = true
    end
    local ba, bb = lab("bte-test-belt-a"), lab("bte-test-belt-b")
    local a = ba.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    local b = bb.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    ba.create_entity({name = "substation", position = {-10, -6}, force = "player"})
    local source = ba.create_entity({name = "bte-sgn-test-belt-power", position = {-12, -6}, force = "player"})
    source.power_production, source.electric_buffer_size, source.energy = 1e9, 1e10, 1e10
    storage.b = {ba = ba, bb = bb, a = a, b = b}
    -- Sending: a turbo belt into slot 1. Receiving: a fast belt out of the far gate's slot 6, its mirror
    -- image, as someone walking through would see it.
    line(ba, "turbo-transport-belt", SLOT_X[1], N)
    line(bb, "fast-transport-belt", SLOT_X[6], S)
    -- An underground belt's exit, pointing into slot 6, makes it send at its own tier.
    ba.create_entity({name = "express-underground-belt", position = {SLOT_X[6], OUTSIDE_Y}, direction = N, type = "output",
      force = "player", raise_built = true})
    -- The one-way rule: a receiving belt at the dialing gate's slot 2, a sending one opposite it at the
    -- far gate's slot 5.
    ba.create_entity({name = "turbo-transport-belt", position = {SLOT_X[2], OUTSIDE_Y}, direction = S, force = "player", raise_built = true})
    bb.create_entity({name = "turbo-transport-belt", position = {SLOT_X[5], OUTSIDE_Y}, direction = N, force = "player", raise_built = true})
    -- An underground belt's entrance pointing in cannot feed the gate: no slot.
    bb.create_entity({name = "underground-belt", position = {SLOT_X[3], OUTSIDE_Y}, direction = N, type = "input",
      force = "player", raise_built = true})
    storage.feed = {surface = ba, position = {SLOT_X[1], FAR_Y}}
  end},
  {10, function()
    storage.phase = "slots"
    local k = storage.b
    expect("the turbo belt makes slot 1 send", slot(k.a, 1), {"send", "turbo-transport-belt", false})
    expect("the far fast belt makes slot 6 receive", slot(k.b, 6), {"receive", "fast-transport-belt", false})
    expect("an underground belt sends at its tier", slot(k.a, 6), {"send", "express-transport-belt", false})
    expect("slots without a belt are empty", slot(k.a, 4), {})
    expect("an underground entrance pointing in sets up no slot", slot(k.b, 3), {})
    expect("the gate lays a run under each slot", k.ba.count_entities_filtered({type = "linked-belt"}), 3)
    expect("and draws each slot's belt, five tiles, its top one stretched into the ring", {pictures(k.ba)}, {15, 3})
    -- Slots 1, 2, and 6 in use: slots 1 and 2 share the strip between them, so five edges of five tiles.
    expect("and the studded edge strips beside them", (drawn(k.ba, "bte-sgn-belt-edge")), 25)
  end},
  {240, function()
    storage.phase = "closed"
    local k = storage.b
    expect("closed, the belt backs up", items(k.ba, SLOT_X[1]) > 50, true)
    expect("and nothing arrives", items(k.bb, SLOT_X[6]), 0)
    test("pair", k.a.unit_number, k.b.unit_number)
  end},
  {1, function()
    storage.phase = "kawoosh"
  end, ready = function()
    return test("state", storage.b.a.unit_number).partner ~= nil
  end},
  -- After the kawoosh (90 ticks) and the veil (120).
  {130, function()
    local k = storage.b
    expect("the kawoosh destroyed the player's belt at the slot", k.ba.find_entity("turbo-transport-belt", {SLOT_X[1], OUTSIDE_Y}), nil)
    expect("but the slot keeps its setting", slot(k.a, 1)[1], "send")
    expect("and its run", k.ba.count_entities_filtered({type = "linked-belt"}), 3)
    -- The robots' work.
    revive(k.ba)
    revive(k.bb)
  end},
  {300, function()
    storage.phase = "open"
    local k = storage.b
    expect("open, the slots are linked", slot(k.a, 1)[3], true)
    expect("and items arrive at the far gate, at the mirrored slot", items(k.bb, SLOT_X[6]) > 20, true)
    -- Mirrored lanes too: the feed's left lane (iron, west going north) comes out on the far belt's
    -- left lane (east going south), and its right lane (copper) on the right.
    local far = k.bb.find_entity("fast-transport-belt", {SLOT_X[6], OUTSIDE_Y + 2})
    local left, right = far.get_transport_line(1).get_contents(), far.get_transport_line(2).get_contents()
    local function only(contents, name)
      local n = 0
      for _, item in pairs(contents) do
        if item.name ~= name then return false end
        n = n + item.count
      end
      return n > 0
    end
    expect("the left lane carries the left lane's iron", only(left, "iron-plate"), true)
    expect("the right lane carries the right lane's copper", only(right, "copper-plate"), true)
    expect("a sending slot with no receiving slot opposite is not linked", slot(k.a, 6)[3], false)
    expect("the receiving gate's sending slot is not linked: travel is one way", slot(k.b, 5)[3], false)
    test("fit_iris", k.b.unit_number)
    test("set_iris", k.b.unit_number, true)
  end},
  {100, function()
    storage.phase = "iris"
    local k = storage.b
    expect("behind a closed far iris, the slots are unlinked", slot(k.a, 1)[3], false)
    storage.count = items(k.bb, SLOT_X[6])
  end},
  {60, function()
    local k = storage.b
    expect("and nothing more arrives", items(k.bb, SLOT_X[6]), storage.count)
    test("set_iris", k.b.unit_number, false)
  end},
  {100, function()
    storage.phase = "disconnect"
    local k = storage.b
    expect("the iris open, they are linked again", slot(k.a, 1)[3], true)
    test("set_enabled", k.a.unit_number, false)
  end},
  {30, function()
    local k = storage.b
    expect("the connection over, they are unlinked", slot(k.a, 1)[3], false)
    storage.phase = "mined"
    k.ba.find_entity("turbo-transport-belt", {SLOT_X[1], OUTSIDE_Y}).destroy({raise_destroy = true})
  end},
  {5, function()
    local k = storage.b
    expect("a mined belt clears its slot", slot(k.a, 1), {})
    expect("and its run", k.ba.count_entities_filtered({type = "linked-belt"}), 2)
    expect("what was on the run is spilled, not lost", k.ba.count_entities_filtered({name = "item-on-ground"}) > 0, true)
    storage.phase = "rails"
    k.ba.create_entity({name = "turbo-transport-belt", position = {SLOT_X[3], OUTSIDE_Y}, direction = N, force = "player", raise_built = true})
  end},
  {5, function()
    local k = storage.b
    expect("slot 3 sends", slot(k.a, 3)[1], "send")
    expect("one lane in the middle", test("set_station", k.a.unit_number, "single"), true)
  end},
  {10, function()
    local k = storage.b
    expect("the lane's rails take slot 3", slot(k.a, 3), {})
    expect("slot 6, clear of them, stays", slot(k.a, 6)[1], "send")
    expect("station mode off", test("set_station", k.a.unit_number, nil), true)
  end},
  {10, function()
    local k = storage.b
    expect("without the rails, slot 3 is set up again from its belt", slot(k.a, 3)[1], "send")
    -- Turned by a script, which raises no event.
    k.ba.find_entity("turbo-transport-belt", {SLOT_X[3], OUTSIDE_Y}).direction = S
  end},
  {40, function()
    local k = storage.b
    expect("a belt turned round turns its slot round", slot(k.a, 3)[1], "receive")
    storage.phase = "removed"
    k.a.destroy({raise_destroy = true})
  end},
  {5, function()
    local k = storage.b
    expect("the gate's runs go with it", k.ba.count_entities_filtered({type = "linked-belt"}), 0)
    expect("and so do their pictures", pictures(k.ba), 0)
    expect("and the edge strips and their light", (drawn(k.ba, "bte-sgn-belt-edge", true)), 0)
    -- At the far gate: a belt destroyed with no ghost clears its slot; one that leaves a ghost keeps
    -- it until the ghost is removed.
    storage.phase = "gone"
    k.bb.find_entity("turbo-transport-belt", {SLOT_X[5], OUTSIDE_Y}).destroy()
    k.bb.find_entity("fast-transport-belt", {SLOT_X[6], OUTSIDE_Y}).die()
  end},
  {40, function()
    local k = storage.b
    expect("a belt destroyed with no ghost clears its slot", slot(k.b, 5), {})
    expect("one waiting as a ghost keeps it", slot(k.b, 6)[1], "receive")
    k.bb.find_entities_filtered({name = "entity-ghost", position = {SLOT_X[6], OUTSIDE_Y}})[1].destroy()
  end},
  {40, function()
    local k = storage.b
    expect("its ghost removed, the slot is cleared", slot(k.b, 6), {})
    -- Frost: a gate on Aquilo, cold, with a belt at its first slot.
    storage.phase = "frost"
    local aquilo = game.planets.aquilo.create_surface()
    aquilo.request_to_generate_chunks({0, 16}, 3)
    aquilo.force_generate_chunk_requests()
    local tiles = {}
    for x = -20, 20 do for y = -16, 36 do tiles[#tiles + 1] = {name = "refined-concrete", position = {x, y}} end end
    aquilo.set_tiles(tiles)
    for _, entity in pairs(aquilo.find_entities_filtered({area = {{-20, -16}, {20, 36}}})) do
      if entity.valid and entity.type ~= "character" then entity.destroy() end
    end
    storage.aquilo = aquilo
    storage.cold = aquilo.create_entity({name = GATE, position = {0, 0}, force = "player", raise_built = true})
    line(aquilo, "fast-transport-belt", SLOT_X[1], N)
  end},
  {60, function()
    expect("the cold gate on Aquilo is frozen", test("state", storage.cold.unit_number).frozen, true)
    expect("its slot is set up", slot(storage.cold, 1)[1], "send")
    local count, shown = frost(storage.aquilo)
    expect("frost is drawn over each of the slot's five tiles", count, 5)
    expect("and shows while the gate is frozen", shown, 5)
    count, shown = drawn(storage.aquilo, "bte-sgn-belt-conveyor-light")
    expect("the conveyor's light is drawn on each tile", count, 5)
    expect("but out while the gate is frozen", shown, 0)
    count = drawn(storage.aquilo, "bte-sgn-belt-edge")
    expect("a lone slot has an edge strip on both sides of each tile", count, 10)
    count, shown = drawn(storage.aquilo, "bte-sgn-belt-edge-light")
    expect("their studs are drawn", count, 10)
    expect("but out too", shown, 0)
    for _, store in pairs(storage.aquilo.find_entities_filtered({name = "bte-sgn-heat-store"})) do
      store.temperature = 100
    end
  end},
  {1, function()
    local count, shown = frost(storage.aquilo)
    expect("the frost stays drawn", count, 5)
    expect("but no longer shows once the gate is warm", shown, 0)
    count, shown = drawn(storage.aquilo, "bte-sgn-belt-conveyor-light")
    expect("the conveyor's light is back", shown, 5)
    count, shown = drawn(storage.aquilo, "bte-sgn-belt-edge-light")
    expect("and the studs'", shown, 10)
    log("STARGATE_BELT_TEST_PASS: slots from belts, tiers, backing up, linking, the kawoosh, the iris, mining, rails, and frost")
  end, ready = function()
    local _, shown = frost(storage.aquilo)
    return test("state", storage.cold.unit_number).frozen == false and shown == 0
  end},
}

-- Runs the steps in order: each waits its ticks, then for its `ready` check if it has one (up to
-- 1800 ticks more), then runs. Meanwhile the feed belt's far end is kept full.
script.on_event(defines.events.on_tick, function()
  local feed = storage.feed
  if feed then
    local belt = feed.surface.find_entity("turbo-transport-belt", feed.position)
    for l = 1, 2 do
      local lane = belt and belt.get_transport_line(l)
      if lane and lane.can_insert_at_back() then
        lane.insert_at_back({name = l == 1 and "iron-plate" or "copper-plate", count = 1})
      end
    end
  end
  storage.step = storage.step or 1
  local step = steps[storage.step]
  if not step then
    return
  end
  storage.due = storage.due or game.tick + step[1]
  if game.tick < storage.due then
    return
  end
  if step.ready and not step.ready() then
    if game.tick > storage.due + 1800 then
      fail("step " .. storage.step .. " was never ready")
    end
    return
  end
  step[2]()
  storage.step, storage.due = storage.step + 1, nil
end)
