-- the tournament panel.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_tournament.ARM = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_ARM@
VictoryRoadDeluxe.battle_bay_tournament.DISARM = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_DISARM@
VictoryRoadDeluxe.battle_bay_tournament.SYNC = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_SYNC@
VictoryRoadDeluxe.battle_bay_tournament.VIEW = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_VIEW@
VictoryRoadDeluxe.battle_bay_tournament.SIM = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_SIM@
VictoryRoadDeluxe.battle_bay_tournament.CLOSE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_CLOSE@
VictoryRoadDeluxe.battle_bay_tournament.STEP = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_STEP@
VictoryRoadDeluxe.battle_bay_tournament.PREPARE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_PREPARE@
VictoryRoadDeluxe.battle_bay_tournament.UNLOAD = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_UNLOAD@
-- The most Steps the top menu may take to settle before the grid opens over it.
VictoryRoadDeluxe.battle_bay_tournament.GRID_WAIT_STEPS = 180
-- Waits until the top menu stops opening or changing (VRFW.menu.wait_idle); false and the focus back when it does not settle.
function VictoryRoadDeluxe.battle_bay_tournament_top_menu_settled()
  local T = VictoryRoadDeluxe.battle_bay_tournament
  local host = VictoryRoadDeluxe.battle_bay_tournament_host
  local idle, source = VRFW.menu.wait_idle(host.menu, T.GRID_WAIT_STEPS)
  if idle then
    VictoryRoadDeluxe.battle_bay_tournament_log("grid: " .. tostring(host.name) .. " settled")
    return true
  end
  pcall(host.refocus)
  VictoryRoadDeluxe.battle_bay_tournament_log("grid: " .. tostring(host.name) .. " did not settle in " .. T.GRID_WAIT_STEPS ..
    " Steps (" .. tostring(source) .. "): the grid is not opened")
  return false
end

-- Opens the team grid as the Campaign variant.
function VictoryRoadDeluxe.battle_bay_tournament_open_grid_as_campaign()
  if not VictoryRoadDeluxe.battle_bay_tournament_top_menu_settled() then
    return false
  end
  local swapped = false
  -- the first offline grid open becomes the campaign variant; every other call passes through
  local function campaign_grid(cmd)
    return function(c, ...)
      local a1, a2 = ...
      if not swapped and c == @crc:CMND_OPEN_MENU_OBJECT@ and a1 == @crc:enjoy_team_select_menu@ and a2 == @crc:enjoy_team_select_menu_offline@ then
        swapped = true
        cmd(VRFW.commands.PARAM_DELETE, 357455239 --[[the offline grid parameter]])
        VictoryRoadDeluxe.battle_bay_tournament_log("grid: the campaign variant for the tournament")
        return VRFW.host.call_with_arg(cmd, 3, @crc:enjoy_team_select_menu_campaign@, c, ...)
      end
      return cmd(c, ...)
    end
  end
  local ok, err = pcall(VRFW.host.with_function, "funcLuaCommand", campaign_grid, WaitExecOtherMenu, @crc:enjoy_team_select_menu@,
    VictoryRoadDeluxe.battle_bay_tournament.LIST_MID)
  if not swapped then
    VictoryRoadDeluxe.battle_bay_tournament_log("grid: no swap (the 1P path did not open the grid variant)")
  end
  if not ok then
    error(err, 0)
  end
  VictoryRoadDeluxe.battle_bay_tournament_log("grid: the retail opener returned")
  return true
end
VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT = @crc:CMND_VRFW_RULE_ENGINE_SELECT@
VictoryRoadDeluxe.battle_bay_tournament.RULE_STATE = @crc:CMND_VRFW_RULE_ENGINE_STATE@
VictoryRoadDeluxe.battle_bay_tournament.ROW_CAMPAIGN = @crc:bb_stadium_campaign_top_menu@
VictoryRoadDeluxe.battle_bay_tournament.LIST_MID = @crc:mainmenu90_11_list_item_middle@
VictoryRoadDeluxe.battle_bay_tournament.LIST_SMALL = @crc:mainmenu90_12_list_item_small@
VictoryRoadDeluxe.battle_bay_tournament.TOP = @crc:bb_stadium_top_menu@
VictoryRoadDeluxe.battle_bay_tournament.ANCHOR = @crc:victoryroaddeluxe_battle_bay_tournament_anchor@
VictoryRoadDeluxe.battle_bay_tournament.FN_PREV = @crc:victoryroaddeluxe_battle_bay_tournament_prev@
VictoryRoadDeluxe.battle_bay_tournament.FN_NEXT = @crc:VictoryRoadDeluxe.battle_bay_tournament_next@
VictoryRoadDeluxe.battle_bay_tournament.FN_WATCH = @crc:victoryroaddeluxe_battle_bay_tournament_watch@
-- Overlay layers (content\menus\bb_tournament.toml).
VictoryRoadDeluxe.battle_bay_tournament.L = {
  bg = @crc:vroad04_01_p1_bg@,
  stadium = @crc:vroad01_00_background@,   -- the opaque stadium background behind the band
  line = @crc:victoryroaddeluxe_battle_bay_tournament_line@,    -- connector pieces (a tinted white quad)
  row_l = @crc:victoryroaddeluxe_battle_bay_tournament_row_l@,  -- a team plate, crest left of the name (left side; results; champion)
  row_r = @crc:victoryroaddeluxe_battle_bay_tournament_row_r@,  -- the mirrored plate (right side)
  txt = @crc:victoryroaddeluxe_battle_bay_tournament_txt@,      -- free texts: match scores, group titles, results values
  icon = @crc:victoryroaddeluxe_battle_bay_tournament_icon@,    -- the champion's crown
}
VictoryRoadDeluxe.battle_bay_tournament.L.box = @crc:victoryroaddeluxe_battle_bay_tournament_box@   -- a score box at a plate's inner end
-- Instances per layer (the menu file's counts).
VictoryRoadDeluxe.battle_bay_tournament.N = { line = 330, row_l = 33, row_r = 32, txt = 4, icon = 1, box = 36 }
VictoryRoadDeluxe.battle_bay_tournament.PRIO = { line = 549, box = 552 }
-- A pool a host menu lacks (N[k] = 0) drawn on another pool at PRIO[k], e.g.
VictoryRoadDeluxe.battle_bay_tournament.SHARE = {}
VictoryRoadDeluxe.battle_bay_tournament.ROW_CHAMP = 32                 -- row_l instance of the champion's plate
VictoryRoadDeluxe.battle_bay_tournament.ART = VRFW.crc32("#/menu/220_img/victoryroaddeluxe_battle_bay_bracket/victoryroaddeluxe_battle_bay_bracket.g4tx")               -- the mod's drawings
-- Score digits atlas (a g4tx holds at most 255 sprites)
VictoryRoadDeluxe.battle_bay_tournament.ART_NUM = VRFW.crc32("#/menu/220_img/vrfw_bracket_num/vrfw_bracket_num.g4tx")
VictoryRoadDeluxe.battle_bay_tournament.SPR_CROWN = @crc:victoryroaddeluxe_battle_bay_bracket_crown@
-- Team strips in the order of config.toml [bracket_strips] names (a plate's .strip = 1-based index), drawn
VictoryRoadDeluxe.battle_bay_tournament.SPR_STRIP = {
  @crc:victoryroaddeluxe_battle_bay_bracket_strip_red@, @crc:victoryroaddeluxe_battle_bay_bracket_strip_orange@, @crc:victoryroaddeluxe_battle_bay_bracket_strip_yellow@, @crc:victoryroaddeluxe_battle_bay_bracket_strip_green@,
  @crc:victoryroaddeluxe_battle_bay_bracket_strip_cyan@, @crc:victoryroaddeluxe_battle_bay_bracket_strip_blue@, @crc:victoryroaddeluxe_battle_bay_bracket_strip_purple@, @crc:victoryroaddeluxe_battle_bay_bracket_strip_pink@,
  @crc:victoryroaddeluxe_battle_bay_bracket_strip_black@, @crc:victoryroaddeluxe_battle_bay_bracket_strip_silver@,
}
VictoryRoadDeluxe.battle_bay_tournament.PLATE_SPRITE = @crc:list_base_xs01_off@
VictoryRoadDeluxe.battle_bay_tournament.PLATE_ATLAS = VRFW.crc32("#/menu/102_team/team06/team06_02/team06_02.g4tx")
VictoryRoadDeluxe.battle_bay_tournament.WHITE = { 1, 1, 1 }
VictoryRoadDeluxe.battle_bay_tournament.NODE_QUAD = @crc:icon_new01@
-- Score digit sizes.
VictoryRoadDeluxe.battle_bay_tournament.NUM = { W = 22, H = 29, GAP = 32, PAIR_H = 90, HEIGHT = 0.55, H_MIN = 13, H_MAX = 26, SPACE = 4, ADV = 0.78,
  PEN_S = 0.75, FINAL_S = 1.3, BOX_FILL = 0.72, PRIO = 548 }
-- Plate looks.
VictoryRoadDeluxe.battle_bay_tournament.PLATE = { off = @crc:_list_base_xs01_off@, on = @crc:_list_base_xs01_on@, ok = @crc:_list_base_xs01_ok@,
  ol = @crc:_list_base_xs01_ol@ }
VictoryRoadDeluxe.battle_bay_tournament.MESH_EMBLEM = @crc:_icon_emblem_dmy01@
VictoryRoadDeluxe.battle_bay_tournament.TXT_ON = @crc:_text_list01_on@     -- white (on the blue / cyan plates)
VictoryRoadDeluxe.battle_bay_tournament.TXT_OFF = @crc:_text_list01_off@   -- blue (on the light plate)
VictoryRoadDeluxe.battle_bay_tournament.STYLE_TXT = @crc:fs_28_w_cc_2d2_001@             -- fs_28_w_cc_2d2_001: centred white, outlined (scores, titles)
VictoryRoadDeluxe.battle_bay_tournament.C = {
  VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@, SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, SPRITE = VRFW.commands.SET_SPRITE, PRIM_COLOR = @crc:CMND_SET_PRIM_COLOR@,
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@, TEXT_STYLE = VRFW.commands.TEXT_STYLE,
}
-- Geometry in screen px (y down), shared with research/mods/VictoryRoadDeluxe/_tools/bbd_bracket_art.py.
VictoryRoadDeluxe.battle_bay_tournament.G = {
  W = 1920, TOP = 136, BOTTOM = 1004, CX = 960, PLATE_W = 520, PLATE_H = 72, SCALE_MAX = 1.0, Q = 36,
  CROWN_W = 72, CROWN_H = 54, DIM = 0.5,
  -- Background panel stretched over BG_TOP ..
  BG_Y = 178, BG_H = 724, BG_TOP = 100, BG_BOTTOM = 1036,
  -- Draw priorities (higher draws in front)
  PRIO_BACK = 546,
}
-- Top menu layers hidden under the overlay.
VictoryRoadDeluxe.battle_bay_tournament.TOP_LAYERS = {
  @crc:mainmenu90_35_cross_play_guide@,
  @crc:mainmenu90_06_content_guide_line03@, @crc:mainmenu90_25_list_item_locator@,
  @crc:mainmenu90_11_list_item_middle@, @crc:mainmenu90_12_list_item_small@,
  @crc:mainmenu90_24_tutorial_button@, @crc:mainmenu90_24_02_play_guide_button@,
  @crc:vs01_21_room_setting_button@, @crc:vs11_01_next_stage_guide@,
}
-- Screen the tournament runs on.
VictoryRoadDeluxe.battle_bay_tournament_host = {
  name = "bb_stadium_top_menu", menu = @crc:bb_stadium_top_menu@, hide = {}, close = VictoryRoadDeluxe.battle_bay_tournament.TOP_LAYERS,
  lists = { @crc:mainmenu90_11_list_item_middle@, @crc:mainmenu90_12_list_item_small@ },
  step = "victoryroaddeluxe_battle_bay_tournament",
  -- Page title in the menu header (Battle Bay header type 30).
  title = function(t)
    pcall(SwapSoccerTopCommonHeaderByHeaderType, 30, t)
  end,
  header = function()
    pcall(SwapSoccerTopCommonHeaderByHeaderType, 30, VRFW.host.text(3066112094))
  end,
  refocus = function()
    VictoryRoadDeluxe.battle_bay_tournament_focus_campaign_row()
  end,
  ready = function()
    return funcLuaMenuCommand(@crc:CMND_IS_CTRL_FOCUS_ACTIVE@, VictoryRoadDeluxe.battle_bay_tournament.LIST_MID) == true
  end,
  open_grid = function()
    return VictoryRoadDeluxe.battle_bay_tournament_open_grid_as_campaign()
  end,
  -- While the overlay is up the footer shows the retail Accept prompt, and «Watch a match» where its key works
  guide = function(open)
    local GUIDE = @crc:mainmenu01_06_base_button_guide@
    if open then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, GUIDE, 0, true)
      local prompts = { {text = VRFW.menu_keys.TEXT_ACCEPT --[[Accept]], icon = VRFW.menu_keys.GLYPH_ENTER --[[<CMD_ENTER>]], command = @crc:CMD_ENTER@} }
      if VictoryRoadDeluxe.battle_bay_tournament_can_watch() then
        prompts[#prompts + 1] = VictoryRoadDeluxe.battle_bay_tournament_watch_prompt()
      end
      VRFW.footer_prompts.set(VictoryRoadDeluxe.battle_bay_tournament_host.name, VictoryRoadDeluxe.battle_bay_tournament_host.menu, prompts,
        {guide = GUIDE, declared = false})
    elseif type(UpdateButtonGuide) == "function" then
      UpdateButtonGuide(true)
    end
  end,
  before_match = function() end,
}

-- Opens / closes every instance of the layers (soccer_top_menu has no SwitchLayerOpenOrClose of its own).
function VictoryRoadDeluxe.battle_bay_tournament_switch_layers(t, open)
  for _, l in ipairs(t or {}) do
    local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, l) or 0
    for i = 0, n - 1 do
      if open then
        funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, l, i)
      else
        funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, l, i)
      end
    end
  end
end

function VictoryRoadDeluxe.battle_bay_tournament_show_layers(t, on)
  for _, l in ipairs(t or {}) do
    local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, l) or 0
    for i = 0, n - 1 do
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, l, i, on)
    end
  end
end

VictoryRoadDeluxe.battle_bay_tournament_state = { open = false, view = nil, page = -1, want = false, frames = 0, co = nil, busy = false, step = false,
  sync = false, sync_frames = 0, emb = {}, used = {}, taken = {}, entry = false }


function VictoryRoadDeluxe.battle_bay_tournament_sync()
  local st = { VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.RULE_STATE) }
  local args = {}
  for i = 1, 8 do
    args[#args + 1] = st[i]
  end
  local r = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.SYNC, table.unpack(args, 1, 8))
  if type(r) ~= "table" then
    return false
  end
  VictoryRoadDeluxe.battle_bay_tournament_log("sync", r.event, r.show)
  if r.show then
    VictoryRoadDeluxe.battle_bay_tournament_state.want = true
    VictoryRoadDeluxe.battle_bay_tournament_state.want_page = r.page
    VictoryRoadDeluxe.battle_bay_tournament_state.frames = 0
  end
  -- An armed tournament that never started (grid left without a start) is disarmed here.
  local info = VictoryRoadDeluxe.battle_bay_tournament_info()
  if info.armed then
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.DISARM)
    VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT, "")
  end
  return true
end
