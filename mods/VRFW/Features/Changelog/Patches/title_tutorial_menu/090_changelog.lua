

local CMD = {
  SESSION = VRFW.commands.VRFW_CHANGELOG_SESSION,   -- () -> open, pages
  PAGE = VRFW.commands.VRFW_CHANGELOG_PAGE,         -- (page) -> title, rows
  LINE = VRFW.commands.VRFW_CHANGELOG_LINE,         -- (page, row) -> text, icon texture (0 = none)
}
local MENU = VRFW.name_ids.title_tutorial_menu
local L_FIRST = 3998288799                           -- title11_03_title_first_explanation (focus + CMD_ENTER)
local L_SHEET = 3239012785                           -- win04_37_update_feature_list_locator
local L_ITEM = 972319352                             -- win04_33_reverse_lookup_list_item (8 instances)
local N_TITLE, N_EXPLAIN, N_ICON = VRFW.name_ids._text_title01, VRFW.name_ids._text_explain01, VRFW.name_ids.icon_mode_dmy01
local M_ICON = 3391924283
local N_OFF1, N_OFF2, N_TEXT = VRFW.name_ids.offset01, VRFW.name_ids.offset02, VRFW.name_ids.text
local G4TX = 2310203263                              -- #/menu/10_win/win04/win04_33/win04_33.g4tx
local A_OPEN = 71445658                              -- Open
local C = {
  TEXT = VRFW.commands.SET_MENU_TEXT_STRING,          -- CMND_SET_MENU_TEXT_STRING (layer, node, string[, idx])
  LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,  -- (layer, idx, bool)
  MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,  -- (layer, mesh, bool, idx)
  MENU_ACTIVE = 1558704558,   -- (menu, bool)
  CLOSE_MENU = VRFW.commands.CLOSE_MENU_OBJECT,     -- CMND_CLOSE_MENU_OBJECT
  CLOSE_LAYER = VRFW.commands.CLOSE_LAYER, CLOSE_ARRAY = VRFW.commands.CLOSE_LAYER_ARRAY, OPEN_LAYER = VRFW.commands.OPEN_LAYER, OPEN_ARRAY = VRFW.commands.OPEN_LAYER_ARRAY,
  IS_OPEN = VRFW.commands.IS_OPEN_LAYER, IS_CLOSING = 1907056693, IS_LOADING = VRFW.commands.IS_LOADING_LAYER, LAYER_NUM = VRFW.commands.GET_CREATE_LAYER_NUM,
  ANIME = VRFW.commands.PLAY_ANIME_TYPE, ANIME_END = VRFW.commands.IS_END_ANIME_TYPE, TEXTURE = 558735651,
  TITLE_STYLE = 2333948100, ITEM_SETUP = 2628464193, GROUP_INDEX = VRFW.commands.GET_GROUP_INDEX, GROUP_OFFSET = 541357333,
  FIT = 2301937025, FIT_APPLY = 1595998683,
}

local sheet = {on = false, page = 0, pages = 0, title = "", n = 0, lines = {}, icons = {}, fit = 1, co = nil, state = 0}

local CL_Call = VRFW.host.command

local function CL_Wait(f)
  while not f() do
    coroutine.yield()
  end
end

local function CL_Load(p)
  sheet.page, sheet.n, sheet.lines, sheet.icons, sheet.head = p, 0, {}, {}, {}
  local title, rows = CL_Call(CMD.PAGE, p)
  --- Internal: title text of the current changelog page.
  sheet.title = type(title) == "string" and title or ""
  rows = type(rows) == "number" and rows or 0
  for i = 0, math.min(rows, 8) - 1 do
    local s, icon = CL_Call(CMD.LINE, p, i)
    sheet.lines[i + 1] = type(s) == "string" and s or ""
    sheet.icons[i + 1] = type(icon) == "number" and icon or 0
    -- icon of the header this row belongs to (a page always starts with a header)
    if sheet.icons[i + 1] ~= 0 or i == 0 then
      sheet.head[i + 1] = sheet.icons[i + 1]
    else
      sheet.head[i + 1] = sheet.head[i]
    end
    --- Internal: number of line rows filled on the current changelog page.
    sheet.n = i + 1
  end
end

-- the rows' texts (retail SetupUpdateFeatureListItemText)
local function CL_Texts()
  --- Internal: 1 once the line texts were fitted to the item layers.
  sheet.fit = 1
  local num = funcLuaMenuCommand(C.LAYER_NUM, L_ITEM) or 0
  for i = 0, num - 1 do
    if sheet.n <= i then
      break
    end
    funcLuaMenuCommand(C.TEXT, L_ITEM, N_EXPLAIN, sheet.lines[i + 1], i)
    local f = funcLuaMenuCommand(C.FIT, L_ITEM, i, N_EXPLAIN, N_OFF1, 108, 1476)
    if type(f) == "number" then
      sheet.fit = math.min(sheet.fit, f)
    end
  end
end

-- open the window with the current page (retail UpdateToUpdateFeatureDisplay, welcome flag on)
local function CL_Display()
  --- Internal: display state of the changelog sheet (1 = showing).
  sheet.state = 1
  local num = funcLuaMenuCommand(C.LAYER_NUM, L_ITEM) or 0
  CL_Wait(function() return num < 1 or not funcLuaMenuCommand(C.IS_LOADING, L_ITEM, 0) end)
  CL_Wait(function() return not funcLuaMenuCommand(C.IS_CLOSING, L_SHEET) end)
  CL_Wait(function() return num < 1 or funcLuaMenuCommand(C.IS_CLOSING, L_ITEM, 0) ~= true end)
  funcLuaMenuCommand(C.TEXT, L_SHEET, N_TITLE, sheet.title)
  funcLuaMenuCommand(C.OPEN_LAYER, L_SHEET)
  funcLuaMenuCommand(C.OPEN_ARRAY, L_ITEM)
  CL_Wait(function() return funcLuaMenuCommand(C.IS_OPEN, L_SHEET) end)
  CL_Wait(function() return num < 1 or funcLuaMenuCommand(C.IS_OPEN, L_ITEM, 0) ~= false end)
  CL_Wait(function() return funcLuaMenuCommand(C.ANIME_END, L_SHEET, 0, A_OPEN, 0) end)
  CL_Wait(function() return num < 1 or funcLuaMenuCommand(C.ANIME_END, L_ITEM, 0, N_TEXT) ~= false end)
  for i = 0, math.min(num, sheet.n) - 1 do
    funcLuaMenuCommand(C.LAYER_VISIBLE, L_ITEM, i, true)
  end
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
  sheet.state = 2
end

local function CL_OnInit(nxt)
  nxt()
  local open, pages = CL_Call(CMD.SESSION)
  --- Internal: true when the changelog session is open with at least one page.
  sheet.on = open == true and type(pages) == "number" and pages > 0
  sheet.co, sheet.state = nil, 0
  if sheet.on then
    --- Internal: number of changelog pages of the session.
    sheet.pages = pages
    CL_Load(0)
  end
end

local function CL_OnSetupLayer(nxt, a1, a2)
  if not sheet.on then
    return nxt(a1, a2)
  end
  if a1 == L_FIRST then
    return                    -- the welcome pages are the game's; never in a mods sheet
  elseif a1 == L_ITEM then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
  elseif a1 == L_SHEET then
    --- Internal: coroutine that displays the changelog sheet.
    sheet.co = coroutine.create(CL_Display)
    funcLuaMenuCommand(C.TITLE_STYLE, a1, a2, N_TITLE, 1811747504)
    funcLuaMenuCommand(C.TEXT, a1, N_TITLE, sheet.title)
  else
    return nxt(a1, a2)                 -- the black background
  end
end

local function CL_OnOpenLayer(nxt, a1, a2)
  if not sheet.on then
    return nxt(a1, a2)
  end
  if a1 == L_ITEM then
    if a2 == 0 then
      CL_Texts()
    end
    funcLuaMenuCommand(C.ITEM_SETUP, a1, a2, 883)
    if sheet.n - 1 < a2 then
      funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
      return
    end
    local icon = sheet.icons[a2 + 1] or 0
    local tex = icon ~= 0 and icon or (sheet.head[a2 + 1] or 0)
    if tex ~= 0 then
      funcLuaMenuCommand(C.TEXTURE, a1, G4TX, tex, N_ICON, 0, a2)
    end
    funcLuaMenuCommand(C.MESH_VISIBLE, a1, M_ICON, icon ~= 0, a2)
    local g = funcLuaMenuCommand(C.GROUP_INDEX, a1, a2, N_TEXT)
    funcLuaMenuCommand(C.GROUP_OFFSET, a1, N_OFF1, g, a2)
    funcLuaMenuCommand(C.FIT_APPLY, a1, N_OFF1, 0, sheet.fit, a2, true, N_TEXT)
  elseif a1 == L_SHEET then
    if sheet.n >= 5 and sheet.n < 7 then
      funcLuaMenuCommand(C.ANIME, a1, a2, N_OFF2, 2, VRFW.name_ids.win)
      funcLuaMenuCommand(C.ANIME, a1, a2, N_OFF1, 0, VRFW.name_ids.win)
    elseif sheet.n >= 7 then
      funcLuaMenuCommand(C.ANIME, a1, a2, N_OFF1, 2, VRFW.name_ids.win)
      funcLuaMenuCommand(C.ANIME, a1, a2, N_OFF2, 0, VRFW.name_ids.win)
    end
  end
end

local function CL_OnDecideFocus(nxt, a1, a2)
  if not sheet.on then
    return nxt(a1, a2)
  end
  if a1 ~= L_FIRST or sheet.state ~= 2 then
    return
  end
  if sheet.page + 1 >= sheet.pages then
    sheet.state = 3
    funcLuaCommand(C.CLOSE_MENU, MENU)
  else
    funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
    funcLuaMenuCommand(C.CLOSE_LAYER, L_SHEET)
    funcLuaMenuCommand(C.CLOSE_ARRAY, L_ITEM)
    CL_Load(sheet.page + 1)
    sheet.co = coroutine.create(CL_Display)
  end
end

local function CL_Step(nxt)
  if not sheet.on then
    return nxt()
  end
  if sheet.co ~= nil then
    local ok, err = coroutine.resume(sheet.co)
    if not ok then
      sheet.co = nil
      VRFW.logger.new("changelog")("error", tostring(err))
      funcLuaCommand(C.CLOSE_MENU, MENU)       -- never leave the player stuck on a broken sheet
    elseif coroutine.status(sheet.co) == "dead" then
      sheet.co = nil
    end
  end
end

if VRFW.host ~= nil then
  for point, fn in pairs({OnInit = CL_OnInit, OnSetupLayer = CL_OnSetupLayer, OnOpenLayer = CL_OnOpenLayer,
                          OnDecideFocus = CL_OnDecideFocus, Step = CL_Step}) do
    VRFW.host.on("title_tutorial_menu", point, {id = "changelog.sheet", phase = "around", fn = fn})
  end
end

-- Internal: for the tests
VRFW.changelog_sheet = sheet
