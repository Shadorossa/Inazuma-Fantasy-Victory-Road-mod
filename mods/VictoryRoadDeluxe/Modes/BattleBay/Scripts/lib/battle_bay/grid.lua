-- Victory Road Deluxe, Battle Bay part: the Estadio BB team grid, the enjoy-mode team table and the play data block, read
-- through the game profile names bound in Features\battle_bay_campaign.toml.
local Grid = {}

-- The grid layer (its child holds the cursor slot) and the Campaign's start button of the difficulty window.
Grid.GRID_LAYER = VRFW.crc32("vs01_43_enjoy_team_select_emblem_icon")
Grid.CAMPAIGN_START_BUTTON = VRFW.crc32("cmn03_05_cmn_button_b_graphic_text")
-- The slots of one grid page and the rivals of one Campaign.
Grid.SLOTS = 28
Grid.RIVALS = 7
-- The most rows the enjoy-mode team table is read for; a larger count is a misread.
local MOST_ENJOY_ROWS = 4096

local SLOT_SIZE = VRFW.game.field("GridSlot")
local ENJOY_ROW_SIZE = VRFW.game.field("EnjoyRow")
local SESSION_RIVALS = VRFW.game.field("Session.Rival1")
local RIVAL_SIZE = 4

-- The address of grid slot `index` (0-based) of `menu`; nil while the slots' offset is not known.
function Grid.slot_address(menu, index)
  local base = VRFW.game.field("GridMenu.Slots")
  if type(base) ~= "number" or base <= 0 then
    return nil
  end
  return menu + base + index * SLOT_SIZE
end

-- The view of grid slot `index` of `menu` (fields Team and Unlocked).
function Grid.slot(menu, index)
  local address = Grid.slot_address(menu, index)
  return address and VRFW.memory.struct("BattleBayGridSlot", address) or nil
end

-- The view of the grid menu (field Campaign: non-zero in the Campaign's variant of the grid).
function Grid.menu(menu)
  return VRFW.memory.struct("BattleBayGridMenu", menu)
end

-- Whether `menu` is the Campaign's variant of the grid.
function Grid.is_campaign(menu)
  local view = Grid.menu(menu)
  return view ~= nil and (view.Campaign or 0) ~= 0
end

-- The grid's Decide slot: the profile site the hook BattleBayDecide sits on (Code/battle_bay_campaign.toml).
local DECIDE_SLOT = "BattleBay.EnjoyMenuCtorVtable"
local POINTER_SIZE = 8

-- Decides `layer_pointer` / `slot` on `menu` as the game does, through the menu's own virtual Decide, so every script's
-- `hook:BattleBayDecide` handlers run (the native function behind the slot would skip them); true, or nil and why.
function Grid.decide(menu, layer_pointer, slot)
  local site = VRFW.game.entry(DECIDE_SLOT)
  local slot_address = type(site) == "table" and site.address or nil
  if type(slot_address) ~= "number" then
    return nil, "the Decide slot " .. DECIDE_SLOT .. " is not resolved"
  end
  local vtable = VRFW.memory.read("ptr", menu)
  local index = type(vtable) == "number" and (slot_address - vtable) / POINTER_SIZE or nil
  if index == nil or index < 0 or index ~= math.floor(index) then
    return nil, "the menu's vtable does not hold the Decide slot"
  end
  local ok, why = pcall(VRFW.call_vslot, menu, index, "ptr, u32, u64 -> u64", layer_pointer, slot, 0)
  if not ok then
    return nil, tostring(why)
  end
  return true
end

-- The game decides a tile of the free match grid itself and tells the menu's script nothing (EnjoySelectTeamMenu::Decide,
-- 0x1070830: only the Campaign's grid goes on to OnDecideFocus). Marked as the Campaign's for the one Decide that runs, the
-- grid asks the menu's script instead and decides nothing. -> what hand_back takes after that Decide; nil when not written.
function Grid.hand_to_menu(menu)
  local view = Grid.menu(menu)
  local was = view and view.Campaign
  if was == nil or not pcall(function() view.Campaign = 1 end) then
    return nil
  end
  return { menu = menu, was = was }
end

-- The grid of hand_to_menu is the free match's again; false when it could not be written.
function Grid.hand_back(held)
  return (pcall(function() Grid.menu(held.menu).Campaign = held.was end))
end

-- Decides tile `slot` of the free match grid `menu` with the game's own function; true, or nil and why.
function Grid.decide_tile(menu, slot)
  local layer = VRFW.memory.buffer("VictoryRoadDeluxe.battle_bay_decide_layer", 4)
  if not layer or not VRFW.memory.write("u32", layer, Grid.GRID_LAYER) then
    return nil, "the layer's buffer is not writable"
  end
  local ok, why = pcall(VRFW.call, "BattleBay.EnjoyMenuDecide", menu, layer, slot)
  if not ok then
    return nil, tostring(why)
  end
  return true
end

-- The layer hash a Decide was called with (its second argument points at it).
function Grid.decided_layer(layer_pointer)
  return VRFW.memory.read("u32", layer_pointer)
end

-- Every row of the enjoy-mode team table: { team, cond, address }; nil, why when it is not readable.
function Grid.enjoy_rows()
  local table_address = VRFW.game.global("battle_bay_enjoy_table")
  if not table_address then
    return nil, "enjoy table not readable"
  end
  local view = VRFW.memory.struct("BattleBayEnjoyTable", table_address)
  local rows, count = view and view.Rows, view and view.Count
  if not rows or not VRFW.memory.is_pointer(rows) then
    return nil, "enjoy rows not readable"
  end
  if not count or count < 1 or count > MOST_ENJOY_ROWS then
    return nil, "enjoy row count not readable"
  end
  local out = {}
  for index = 0, count - 1 do
    local address = rows + index * ENJOY_ROW_SIZE
    local row = VRFW.memory.struct("BattleBayEnjoyRow", address)
    local team, cond = row and row.Team, row and row.Cond
    if team == nil or cond == nil then
      return nil, "enjoy row " .. index .. " not readable"
    end
    out[#out + 1] = { team = team, cond = cond, address = address }
  end
  return out
end

-- The enjoy row of `team` (its address); nil when no row names it or the table is not readable.
function Grid.enjoy_row(team)
  local rows = Grid.enjoy_rows()
  for _, row in ipairs(rows or {}) do
    if row.team == team then
      return row.address
    end
  end
  return nil
end

-- Whether the unlock condition at `cond` holds; nil when the evaluator is off or failed.
function Grid.condition_holds(cond)
  if not VRFW.is_on("BattleBay.EvalCondition") then
    return nil
  end
  local ok, value = pcall(VRFW.call, "BattleBay.EvalCondition", cond)
  if not ok then
    return nil
  end
  if type(value) == "boolean" then
    return value
  end
  return type(value) == "number" and value % 256 ~= 0
end

-- The Battle Bay unlock rule of VRFW for `team` (VRFW.battle_bay.unlock_rule: below 0 = not under the rule, 0 = locked
-- until its condition holds); nil when the rule is unavailable.
function Grid.unlock_rule(team)
  local ok, rule = pcall(VRFW.battle_bay.unlock_rule, team)
  if ok and type(rule) == "number" then
    return rule
  end
  return nil
end

-- Whether `team` is under the Battle Bay unlock rule of VRFW (unlocked or locked by it); nil when the rule is unavailable.
function Grid.under_unlock_rule(team)
  local rule = Grid.unlock_rule(team)
  if rule == nil then
    return nil
  end
  return rule >= 0
end

-- The play data block holding the Campaign's session fields; nil when it is not readable.
function Grid.session()
  return VRFW.game.global("battle_bay_session")
end

-- The address of rival `index` (1-based) in the session block `session`.
function Grid.rival_address(session, index)
  return session + SESSION_RIVALS + RIVAL_SIZE * (index - 1)
end

return Grid
