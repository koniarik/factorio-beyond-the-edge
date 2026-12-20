-- Where the ring's nine chevron tips are drawn, for the chevron lights (scripts/gate.lua). Each tip
-- is an offset from the deck centre (record.cx, record.cy, one tile southeast of the entity origin),
-- projected from the V tips in tools/sprites/lib/stargate-parts.js, including lean() and the front
-- face offset. Tips 0 to 8 run counterclockwise from the top, 40 degrees apart; double track hides
-- tips 4 and 5.
local ChevronTips = {}

local tips = {}
local slope = math.tan(math.rad(50))
local radius = 5.05 + (0.15 * 0.64 - 0.25) * 0.78 * 0.85
for i = 0, 8 do
  local angle = math.rad(90 + i * 40)
  local height = 2.8 + radius * math.sin(angle)
  tips[i] = {radius * math.cos(angle) * (1 - 0.0055 * math.max(0, height)), 2 + 0.665 - height / slope}
end

function ChevronTips.tip(i)
  return tips[i]
end

return ChevronTips
