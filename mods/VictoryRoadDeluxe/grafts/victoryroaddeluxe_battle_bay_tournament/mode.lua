-- The top row of the Campaign grid: the custom team pick's count and its key (CMD_VICTORYROADDELUXE_BATTLE_BAY_MODE_SWITCH,
-- polled on MENU_CTRL). No mode selector: the Modes hub has one card per mode (Campaign, Tournament, League), so the
-- grid opens on the mode picked there and cannot switch to another (owner 2026-11-26).
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_tournament_mode_selector = {
  BG = @crc:victoryroaddeluxe_battle_bay_mode_bg@,
  PILL = @crc:victoryroaddeluxe_battle_bay_mode_pill@,
  TXT = @crc:victoryroaddeluxe_battle_bay_mode_txt@,
  ATLAS = "#/menu/220_img/victoryroaddeluxe_battle_bay_mode_art/victoryroaddeluxe_battle_bay_mode_art.g4tx",
  SPR_BG = @crc:victoryroaddeluxe_battle_bay_mode_art_bg@, SPR_ON = @crc:victoryroaddeluxe_battle_bay_mode_art_on@, SPR_OFF = @crc:victoryroaddeluxe_battle_bay_mode_art_off@,
  KEY = @crc:CMD_VICTORYROADDELUXE_BATTLE_BAY_MODE_SWITCH@,       -- the mod's rebindable action (MENU_CTRL)
  READY_BTN = @crc:cmn03_04_cmn_button_b_graphic_text@ --[[cmn03_04_cmn_button_b_graphic_text: the ready balloon's button, retail Y there]],
  -- the row's pill slots (one per Battle Bay mode in the old selector's art: the pick row hides them)
  MODES = { "campaign", "tournament", "league" },
  -- Geometry in screen px (y down)
  CX = 960, Y = 34, BG_EXTRA = 6, BG_H = 56, PILL_W = 172, PILL_H = 44, PILL_GAP = 6, KEY_W = 40, GAP = 8, PAD = 10,
  TEXT_S = 0.85, KEY_S = 0.85, DIM = 0.55, LOCK = 0.6, PRIO_TXT = 697,
  Q = 36, NODE_QUAD = @crc:icon_new01@, MESH_QUAD = @crc:_icon_new01@,
  N = {},
  shown = {}, opened = {}, atlas = nil, labels = {},
}
VictoryRoadDeluxe.battle_bay_tournament_mode_selector.N[VictoryRoadDeluxe.battle_bay_tournament_mode_selector.BG], VictoryRoadDeluxe.battle_bay_tournament_mode_selector.N[VictoryRoadDeluxe.battle_bay_tournament_mode_selector.PILL], VictoryRoadDeluxe.battle_bay_tournament_mode_selector.N[VictoryRoadDeluxe.battle_bay_tournament_mode_selector.TXT] = 1, #VictoryRoadDeluxe.battle_bay_tournament_mode_selector.MODES, #VictoryRoadDeluxe.battle_bay_tournament_mode_selector.MODES + 1
VictoryRoadDeluxe.battle_bay_tournament_mode_selector.TEXT = @crc:_text_guide01@
-- Commands this file sends in either menu.
VictoryRoadDeluxe.battle_bay_tournament.DISARM = VictoryRoadDeluxe.battle_bay_tournament.DISARM or @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_DISARM@
VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT = VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT or @crc:CMND_VRFW_RULE_ENGINE_SELECT@
VictoryRoadDeluxe.battle_bay_tournament_mode_selector.BTN = @crc:_text_btn01@
VictoryRoadDeluxe.battle_bay_tournament_mode_selector.PLATE_BASE = @crc:_win_guide_base01@

-- The logger is created on first use.
function VictoryRoadDeluxe.battle_bay_tournament_mode_log(...)
  VictoryRoadDeluxe.battle_bay_tournament_mode_selector.logger = VictoryRoadDeluxe.battle_bay_tournament_mode_selector.logger or VRFW.logger.new("VictoryRoadDeluxe.battle_bay_tournament_mode")
  VictoryRoadDeluxe.battle_bay_tournament_mode_selector.logger(...)
end

local function same(layer, i, state)
  local M = VictoryRoadDeluxe.battle_bay_tournament_mode_selector
  local k = tostring(layer) .. ":" .. tostring(i)
  if M.shown[k] == state then
    return true
  end
  M.shown[k] = state
  return false
end

-- Opens every selector layer instance once (they are not opened with their group).
local function open_all()
  local M = VictoryRoadDeluxe.battle_bay_tournament_mode_selector
  for layer, n in pairs(M.N) do
    for i = 0, n - 1 do
      local k = tostring(layer) .. ":" .. i
      if not M.opened[k] then
        M.opened[k] = true
        funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, layer, i)
      end
    end
  end
end

local function quad(layer, i, spr, x, y, w, h, show, g)
  local M = VictoryRoadDeluxe.battle_bay_tournament_mode_selector
  local state = show and string.format("%s %.1f %.1f %.1f %.1f %.2f", tostring(spr), x, y, w, h, g) or "off"
  if same(layer, i, state) then
    return
  end
  if not show then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, i, false)
    return
  end
  if M.atlas == nil then
    M.atlas = VictoryRoadDeluxe.battle_bay_tournament_crc(M.ATLAS)
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, i, true)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, layer, w / M.Q, h / M.Q, 1, i)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, layer, M.atlas, spr, M.NODE_QUAD, 0, i)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, x, -y, 0, i)
  funcLuaMenuCommand(@crc:CMND_SET_PRIM_COLOR@, layer, i, M.MESH_QUAD, g, g, g)
end

-- One text (or key glyph) centred on (cx, y).
local function text(i, s, cx, y, scale, show, alpha)
  local M = VictoryRoadDeluxe.battle_bay_tournament_mode_selector
  if same(M.TXT, i, show and string.format("%s %.1f %.1f %.2f %.2f", s, cx, y, scale, alpha) or "off") then
    return
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, M.TXT, i, show)
  if not show then
    return
  end
  -- the change-page plate is right-anchored: its origin sits the tab bar caps' TEXT_CX (scaled) right of the centre
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, M.TXT, cx + VRFW.tab_bar_caps.TEXT_CX * scale, -y, 0, i)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, M.TXT, scale, scale, 1, i)
  funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, M.TXT, i, M.PRIO_TXT, true)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, M.TXT, M.BTN, "", i)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, M.TXT, M.TEXT, s, i)
  funcLuaMenuCommand(@crc:CMND_UPDATE_TEXT_PLATE@, M.TXT, i, M.TEXT)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, M.TXT, M.PLATE_BASE, false, i)
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_ALPHA@, M.TXT, i, M.TEXT, alpha)
end

-- Hides the row (after a custom pick: nothing is drawn there otherwise).
local function hide_row()
  local M = VictoryRoadDeluxe.battle_bay_tournament_mode_selector
  quad(M.BG, 0, M.SPR_BG, M.CX, M.Y, 10, M.BG_H, false, 1)
  for i = 0, #M.MODES do
    if i < #M.MODES then
      quad(M.PILL, i, M.SPR_OFF, 0, M.Y, M.PILL_W, M.PILL_H, false, 1)
    end
    text(i, "", 0, M.Y, M.TEXT_S, false, 1)
  end
end

-- A row layer set up by the engine
function VictoryRoadDeluxe.battle_bay_tournament_mode_setup(a1)
  local M = VictoryRoadDeluxe.battle_bay_tournament_mode_selector
  if M.N[a1] == nil then
    return false
  end
  for k in pairs(M.shown) do
    if k:sub(1, #tostring(a1) + 1) == tostring(a1) .. ":" then
      M.shown[k] = nil
    end
  end
  return true
end

-- During the custom team pick (VictoryRoadDeluxe.battle_bay_tournament_grid_pick) the selector area shows the pick count
VictoryRoadDeluxe.battle_bay_tournament_mode_selector.PICK = { COUNT_X = -60, KEY_X = 170, LABEL_X = 262 }
function VictoryRoadDeluxe.battle_bay_tournament_mode_pick_draw()
  local M, P, pk = VictoryRoadDeluxe.battle_bay_tournament_mode_selector, VictoryRoadDeluxe.battle_bay_tournament_mode_selector.PICK, VictoryRoadDeluxe.battle_bay_tournament_grid.pick
  open_all()
  quad(M.BG, 0, M.SPR_BG, M.CX, M.Y, 10, M.BG_H, false, 1)
  for i = 1, #M.MODES do
    quad(M.PILL, i - 1, M.SPR_OFF, 0, M.Y, M.PILL_W, M.PILL_H, false, 1)
  end
  local line = pk.asking and "pick_order_ask" or pk.notice
  -- The row's text is read and filled again only when the line or the counts change (until 2026-11-29 every frame of
  -- the pick read it: one to three text commands per frame).
  local key = line and ("line " .. line) or string.format("count %s %s", tostring(pk.n or 1), tostring(pk.max or 0))
  if M.pick_text == nil or M.pick_text.key ~= key then
    local t
    if line then
      t = VictoryRoadDeluxe.battle_bay_tournament_text(line)
    else
      t = VictoryRoadDeluxe.battle_bay_tournament_text("pick_count")
      t = VRFW.host.command(VRFW.commands.TEXT_FILL_VALUE, t, "VALUE", pk.n or 1, 0, 0, true) or t
      t = VRFW.host.command(VRFW.commands.TEXT_FILL_VALUE, t, "VALUE2", pk.max or 0, 0, 0, true) or t
    end
    M.pick_text = {key = t ~= "" and key or nil, text = t}   -- a text not answered yet is asked again next frame
  end
  if line then
    text(1, M.pick_text.text, M.CX, M.Y, M.TEXT_S, true, 1)
    for i = 0, #M.MODES do
      if i ~= 1 then
        text(i, "", 0, M.Y, M.TEXT_S, false, 1)
      end
    end
    return
  end
  text(1, M.pick_text.text, M.CX + P.COUNT_X, M.Y, M.TEXT_S, true, 1)
  text(0, "<CMD_VICTORYROADDELUXE_BATTLE_BAY_MODE_SWITCH>", M.CX + P.KEY_X, M.Y, M.KEY_S, true, 1)
  if M.labels.pick == nil or M.labels.pick == "" then
    M.labels.pick = VictoryRoadDeluxe.battle_bay_tournament_text("pick_accept")
  end
  text(2, M.labels.pick, M.CX + P.LABEL_X, M.Y, M.TEXT_S, true, 1)
  for i = 3, #M.MODES do
    text(i, "", 0, M.Y, M.TEXT_S, false, 1)
  end
end

function VictoryRoadDeluxe.battle_bay_tournament_mode_grid_step()
  if type(VictoryRoadDeluxe.battle_bay_tournament_grid) == "table" and VictoryRoadDeluxe.battle_bay_tournament_grid.pick then
    VictoryRoadDeluxe.battle_bay_tournament_mode_pick_draw()
    return
  end
  hide_row()
end

-- The Estadio BB header (victoryroaddeluxe_battle_bay_draft header.lua) stays retail while a run is active or ended.
if type(VictoryRoadDeluxe.battle_bay_header) == "table" then
  VictoryRoadDeluxe.battle_bay_header.held = function()
    local info = VictoryRoadDeluxe.battle_bay_tournament_last_info or {}
    return info.active == true or info.ended == true
  end
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_mode", "OnSetupLayer", { around = function(setup, a1, a2, ...)
    if VictoryRoadDeluxe.battle_bay_tournament_mode_setup(a1) then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2 or 0, false)
      return
    end
    return setup(a1, a2, ...)
  end })
  -- A retail function fired by the same press as the pick key is dropped while the pick row is shown.
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_mode", "OnFunction", { around = function(fn, a1, a2, ...)
    local M = VictoryRoadDeluxe.battle_bay_tournament_mode_selector
    local any = false
    for _, v in pairs(M.shown) do
      if v then
        any = true
        break
      end
    end
    if any and funcLuaCommand(@crc:CMND_CHECK_INPUT_CMD@, @crc:MENU_CTRL@, M.KEY) == true then
      VictoryRoadDeluxe.battle_bay_tournament_mode_log("retail function", tostring(a1), "left out: the press is the pick key")
      return 1
    end
    return fn(a1, a2, ...)
  end })
  -- frame-calls: draws through the same() cache and the pick text kept per line and counts, so idle frames write nothing here; the top menu steps are checked in their own files
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_mode", "Step", { around = function(step, ...)
    local r = table.pack(step(...))
    local ok, err
    if VictoryRoadDeluxe.battle_bay_tournament_grid ~= nil then
      ok, err = pcall(VictoryRoadDeluxe.battle_bay_tournament_mode_grid_step)
    elseif VictoryRoadDeluxe.battle_bay_tournament_state ~= nil and type(VictoryRoadDeluxe.battle_bay_tournament_mode_top_step) == "function" then
      ok, err = pcall(VictoryRoadDeluxe.battle_bay_tournament_mode_top_step)
    else
      ok = true
    end
    if not ok then
      VictoryRoadDeluxe.battle_bay_tournament_mode_log("error", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end })
end
