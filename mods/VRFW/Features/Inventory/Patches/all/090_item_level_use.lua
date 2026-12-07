-- Advanced:
-- lua_patch.scope: lazy
-- VRFW › level-use items (VRFW.Item.LevelUse), menu side: the item use menu asks how many units in the amount window
-- and gives the levels through the retail EXP grant (docs/framework/item-level-use.md). No engine call at load time.
if VRFW.item_level_use == nil then
  local K = VRFW.commands
  local Crc = VRFW.crc32
  local OWNER = "VRFW.item_level_use"
  local ITEM_MENU = "item_use_menu"
  local AMOUNT_WINDOW = "num_shop_window"
  local DONE = "VRFW_ItemLevelUseDone"            -- the global the amount window calls with the chosen count (-1 = back)
  local RESULT_TEXT = "vrfw_item_level_use_result" -- «Lv. {1} → Lv. {2}»
  local PARAMS = {                                -- the amount window's parameters, written by the item use menu's VM
    from = "VRFW.item_level_use.from",
    per_unit = "VRFW.item_level_use.per_unit",
    cap = "VRFW.item_level_use.cap",
  }
  local STATUS_LEVEL, STATUS_EXP, STATUS_LEVEL_CAP = 0, 5, 29  -- CHARA_STATUS fields
  local WINDOW_ORDER, WINDOW_BUTTON_ORDER = 1000, 1001         -- above the menu's level-up popup (555)
  local NAME_OF = {                                             -- retail names, hashed at their first use (NAMES)
    list = "item02_04_chara_list_locator",
    have = "num_have01",
    level_up = "soccer22_06_level_up",
    gauge = "item02_05_attach_gauge",
    gauge_effect = "item02_03_p1_gauge_effect",
    up = "up",
    effect = "effect",
    open = "Open",
    decide_sound = "sy0000",
    quantity = "_text_qty01",
    window_button = "cmn03_10_sub_window_button",
    item_menu = ITEM_MENU,
    num_window = AMOUNT_WINDOW,
    result_text = RESULT_TEXT,
  }
  local NAMES = setmetatable({}, { __index = function(names, key)   -- key -> crc32 of NAME_OF[key], cached
    local name = NAME_OF[key]
    if name == nil then return nil end
    local id = Crc(name)
    rawset(names, key, id)
    return id
  end })

  local M = { levels = 0 }   -- levels one unit of the open item use menu's item gives (0 = a retail item)
  --- Advanced: Level-use items in the item use menu and its amount window.
  VRFW.item_level_use = M

  local log = nil
  local function warn(text)
    log = log or VRFW.logger.new("VRFW item_level_use")
    log(text)
  end

  local function status(chara, field)
    return tonumber((VRFW.host.command(K.CHARA_STATUS, chara, field))) or 0
  end

  local function level_exp(chara, level)
    return tonumber((VRFW.host.menu_command(K.LEVEL_EXP, chara, level))) or 0
  end

  -- the item use menu's retail locals, or nil (no host on this build, or no debug library)
  local function item_menu_locals()
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[ITEM_MENU] or nil
    local L = host ~= nil and host.L or nil
    if L == nil or type(L.n5) ~= "number" or type(L.n8) ~= "number" then
      return nil
    end
    return L
  end

  -- the level `units` units of `per_unit` levels take `chara` to, stopped at his cap
  local function target_level(chara, per_unit, units)
    return math.min(status(chara, STATUS_LEVEL) + units * per_unit, status(chara, STATUS_LEVEL_CAP))
  end

  -- the EXP from the player's current EXP to the start of `target`
  local function exp_to(chara, target)
    local exp = -status(chara, STATUS_EXP)
    for level = status(chara, STATUS_LEVEL), target - 1 do
      exp = exp + level_exp(chara, level)
    end
    return exp
  end

  --- Advanced: VRFW.item_level_use.level(chara) -> the player's level and his level cap.
  function M.level(chara)
    return status(chara, STATUS_LEVEL), status(chara, STATUS_LEVEL_CAP)
  end

  --- Advanced: VRFW.item_level_use.units_to_cap(chara, per_unit) -> the units of `per_unit` levels the player needs to reach his cap (the last one may pass it).
  function M.units_to_cap(chara, per_unit)
    local level, cap = M.level(chara)
    if per_unit <= 0 or level >= cap then
      return 0
    end
    return math.ceil((cap - level) / per_unit)
  end

  --- Advanced: VRFW.item_level_use.give(chara, per_unit, units): gives the player the levels of `units` units through the retail EXP grant (he lands at the start of the level reached, stopped at his cap); the caller takes the units from the bag. Call only from OnInit, Step or another callback.
  function M.give(chara, per_unit, units)
    VRFW.host.command(K.CHARA_ADD_EXP, chara, exp_to(chara, target_level(chara, per_unit, units)))
  end

  local function window_params_set(from, cap)
    local values = { from = from, per_unit = M.levels, cap = cap }
    for name, key in pairs(PARAMS) do
      VRFW.param.clear(key)
      VRFW.param.set(key, values[name])
    end
  end

  local function window_params_clear()
    for _, key in pairs(PARAMS) do
      VRFW.param.clear(key)
    end
  end

  -- CalcNextLevelAndNextExp(chara): the gauge preview of one unit
  local function preview_one_unit(chara)
    local target = target_level(chara, M.levels, 1)
    if target >= status(chara, STATUS_LEVEL_CAP) then
      return target, 0
    end
    return target, level_exp(chara, target)
  end

  -- OnDecideFocus on a player: the amount window, at most the units the player needs to reach his cap
  local function open_amount_window(L)
    local chara = L.n5
    local level, cap = M.level(chara)
    local most = math.min(L.n8, M.units_to_cap(chara, M.levels))
    window_params_set(level, cap)
    MENU_DEF.OpenNumWindow(DONE, "", 1, most, NAMES.result_text, 1, NAMES.num_window)
    VRFW.host.command(K.NUM_WINDOW_ITEM, L.l2, 0, L.n8, false)
  end

  -- the chosen units given: the bag loses them when the menu closes (the retail count of used units), the level-up shows
  local function use_units(L, count)
    VRFW.host.command(K.SND_PLAY_SE, NAMES.decide_sound)
    CloseLevelupPopup()
    L.n9 = L.n9 + count
    L.n8 = L.n8 - count
    SetupNumPrimitive(NAMES.list, 0, NAMES.have, L.n8)
    local chara, row = L.n5, L.n
    waitFalse(function()
      return VRFW.host.menu_command(K.IS_OPEN_LAYER, NAMES.level_up, row)
    end)
    L.n11 = row
    VRFW.host.menu_command(K.OPEN_LAYER, NAMES.level_up, row)
    VRFW.host.menu_command(K.PLAY_ANIME_TYPE, NAMES.gauge, row, NAMES.up, 0, NAMES.effect)
    VRFW.host.menu_command(K.PLAY_ANIME_TYPE, NAMES.gauge_effect, row, NAMES.open, 0)
    M.give(chara, M.levels, count)
    UpdateCharaPersonalPlate(L.n4)
    UpdateListItemGauge(NAMES.gauge, row, chara, true, CheckIsEnableUseItem())
    UpdateParentMenuHeaderTeamDock()
  end

  -- the amount window's answer
  _ENV[DONE] = function(count)
    VRFW.host.command(K.CLOSE_MENU_OBJECT, NAMES.num_window)
    window_params_clear()
    local L = item_menu_locals()
    if count == -1 or L == nil then
      if L == nil then warn("the item use menu's locals are gone: the units were not used") end
      VRFW.host.menu_command(K.MENU_INPUT, NAMES.item_menu, true)
      SetListItemCollisionEnable(true)
      return
    end
    use_units(L, count)
  end

  --- Advanced: Hooks the item use menu: a level-use item asks for an amount and gives levels; any other item runs retail.
  function M.attach_item_menu()
    VRFW.host.on(ITEM_MENU, "OnInit", { id = OWNER, phase = "after", fn = function()
      local L = item_menu_locals()
      local item = L ~= nil and L.l2 or nil
      M.levels = item ~= nil and tonumber((VRFW.host.command(K.VRFW_ITEM_LEVEL_USE, item))) or 0
    end })
    VRFW.host.on(ITEM_MENU, "CalcNextLevelAndNextExp", { id = OWNER, fn = function(nxt, chara, ...)
      if M.levels <= 0 then return nxt(chara, ...) end
      return preview_one_unit(chara)
    end })
    VRFW.host.on(ITEM_MENU, "OnDecideFocus", { id = OWNER, fn = function(nxt, layer, ...)
      local L = M.levels > 0 and layer == NAMES.list and item_menu_locals() or nil
      if L == nil or L.n8 <= 0 then return nxt(layer, ...) end
      open_amount_window(L)
    end })
  end

  -- the amount window of a level-use item: { from, per_unit, cap }, or nil for any other amount window
  local function window_of_params()
    local values = {}
    for name, key in pairs(PARAMS) do
      values[name] = tonumber(VRFW.param.get(key))
      if values[name] == nil then return nil end
    end
    return values
  end

  -- «Lv. A → Lv. B» for the count the window shows
  local function show_result_level(window)
    local target = math.min(window.from + GetSelectNum() * window.per_unit, window.cap)
    local text = VRFW.host.command(K.TEXT_GET, NAMES.result_text)
    if type(text) ~= "string" then return end
    text = VRFW.text_fold.fill_template(text, string.format("%d", window.from), string.format("%d", target))
    VRFW.host.menu_command(K.SET_MENU_TEXT_STRING, GetWindowLayerName(), NAMES.quantity, text, 0)
  end

  --- Advanced: Hooks the amount window: while it is about a level-use item it shows the level the count reaches.
  function M.attach_amount_window()
    local window = nil
    VRFW.host.wrap("OpenWindow", function(retail)
      return function(...)
        window = window_of_params()
        return retail(...)
      end
    end, { id = OWNER, stem = AMOUNT_WINDOW })
    VRFW.host.wrap("OnOpenLayer", function(retail)
      return function(layer, index, ...)
        local r = table.pack(retail(layer, index, ...))
        if window ~= nil then
          if layer == GetWindowLayerName() and index == 0 then
            VRFW.host.menu_command(K.LAYER_ORDER, layer, index, WINDOW_ORDER)
            show_result_level(window)
          elseif layer == NAMES.window_button then
            VRFW.host.menu_command(K.LAYER_ORDER, layer, index, WINDOW_BUTTON_ORDER)
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end, { id = OWNER, stem = AMOUNT_WINDOW })
    VRFW.host.wrap("OnFunction", function(retail)
      return function(...)
        local r = table.pack(retail(...))
        if window ~= nil then show_result_level(window) end
        return table.unpack(r, 1, r.n)
      end
    end, { id = OWNER, stem = AMOUNT_WINDOW })
  end
end
