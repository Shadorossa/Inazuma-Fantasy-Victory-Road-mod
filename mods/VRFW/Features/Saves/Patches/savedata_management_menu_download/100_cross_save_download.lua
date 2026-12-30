-- Cross-save download (docs/framework/save-slots.md §2.1): the game of the cloud takes the place of the active slot's.
-- Once the player confirmed it, every slot is backed up and the reset guard lets the slot's saves through until the
-- screen is over: a cloud game with less play time or fewer players is no wiped game. Without a backup the guard stays.
if VRFW.host ~= nil then
  local C = VRFW.commands
  local BACK_TO_LIST = 615921234        -- the layer group the screen asks for when it ends without a download

  local function replacing(on)
    return VRFW.host.command(C.VRFW_SLOT_REPLACE, on and 1 or 0)
  end

  VRFW.host.hook_command(C.CROSS_SAVE_DOWNLOAD, function(next_call, ...)
    local stored, set = VRFW.host.command(C.VRFW_BACKUP_NOW, "cross_save_download")
    if stored == true then
      replacing(true)
    else
      VRFW.host.note("VRFW.cross_save_download", "no backup (" .. tostring(set) .. "): the reset guard stays on")
    end
    return next_call(...)
  end, "VRFW.cross_save_download")

  VRFW.host.hook_command(C.FADE, function(next_call, id, cover, ...)
    if cover == 1 then
      replacing(false)
    end
    return next_call(id, cover, ...)
  end, "VRFW.cross_save_download.done")

  VRFW.host.hook_command(C.ON_CHANGE_LAYER_GROUP, function(next_call, id, group, ...)
    if group == BACK_TO_LIST then
      replacing(false)
    end
    return next_call(id, group, ...)
  end, "VRFW.cross_save_download.back", { menu = true })
end
