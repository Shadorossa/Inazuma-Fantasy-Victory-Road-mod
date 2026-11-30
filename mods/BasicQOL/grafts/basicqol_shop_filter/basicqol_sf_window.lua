-- refuses an accept that would leave none.
BasicQOL = BasicQOL or {}
BasicQOL.shop_filter = BasicQOL.shop_filter or {}
BasicQOL.shop_filter.FROM_SHOP = false
BasicQOL.shop_filter.SHOWN = -1
BasicQOL.shop_filter.REDRAW = {}

local FILTER_LIST = @crc:win07_01_item_filter_list@
-- unnamed menu command: redraw a list (list, keep focus)
local LIST_REDRAW = 4114514990
-- the menu parameter that names the menu which opened this window (the shop graft writes it)
local OPENER_PARAM = 2640949932
-- the window's two counter primitives: items shown and items in the tab
local SHOWN_COUNTER, TOTAL_COUNTER = 2872982514, 119370028
-- the window's OnFunction ids that change the filter rows (check a row, clear every row)
local ROW_TOGGLE, ROWS_CLEAR = 1319857620, 1708665184

function BasicQOL.shop_filter.redraw()
  funcLuaMenuCommand(LIST_REDRAW, FILTER_LIST, false)
  UpdateItemCount()
end

local function SetCounter(prim, value)
  local idx = funcLuaMenuCommand(@crc:CMND_SEARCH_PRIM_INDEX@, FILTER_LIST, 0, prim)
  funcLuaMenuCommand(VRFW.commands.PRIM_VALUE, FILTER_LIST, 0, idx, value)
end

local OWNER = "BasicQOL.shop_filter_window"

VRFW.host.wrap_once("OnInit", OWNER, function(prev, ...)
  BasicQOL.shop_filter.FROM_SHOP = false
  BasicQOL.shop_filter.SHOWN = -1
  if VRFW.param.has(OPENER_PARAM) and VRFW.param.get(OPENER_PARAM) == @crc:shop_menu@ then
    BasicQOL.shop_filter.FROM_SHOP = true
  end
  return prev(...)
end)

VRFW.host.wrap_once("UpdateItemCount", OWNER, function(prev, ...)
  if not BasicQOL.shop_filter.FROM_SHOP then
    return prev(...)
  end
  local params = GetFilterParamArray()
  if VRFW.item_filter_sections ~= nil then
    params = VRFW.item_filter_sections.saved(params)
  end
  local flat = CreateSendFilterParamArray(params)
  local shown, total = VRFW.host.command(@crc:CMND_BASICQOL_SHOP_FILTER_COUNT@, GetInventoryType(), table.unpack(flat))
  if type(shown) ~= "number" or type(total) ~= "number" then
    BasicQOL.shop_filter.SHOWN = -1
    return prev(...)
  end
  BasicQOL.shop_filter.SHOWN = shown
  SetCounter(SHOWN_COUNTER, shown)
  SetCounter(TOTAL_COUNTER, total)
end)

VRFW.host.wrap_once("OnAfterReceiveFilterParam", OWNER, function(prev, ...)
  local r = table.pack(prev(...))
  if BasicQOL.shop_filter.FROM_SHOP then
    BasicQOL.shop_filter.redraw()
    BasicQOL.shop_filter.REDRAW = {2, 6, 15}
  end
  return table.unpack(r, 1, r.n)
end)

-- item_filter_menu has no Step of its own
-- frame-calls: redraws only on the 2nd, 6th and 15th Step after a filter change (REDRAW set by
-- OnAfterReceiveFilterParam); idle Steps call nothing.
VRFW.host.wrap_once("Step", OWNER, function(prev, ...)
  local r = table.pack(prev(...))
  if #BasicQOL.shop_filter.REDRAW > 0 then
    for i = 1, #BasicQOL.shop_filter.REDRAW do
      BasicQOL.shop_filter.REDRAW[i] = BasicQOL.shop_filter.REDRAW[i] - 1
    end
    if BasicQOL.shop_filter.REDRAW[1] <= 0 then
      table.remove(BasicQOL.shop_filter.REDRAW, 1)
      BasicQOL.shop_filter.redraw()
    end
  end
  return table.unpack(r, 1, r.n)
end, {create = true})

VRFW.host.wrap_once("OnFunction", OWNER, function(prev, a1, a2, ...)
  if a1 == @crc:decide@ and BasicQOL.shop_filter.FROM_SHOP and BasicQOL.shop_filter.SHOWN == 0 then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
    return
  end
  local r = table.pack(prev(a1, a2, ...))
  if BasicQOL.shop_filter.FROM_SHOP and (a1 == ROW_TOGGLE or a1 == ROWS_CLEAR) then
    BasicQOL.shop_filter.REDRAW = {1}
  end
  return table.unpack(r, 1, r.n)
end)
