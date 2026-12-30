-- vrfw: order = 800
-- Shop list refresh.

local band = bit32.band

local info, warn = VRFW.logger("shop_list")

-- shop list view fields (v7.3.1)
local DIRTY = 0x1B0          -- u8: rows changed, set by a tab change / list command
local LAST_COUNT = 0x140     -- u32: row count Update saw last
local COUNT = 0x1E0          -- u32: row count
local ROWS, ROW_STRIDE = 0x1E8, 0x18  -- row pointer of row index i: this + ROWS + i * ROW_STRIDE
local MAX_ROWS = 0x140

local rd = VRFW.memory.read

local view = 0               -- The list view the cache belongs to.
local shown = {}
local updating = false       -- inside the view's own Update
local content_changed = false -- that Update refreshes because its rows changed

local function row_of(this, index)
  local count = rd("u32", this + COUNT) or 0
  if index < 0 or index >= count or index >= MAX_ROWS then return 0 end
  return rd("ptr", this + ROWS + index * ROW_STRIDE) or 0
end

-- Runs every frame the list is open: three reads, no table.
local function update_pre(ev)
  local this = ev.args[1] or 0
  if this ~= view then
    view, shown = this, {}
  end
  updating = true
  content_changed = (rd("u8", this + DIRTY) or 0) ~= 0 or (rd("u32", this + LAST_COUNT) or 0) ~= (rd("u32", this + COUNT) or 0)
  if content_changed then shown = {} end
  return nil
end

local function update_post()
  updating = false
  return nil
end

local function update_item_pre(ev)
  local this, item, index, force = ev.args[1] or 0, ev.args[2] or 0, ev.args[3] or 0, ev.args[4] or 0
  -- not forced: the game refills only the newly focused row, with the row it already shows
  if band(force, 0xFF) == 0 or item == 0 or this ~= view then return nil end
  local row = row_of(this, index)
  local was = shown[item]
  if updating and not content_changed and row ~= 0 and was ~= nil and was.row == row and was.index == index then
    return { args = { [4] = 0 } }
  end
  shown[item] = row ~= 0 and { row = row, index = index } or nil
  return nil
end

local function start()
  local ok_u, r_u, e_u = pcall(VRFW.hook.apply, "ShopList.Update")
  local ok_i, r_i, e_i = pcall(VRFW.hook.apply, "ShopList.UpdateItem")
  if ok_u and r_u == true and ok_i and r_i == true then
    VRFW.on("hook:ShopList.Update", update_pre)
    VRFW.on("hook:ShopList.Update:post", update_post)
    VRFW.on("hook:ShopList.UpdateItem", update_item_pre)
    info("on: a forced refresh of the shop list refills only the row instances whose row changed")
  else
    warn(string.format("hooks not installed (update: %s, update item: %s): the shop list refreshes as the game does",
      tostring(ok_u and (r_u == true and "ok" or e_u) or r_u), tostring(ok_i and (r_i == true and "ok" or e_i) or r_i)))
  end
end

start()
