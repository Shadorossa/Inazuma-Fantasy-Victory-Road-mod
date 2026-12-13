-- The pachanga grafts' shared pieces (the bank, the dock, the formation screens and the kit pickers), taken with
-- --@lib victoryroaddeluxe_pachanga_kit.lua#<Section>.
--@section WrapOnce --- A global wrapped once per graft, never over its own wrapper.
-- global `name` becomes make(previous) (VRFW.host.chain) unless it already is a wrapper listed in `mine`; true when wrapped
local function PachangaWrapOnce(mine, name, make)
  local current = rawget(_ENV, name)
  if type(current) ~= "function" or mine[current] then
    return false
  end
  return VRFW.host.chain(name, function(previous)
    local wrapper = make(previous)
    mine[wrapper] = true
    return wrapper
  end)
end
--@section StoryPlay --- Whether the game plays its story mode.
-- true while the game plays its story mode (CMND_GET_PLAY_GAME_MODE answers the story's play mode, Game.PlayModeStory)
local function PachangaStoryPlay()
  return VRFW.host.command(@crc:CMND_GET_PLAY_GAME_MODE@) == 2
end
--@section KeepHidden --- Layers kept hidden and out of focus while a 5v5 team shows.
-- the layers of set `layers` stay hidden and out of focus while on() answers true; after the game updates the synergy
-- button of one of them, hide() runs again; hooks named `owner`_layer_visible, _layer_focus and _synergy_button
local function PachangaKeepHidden(owner, layers, on, hide)
  local menu = {menu = true}
  VRFW.host.hook_command(@crc:CMND_SET_LAYER_VISIBLE@, function(nxt, id, layer, index, visible, ...)
    if visible and layers[layer] and on() then
      return nxt(id, layer, index, false, ...)
    end
    return nxt(id, layer, index, visible, ...)
  end, owner .. "_layer_visible", menu)
  VRFW.host.hook_command(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, function(nxt, id, layer, enabled, ...)
    if enabled and layers[layer] and on() then
      return nxt(id, layer, false, ...)
    end
    return nxt(id, layer, enabled, ...)
  end, owner .. "_layer_focus", menu)
  VRFW.host.hook_command({@crc:CMND_UPDATE_SYNERGY_BUTTON@, VRFW.commands.SYNERGY_BUTTON_REFRESH}, function(nxt, id, layer, ...)
    local r = table.pack(nxt(id, layer, ...))
    if layers[layer] and on() then
      hide()
    end
    return table.unpack(r, 1, r.n)
  end, owner .. "_synergy_button", menu)
end
