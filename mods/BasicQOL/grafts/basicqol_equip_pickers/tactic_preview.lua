-- BasicQOL special tactic preview (docs/mods/basicqol.md, B9): on the honeycomb of «Change Special Tactics» the preview
-- key (R3 / P) plays the scene the match shows when the focused tactic is used, his or not yet, through the one player of
-- every preview (BasicQOL.event_preview). The screen keeps running under the veil with its input off, as under the game's
-- own dialog, so it comes back on the same tile.
BasicQOL.tactic_preview = BasicQOL.tactic_preview or {}
local Preview = BasicQOL.tactic_preview

Preview.OWNER = "BasicQOL.tactic_preview"
Preview.KEY = @crc:BasicQOL.TechPreview.Play@
Preview.SCREEN = "tactic_preview"          -- its section of the preview's tunables
Preview.events = {}                        -- tactic -> its scene, "" when the match shows none

--- The scene of tactic `tactic`, asked once per tactic; nil without one, or while the scripts give no answer.
function Preview.event_of(tactic)
  local event = Preview.events[tactic]
  if event == nil then
    event = VRFW.host.command(@crc:CMND_BASICQOL_TACTIC_PREVIEW@, tactic)
    if type(event) ~= "string" then
      return nil
    end
    Preview.events[tactic] = event
  end
  return event ~= "" and event or nil
end

--- Whether the preview key plays the focused tactic here.
function Preview.offered()
  local tactic = BasicQOL.tactic_picker.focused
  local player = BasicQOL.event_preview
  return tactic ~= nil and tactic ~= 0 and Preview.event_of(tactic) ~= nil
    and player.context(player.config(Preview.SCREEN)) == ""
end

--- Plays the focused tactic's scene.
function Preview.play()
  local player = BasicQOL.event_preview
  player.start({
    config = player.config(Preview.SCREEN), event = Preview.event_of(BasicQOL.tactic_picker.focused), note = "special tactic",
    cast = function(players, opponents)
      return VRFW.host.command(@crc:CMND_BASICQOL_TACTIC_PREVIEW_CAST@, players, opponents)
    end,
    on_busy = function(on)
      VRFW.menu_input.set(BasicQOL.tactic_picker.RULES.menu, not on)
    end,
  })
end

VRFW.host.wrap_once("OnFunction", Preview.OWNER, function(retail, command, ...)
  if BasicQOL.event_preview.busy then
    return
  end
  if command == Preview.KEY then
    Preview.requested = true
    return
  end
  return retail(command, ...)
end)

VRFW.host.wrap_once("OnBack", Preview.OWNER, function(retail, ...)
  if BasicQOL.event_preview.busy then
    return
  end
  return retail(...)
end)

-- frame-calls: idle frames call nothing (the press comes from the key's input row); a playing preview goes on here.
VRFW.host.wrap_once("Step", Preview.OWNER, function(retail, ...)
  local results = table.pack(BasicQOL.event_preview.frame(retail, ...))
  if Preview.requested then
    Preview.requested = false
    if Preview.offered() then
      Preview.play()
    end
  end
  return table.unpack(results, 1, results.n)
end, { create = true })
