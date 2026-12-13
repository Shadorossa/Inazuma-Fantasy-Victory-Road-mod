-- vrfw: order = 280
-- VRFW's scripts of Modes FreeMatch: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- The free-match list tools, script side (docs/framework/free-match-tabs.md §15): the rows the menu asks to hide are
-- taken out of the list the game has just built, through the list builder's hook (ContactHub.ListBuild, after).
-- The menu (soccer_vs_cpu_list_menu/130_free_match_list_tools.lua) decides which games of a tab are hidden (saga
-- filter, remaining rivals) and sends them with CMND_VRFW_FM_LIST_HIDE; nothing is hidden until it does.
-- Every build of a tab the menu sent is also counted (the rows the game built, the rows left listed), so the help line
-- counts the rows the player can see and not the tab's declared entries (CMND_VRFW_FM_LIST_COUNTS).

--- Internal: Namespace: the free-match list tools of the scripts (the handler of CMND_VRFW_FM_LIST_HIDE).
VRFW.free_match_list_tools = VRFW.free_match_list_tools or {}

local info, warn = VRFW.logger("free_match_list_tools")
local rd = VRFW.memory.read
local u32 = VRFW.ids.unsigned

local HOOK = "ContactHub.ListBuild"
-- the list aggregate: row count, the retail row pointer array; the raised array sits past the retail object
-- (crates/vrfw/base/src/signatures/opponent_list.rs: object 0x1620, aggregate at 0x1E0); entries are 12 bytes
local AGG = { COUNT = 0x08, PTRS = 0x10, RAISED_PTRS = 0x1620 - 0x1E0, ENTRY = 12, MAX = 32767, TAB = 4 }
local MAX_LOGS = 20

local HIDDEN = {}     -- tab index -> { [game] = true } (an empty set: the tab is counted, nothing hidden)
local COUNTS = {}     -- tab index -> { built = rows the game built, listed = rows left after the hidden ones }
local applied, tried, logs = false, false, 0

-- Diagnostics of the list's scroll bar (with a mod's ten-row list the bar is not drawn, cause not proved yet). nie.exe:
-- the list sync (0x546F20) copies the list's view rows, lines and item count into its scroll bar object, whose update
-- (0x56ADA0) shows the line and knob while view x lines / items < 1 (or full draw is set) on the layout joints it looked up
-- once (0x56AC50). Offsets of CMenuListView (list) and of its scroll bar object (bar).
local SCROLL = {
  AGG_IN_LIST = 0x1E0,                                     -- the aggregate the builder gets (opponent_list.rs AGG_OFF)
  LIST = { BAR = 0x90, VIEW = 0xC4, LINES = 0xD4, TOP = 0x140, FULL_DRAW = 0x1B8, ITEMS = 0x1E8 },
  BAR = { LINES = 0x74, VIEW = 0x78, ITEMS = 0x80, POSE_JOINT = 0xC4, KNOB_JOINT = 0xC8, LINE_JOINT = 0xCC,
          FULL_DRAW = 0xD1, RATIO = 0xD4 },
  MAX_LOGS = 12,
  -- the menu that owns the list object: the object dies with it
  MENU = VRFW.crc32("soccer_vs_cpu_list_menu"),
}
local built_list = nil   -- the list object of the last build the hook saw since its menu last opened
local scroll_last, scroll_logs = nil, 0

local function note(text)
  if logs < MAX_LOGS then
    logs = logs + 1
    info(text)
  end
end

local function ensure_hook()
  if applied or tried then return applied end
  tried = true
  local ok, done, e = pcall(VRFW.hook.apply, HOOK)
  applied = ok and done == true
  if not applied then warn("hook " .. HOOK .. " not installed (" .. tostring(ok and e or done) .. "): every row stays listed") end
  return applied
end

--- CMND_VRFW_FM_LIST_HIDE(tab, reset, game…): with reset = 1 the hidden games of tab index `tab` are cleared first; then
--- every game given is hidden from that tab's next build. The tab's builds are counted from then on. Answers true when
--- the list hook is live.
function VRFW.free_match_list_tools.hide(tab, reset, ...)
  tab = math.floor(tonumber(tab) or -1)
  if tab < 0 then return false end
  if tonumber(reset) == 1 or HIDDEN[tab] == nil then HIDDEN[tab] = {} end
  local set = HIDDEN[tab]
  for k = 1, select("#", ...) do
    local g = tonumber((select(k, ...)))
    if g ~= nil and g ~= 0 then set[u32(g)] = true end
  end
  return ensure_hook()
end

--- CMND_VRFW_FM_LIST_COUNTS(tab) -> listed, built: the rows of tab index `tab`'s last build left in the list and the rows
--- the game built; nothing when no build of that tab was counted (the hook is not live, or the menu never sent the tab).
function VRFW.free_match_list_tools.counts(tab)
  local c = COUNTS[math.floor(tonumber(tab) or -1)]
  if c == nil then return end
  return c.listed, c.built
end

--- CMND_VRFW_FM_LIST_SCROLL(meshes): diagnostics. Applies the list hook (so the next build names the list object), then
--- logs, only when it changed and at most SCROLL.MAX_LOGS times, the list's view rows / lines / items / full draw and
--- its scroll bar object's copy of them, the ratio, the joints it found and `meshes` (the menu's line / knob visibility).
--- Answers true when a list object is known.
function VRFW.free_match_list_tools.scroll(meshes)
  ensure_hook()
  local list = built_list
  if list == nil or not VRFW.memory.is_pointer(list) then return false end
  local L, B = SCROLL.LIST, SCROLL.BAR
  local bar = rd("ptr", list + L.BAR)
  local text = string.format("list view %s lines %s items %s top %s full %s | bar %s",
    tostring(rd("i32", list + L.VIEW)), tostring(rd("i32", list + L.LINES)), tostring(rd("u32", list + L.ITEMS)),
    tostring(rd("i32", list + L.TOP)), tostring(rd("u8", list + L.FULL_DRAW)),
    (type(bar) == "number" and bar ~= 0) and "set" or "none")
  if type(bar) == "number" and VRFW.memory.is_pointer(bar) then
    text = text .. string.format(" view %s lines %s items %s ratio %s full %s joints pose %s knob %s line %s",
      tostring(rd("i32", bar + B.VIEW)), tostring(rd("i32", bar + B.LINES)), tostring(rd("f32", bar + B.ITEMS)),
      tostring(rd("f32", bar + B.RATIO)), tostring(rd("u8", bar + B.FULL_DRAW)), tostring(rd("i32", bar + B.POSE_JOINT)),
      tostring(rd("i32", bar + B.KNOB_JOINT)), tostring(rd("i32", bar + B.LINE_JOINT)))
  end
  text = text .. " | meshes line/knob " .. tostring(meshes)
  if text ~= scroll_last and scroll_logs < SCROLL.MAX_LOGS then
    scroll_last, scroll_logs = text, scroll_logs + 1
    info("scroll bar: " .. text)
  end
  return true
end

-- The list object is freed with its menu, and not every teardown goes through Menu.Close: a save carried back after a
-- match (2026-12-04) dropped the list without a close, and the next screen's OnInit probe read the freed object
-- (garbage counts, then "failed read ... a bad pointer" on its scroll bar). Every opening of the menu goes through
-- Menu.Open, so the list object of an earlier opening is forgotten there: only a build of the open screen is read.
VRFW.on("menu:open", function(ev)
  if type(ev) == "table" and type(ev.args) == "table" then
    local ok, hash = pcall(rd, "u32", ev.args[2])   -- Menu.Open(controller, hash_ptr, param)
    if ok and hash == SCROLL.MENU then
      built_list = nil
    end
  end
  return nil
end)

-- the row pointer array of a built list: the retail one, else the raised one (opponent_rows)
local function pointer_array(agg, entries, n)
  for _, off in ipairs({ AGG.PTRS, AGG.RAISED_PTRS }) do
    local first = rd("ptr", agg + off)
    if type(first) == "number" and first >= entries and first < entries + n * AGG.ENTRY then return agg + off end
  end
  return nil
end

VRFW.on("hook:" .. HOOK .. ":post", function(ev)
  local agg, entries = tonumber(ev.args and ev.args[1]) or 0, tonumber(ev.args and ev.args[2]) or 0
  local filter = tonumber(ev.args and ev.args[4]) or 0
  local is_pointer = VRFW.memory.is_pointer
  if not (is_pointer(agg) and is_pointer(entries) and is_pointer(filter)) then return end
  built_list = agg - SCROLL.AGG_IN_LIST
  local tab = rd("u8", filter + AGG.TAB)
  local set = type(tab) == "number" and HIDDEN[tab] or nil
  if set == nil then return end
  local n = rd("u32", agg + AGG.COUNT)
  if type(n) ~= "number" or n > AGG.MAX then return end
  COUNTS[tab] = { built = n, listed = n }
  if n == 0 or next(set) == nil then
    note(string.format("tab %d: %d row(s) built, nothing hidden", tab, n))
    return
  end
  local ptrs = pointer_array(agg, entries, n)
  if ptrs == nil then
    note(string.format("tab %d: the row pointers are in no known layout: every row listed", tab))
    return
  end
  local kept = 0
  for i = 0, n - 1 do
    local p = rd("ptr", ptrs + i * 8)
    local g = p and rd("u32", p)
    if g == nil or not set[u32(g)] then
      if kept ~= i then VRFW.memory.write("ptr", ptrs + kept * 8, p) end
      kept = kept + 1
    end
  end
  COUNTS[tab].listed = kept
  if kept ~= n then
    VRFW.memory.write("u32", agg + AGG.COUNT, kept)
  end
  note(string.format("tab %d: %d of %d rows listed (the list tools hide the rest)", tab, kept, n))
end)
