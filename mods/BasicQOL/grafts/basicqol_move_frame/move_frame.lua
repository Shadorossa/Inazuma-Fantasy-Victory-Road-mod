-- BasicQOL move frame: the move rows' focus frame rises in a tab round the badges this mod lays over the row's top edge,
-- registered as a frame provider of VRFW.move_frame (graft vrfw_move_badges); the frames are options.toml
-- [config.move_frame].

local ID = "BasicQOL.move_frame"

VRFW = VRFW or {}
VRFW.move_badge_providers = VRFW.move_badge_providers or {}

-- Registered once per VM.
local registered = false
for _, provider in ipairs(VRFW.move_badge_providers) do
  if type(provider) == "table" and provider.id == ID then
    registered = true
  end
end

if not registered then
  table.insert(VRFW.move_badge_providers, { id = ID, frame = { "BasicQOL", "move_frame" } })
end
