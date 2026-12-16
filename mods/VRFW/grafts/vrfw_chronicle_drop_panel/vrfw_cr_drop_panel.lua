-- VRFW
VRFW.chronicle_drops = VRFW.chronicle_drops or {}
do
  local D = VRFW.chronicle_drops
  D.LIST_OF = @crc:CMND_VRFW_DROP_LIST_OF@          -- (game, difficulty, start, count) -> total, item, percent, ...
  D.LAYER = @crc:vrfw_cr_drop_row@                  -- the rows (3 instances of win05_38_drop_rate_list_item)
  D.WIN = 1917737414 --[[vsroute01_10b_info_window]]
  D.REWARD = 2638378222 --[[quest01_08_reward_item]]
  D.PRESENT = 1919723323 --[[_pos_present01]]
  D.ROWS = 3
  D.SCALE = 0.45                                    -- 72 px rows -> 32
  D.X = 1452                                        -- the rows' left edge: right of the EXP plate
  D.TOP = 928                                       -- first row's top with the retail block (_pos_present01 y 490)
  D.PITCH = 34
  D.T30 = 2815298114                                -- #/menu/102_team/team00/team00_30/<LG>/team00_30.g4tx
  D.W38 = 2268931645                                -- #/menu/10_win/win05/win05_38/<LG>/win05_38.g4tx
  D.SKILL = @crc:CMND_GET_SOCCER_SKILL_INFO@                              -- (item, n): 7 element, 13 aura type, 17 chara, 19 partner card
  D.FACE = 346643487
  D.ALPHA = @crc:CMND_SET_LAYER_MODEL_ALPHA@                              -- (layer, instance, 1, alpha, mesh)
  D.ANALOG, D.CHECK, D.CTRL = @crc:CMND_GET_ANALOG_VALUE@, @crc:CMND_CHECK_INPUT_CMD@, @crc:MENU_CTRL@
  D.W_UP, D.W_DOWN = @crc:CMD_VRFW_WHEEL_UP@, @crc:CMD_VRFW_WHEEL_DOWN@
  D.BANDS = {
    [0] = {@crc:fs_base01@, @crc:fs_base02@, @crc:fs_base03@, @crc:fs_base04@, @crc:fs_base05@},
    [1] = {@crc:fsa_base01@, @crc:fsa_base02@, @crc:fsa_base03@, @crc:fsa_base04@, @crc:fsa_base05@},
    [2] = {@crc:mixi_base01@, @crc:mixi_base02@, @crc:mixi_base03@, @crc:mixi_base04@, @crc:mixi_base05@},
    [3] = {@crc:soul_base01@, @crc:soul_base02@, @crc:soul_base03@, @crc:soul_base04@, @crc:soul_base05@},
    [4] = {@crc:kizuna_base01@, @crc:kizuna_base02@, @crc:kizuna_base03@, @crc:kizuna_base04@, @crc:kizuna_base05@},
    [5] = {@crc:power_base01@, @crc:power_base02@, @crc:power_base03@, @crc:power_base04@, @crc:power_base05@},
    [6] = {@crc:mode_base01@, @crc:mode_base02@, @crc:mode_base03@, @crc:mode_base04@, @crc:mode_base05@}
  }
  D.N = {
    drop = 2873826273 --[[_pos_drop01]], chr = 2336812131 --[[_pos_chr01]], item = 3822464472 --[[_pos_item01]],
    part = 3165650336 --[[_pos_partition01]], boost = 4108315022 --[[_pos_boost01]], name = 1704438437 --[[_text_name01]],
    base = 4248781227 --[[_list_drop_base01]], plate = 837199438 --[[_item_base01]], dot = 45685608 --[[_num_universe_dot_dmy01]],
    icon = 303536660 --[[_icon_item_dmy01]], icon2 = 2334051246 --[[_icon_item_dmy02]],
    band = {@crc:_list_drop_chr_rarity01@, 8, 36, 516, 72},
    art = {@crc:_list_drop_chr_dmy01@, 10, 64, 128, 128},
    percent = {@crc:_pos_percent01@, 539, 0},
    pos_icon = {@crc:_pos_icon_item01@, 69, 0}
  }
  D.AURA = {band = {23, 35, 724, 69}, art = {629, 64, 128, 128}, percent = {469, 0}, icon = {57, 0}}
  D.ART_DELAY = 6                                   -- frames the portrait stays hidden after its texture is set
  D.game, D.diff, D.first, D.total, D.open = 0, 1, 0, 0, false
  D.art_t, D.art_of, D.stick_beat = {}, {}, nil

  local function pos(L, k, n, x, y)
    VRFW.host.menu_command(VRFW.commands.NODE_TRANSLATION, L, k, n[1], x or n[2], y or n[3], 0)
  end
  local function size(L, k, n, w, h)
    VRFW.host.menu_command(VRFW.commands.NODE_SIZE --[[node scale]], L, k, n[1], w or n[4], h or n[5])
  end

  local function pick_diff(game)
    local order = {}
    if VRFW.match_difficulty ~= nil then
      local okset, set = pcall(VRFW.match_difficulty.set, EVT_CHR_INFO_EVTYPE == 5 and "gate" or "route")
      if okset and type(set) == "table" then
        for d, on in pairs(set) do
          if on then
            order[#order + 1] = d
          end
        end
        table.sort(order)
      end
    end
    for _, d in ipairs({1, 2, 4}) do
      order[#order + 1] = d
    end
    for _, d in ipairs(order) do
      local total = VRFW.host.command(D.LIST_OF, game, d, 0, 0)
      if type(total) == "number" and total > 0 then
        return d, total
      end
    end
    return 0, 0
  end

  local function hide_rows()
    for k = 0, D.ROWS - 1 do
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, D.LAYER, k, false)
    end
  end

  local function place()
    local top = D.TOP
    local _, y = VRFW.host.menu_command(VRFW.commands.GET_NODE_TRANSLATION, D.WIN, 0, D.PRESENT)
    if type(y) == "number" then
      top = D.TOP - (y - 490)
    end
    for k = 0, D.ROWS - 1 do
      local cy = top + D.PITCH * k + 36 * D.SCALE
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, D.LAYER, D.X, -cy, 0, k)
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@ --[[layer scale]], D.LAYER, D.SCALE, D.SCALE, 1, k)
    end
  end

--@lib vrfw_block_helpers.lua#DropAuraArt

  local function draw_row(k, item, pct)
    local L, N, A = D.LAYER, D.N, D.AURA
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L, k, true)
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, L, N.drop, true, k)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.drop, true, k)
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, L, N.item, true, k)
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, L, N.part, false, k)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.part, false, k)
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, L, N.boost, false, k)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.boost, false, k)
    local name = VRFW.host.command(@crc:CMND_GET_ITEM_PARAM@, item, 0)
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, L, N.name, (type(name) == "string") and name or "", k)
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_VISIBLE@ --[[text visible]], L, N.name, true, k)
    VRFW.host.menu_command(125897167, L, k)
    VRFW.host.menu_command(VRFW.commands.SET_ITEM_ICON, L, k, N.icon, @crc:icon_item_dmy01@, item)
    VRFW.host.menu_command(VRFW.commands.SET_ITEM_ICON, L, k, N.icon2, @crc:icon_item_dmy02@, item)
    VRFW.host.menu_command(D.ALPHA, L, k, 1, 1, N.icon)
    VRFW.host.menu_command(D.ALPHA, L, k, 1, 1, N.icon2)
    -- the rate: one of the row's two number primitives
    local RATE, OTHER_RATE = 611782757, 3396956489
    local SET_PRIM_NUMBER = 36541260       -- (layer, instance, primitive index, value)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, L, k, RATE, true)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, L, k, OTHER_RATE, false)
    local prim = VRFW.host.menu_command(@crc:CMND_SEARCH_PRIM_INDEX@, L, k, RATE)
    if prim ~= nil then
      VRFW.host.menu_command(SET_PRIM_NUMBER, L, k, prim, pct)
    end
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.dot, false, k)
    local oka, kind = VRFW.host.command(D.SKILL, item, 13)
    if oka and type(kind) == "number" then
      local oke, elem = VRFW.host.command(D.SKILL, item, 7)
      if not oke or type(elem) ~= "number" or elem < 1 then elem = 1 elseif elem > 5 then elem = 5 end
      local bands = D.BANDS[kind] or D.BANDS[0]
      VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, L, N.chr, true, k)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.base, false, k)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.plate, false, k)
      VRFW.host.menu_command(VRFW.commands.SET_SPRITE, L, D.T30, bands[elem], @crc:list_drop_chr_rarity01@, 0, k)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.band[1], true, k)
      pos(L, k, N.band, A.band[1], A.band[2])
      size(L, k, N.band, A.band[3], A.band[4])
      pos(L, k, N.percent, A.percent[1], A.percent[2])
      pos(L, k, N.pos_icon, A.icon[1], A.icon[2])
      local chara = DropAuraChara(item)
      if chara ~= 0 and D.art_of[k] ~= chara then
        VRFW.host.menu_command(D.ALPHA, L, k, 1, 0, N.art[1])
        VRFW.host.menu_command(VRFW.commands.MODEL_SLOT_RESET, L, k, @crc:list_drop_chr_dmy01@)
        local okp, drawn = pcall(DropAuraPortrait, D, L, k, N.art[1], @crc:list_drop_chr_dmy01@, chara, kind)
        if okp and drawn == true then
          D.art_of[k], D.art_t[k] = chara, D.ART_DELAY
        else
          chara = 0
        end
      end
      if chara ~= 0 then
        VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.art[1], true, k)
        pos(L, k, N.art, A.art[1], A.art[2])
        size(L, k, N.art, A.art[3], A.art[4])
      else
        VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.art[1], false, k)
        D.art_of[k] = nil
      end
    else
      VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, L, N.chr, false, k)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.base, true, k)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.plate, true, k)
      VRFW.host.menu_command(VRFW.commands.SET_SPRITE, L, D.W38, @crc:item_base01@, @crc:item_base01@, 0, k)
      pos(L, k, N.band)
      size(L, k, N.band)
      pos(L, k, N.percent)
      pos(L, k, N.pos_icon)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, N.art[1], false, k)
      D.art_of[k] = nil
    end
  end

  function D.draw()
    if D.game == 0 or D.diff == 0 then
      hide_rows()
      return
    end
    local got = {VRFW.host.command(D.LIST_OF, D.game, D.diff, D.first, D.ROWS)}
    local total = type(got[1]) == "number" and got[1] or 0
    D.total = total
    for k = 0, D.ROWS - 1 do
      local item, pct = got[2 + k * 2], got[3 + k * 2]
      if type(item) == "number" and item ~= 0 then
        pcall(draw_row, k, item, type(pct) == "number" and pct or 0)
      else
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, D.LAYER, k, false)
      end
    end
  end

  function D.show(game)
    D.game = (type(game) == "number") and game or 0
    D.first = 0
    D.diff, D.total = pick_diff(D.game)
    if D.diff == 0 then
      hide_rows()
      return false
    end
    for k = 0, 3 do
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, D.REWARD, k, false)
    end
    place()
    D.draw()
    return true
  end

  function D.scroll(dir)
    local last = math.max(0, D.total - D.ROWS)
    local f = math.max(0, math.min(last, D.first + dir))
    if f ~= D.first then
      D.first = f
      D.draw()
    end
  end

  -- Every frame while the window is open.
  function D.step()
    if not D.open or D.game == 0 then
      return
    end
    for k = 0, D.ROWS - 1 do
      local t = D.art_t[k]
      if t ~= nil then
        if t <= 0 then
          VRFW.host.menu_command(D.ALPHA, D.LAYER, k, 1, 1, D.N.art[1])
          D.art_t[k] = nil
        else
          D.art_t[k] = t - 1
        end
      end
    end
    local function on(c)
      local r = VRFW.host.command(D.CHECK, D.CTRL, c)
      return r == true
    end
    if on(D.W_UP) then
      D.scroll(-1)
    elseif on(D.W_DOWN) then
      D.scroll(1)
    end
    local y = VRFW.host.command(D.ANALOG, 3)
    y = (type(y) == "number") and y or 0
    -- a tilted stick scrolls at once, then every 9 frames' time at 60 fps (VRFW.key_repeat: any frame rate)
    local dir = math.abs(y) > 0.5 and (y > 0 and -1 or 1) or nil
    if D.stick_beat == nil then
      local R = VRFW.key_repeat
      D.stick_beat = R.new(R.frames_ms(9), R.frames_ms(9))
    end
    if D.stick_beat:beat(dir, true) ~= nil then
      D.scroll(dir)
    end
  end
end

local vrfw_crd_setup = SetupInfoWindow
function SetupInfoWindow(a1, ...)
  local r = {vrfw_crd_setup(a1, ...)}
  pcall(VRFW.chronicle_drops.show, a1)
  return table.unpack(r)
end

local vrfw_crd_open = OpenCloseInfoWindow
function OpenCloseInfoWindow(a1, a2, ...)
  local r = {vrfw_crd_open(a1, a2, ...)}
  VRFW.chronicle_drops.open = a2 and true or false
  if not a2 then
    VRFW.chronicle_drops.art_of = {}
    for k = 0, VRFW.chronicle_drops.ROWS - 1 do
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, VRFW.chronicle_drops.LAYER, k, false)
    end
  end
  return table.unpack(r)
end

local vrfw_crd_step = Step
-- frame-calls: runs only while the drops window is open: reads the wheel keys and the stick (no engine input event yet) and fades a row's art in once
function Step(...)
  pcall(VRFW.chronicle_drops.step)
  if vrfw_crd_step ~= nil then
    return vrfw_crd_step(...)
  end
end
if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(Step, vrfw_crd_step) end
