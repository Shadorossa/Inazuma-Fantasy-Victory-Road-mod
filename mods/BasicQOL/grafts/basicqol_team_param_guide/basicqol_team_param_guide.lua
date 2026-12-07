-- BasicQOL team parameter guide (soccer_formation_menu, soccer_team_dock_menu, team_dock_formation_menu): the team bonus
-- entry of the footer is drawn like the other prompts: its pill and the team build icon stay hidden, the prompt
-- styles are the footer's, and the colour tags of its text are dropped.
BasicQOL = BasicQOL or {}
BasicQOL.team_param_guide = BasicQOL.team_param_guide or {}
local guide = BasicQOL.team_param_guide
guide.LAYER = @crc:mainmenu01_18_team_parameter_button_guide@
guide.PILL = @crc:_guide_base01@
guide.BUILD_ICON = @crc:_icon_build_dmy01@
guide.BUTTON = @crc:_text_btn01@
guide.TEXT = @crc:_text_guide01@
guide.BUTTON_STYLE = @crc:fs_48_cc_2d0_btn@
guide.TEXT_STYLE = @crc:fs_guide01@
-- Retail ids whose names are not known: named here by what they are.
guide.DEFAULT_TEXT = 1938000735       -- menu_text: the retail entry text, with its colour tags
guide.HAS_OWN_TEXT = 2149480449       -- () -> true when the screen sets its own entry text

-- A text without its colour tags ([C...] ... [C]).
local function plain(s)
  return (string.gsub(s, "%[C[%w_]*%]", ""))
end

local function restyle(index)
  index = index or 0
  local menu = funcLuaMenuCommand
  menu(@crc:CMND_SET_MESH_VISIBLE@, guide.LAYER, guide.PILL, false, index)
  menu(@crc:CMND_SET_MESH_VISIBLE@, guide.LAYER, guide.BUILD_ICON, false, index)
  menu(VRFW.commands.TEXT_STYLE, guide.LAYER, index, guide.BUTTON, guide.BUTTON_STYLE)
  menu(VRFW.commands.TEXT_STYLE, guide.LAYER, index, guide.TEXT, guide.TEXT_STYLE)
  if not funcLuaCommand(guide.HAS_OWN_TEXT) then
    menu(@crc:CMND_SET_MENU_TEXT_STRING@, guide.LAYER, guide.TEXT, plain(VRFW.host.text(guide.DEFAULT_TEXT)), index)
  end
  menu(@crc:CMND_UPDATE_TEXT_PLATE@, guide.LAYER, index, guide.TEXT)
  guide.styled[index] = true
end

-- Retail shows the pill and the build icon again on every dock change; a parent menu shows the layer of its child;
-- any script may set the entry's text.
local function on_command(next_command, id, layer, a, b, ...)
  if layer ~= guide.LAYER then
    return next_command(id, layer, a, b, ...)
  end
  if id == @crc:CMND_SET_MESH_VISIBLE@ then
    if a == guide.BUILD_ICON or a == guide.PILL then
      b = false
    end
    return next_command(id, layer, a, b, ...)
  end
  if id == @crc:CMND_SET_MENU_TEXT_STRING@ then
    if a == guide.TEXT and type(b) == "string" then
      b = plain(b)
    end
    return next_command(id, layer, a, b, ...)
  end
  local results = table.pack(next_command(id, layer, a, b, ...))
  if b == true and not guide.closed[a or 0] then
    restyle(a)
  end
  return table.unpack(results, 1, results.n)
end

-- Instances of the guide layer restyled since their last setup: an open with no setup keeps what the instance held.
guide.styled = {}

-- Instances of the guide layer a script closed: the team dock closes it in its own OnSetupLayer when the screen sets no
-- entry text; restyling the closed instance went with a close / setup loop of that layer every frame (owner log).
guide.closed = {}

-- Records which instances of the guide layer a script closes or opens.
local function on_open_close(next_command, id, layer, index, ...)
  if layer == guide.LAYER then
    guide.closed[index or 0] = id == @crc:CMND_CLOSE_LAYER@ or nil
  end
  return next_command(id, layer, index, ...)
end

-- OnSetupLayer: restyles the instance unless the screen's own setup just closed it.
local function on_setup_layer(layer, index)
  if layer ~= guide.LAYER then
    return
  end
  guide.styled[index or 0] = nil
  if not guide.closed[index or 0] then
    restyle(index)
  end
end

-- OnOpenLayer: the instance is open again, whoever opened it; restyled unless it still holds its style (the team dock
-- closes and opens it every frame with no setup: owner log 2026-12-05, about 40,000 opens in 10 minutes).
local function on_open_layer(layer, index)
  if layer == guide.LAYER then
    guide.closed[index or 0] = nil
    if not guide.styled[index or 0] then
      restyle(index)
    end
  end
end

VRFW.host.hook_command({@crc:CMND_SET_MESH_VISIBLE@, @crc:CMND_SET_LAYER_VISIBLE@, @crc:CMND_SET_MENU_TEXT_STRING@}, on_command,
  "BasicQOL.team_param_guide", {menu = true, priority = VRFW.host.INNERMOST})
VRFW.host.hook_command({@crc:CMND_CLOSE_LAYER@, @crc:CMND_OPEN_LAYER@}, on_open_close,
  "BasicQOL.team_param_guide.open_close", {menu = true, priority = VRFW.host.INNERMOST})

--@lib vrfw_block_helpers.lua#Wrap,WrapAfter
WrapAfter("BasicQOL.team_param_guide", "OnSetupLayer", on_setup_layer)
WrapAfter("BasicQOL.team_param_guide", "OnOpenLayer", on_open_layer)
