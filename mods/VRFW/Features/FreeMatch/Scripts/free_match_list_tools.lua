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

local GAMES = {}      -- the games of the last build's rows, in the list's order, as left listed
local GAMES_PER_CALL = 64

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

--- CMND_VRFW_FM_LIST_GAMES(first) -> the rows of the list's last build, then up to 64 of their games from row `first` (0 =
--- the top) on, in the list's order; nothing while the list hook is not live. Its first call installs the hook, so a menu
--- asks once before the list is built.
function VRFW.free_match_list_tools.games(first)
  if not ensure_hook() then return end
  first = math.max(0, math.floor(tonumber(first) or 0))
  return #GAMES, table.unpack(GAMES, first + 1, math.min(#GAMES, first + GAMES_PER_CALL))
end

-- the row pointer array of a built list: the retail one, else the raised one (opponent_rows)
local function pointer_array(agg, entries, n)
  for _, off in ipairs({ AGG.PTRS, AGG.RAISED_PTRS }) do
    local first = rd("ptr", agg + off)
    if type(first) == "number" and first >= entries and first < entries + n * AGG.ENTRY then return agg + off end
  end
  return nil
end

-- Takes the games of `set` out of the rows of the list just built (`ptrs`: its row pointers, n of them) and keeps the
-- games left in GAMES; answers how many.
local function sift(ptrs, n, set)
  local kept = 0
  for i = 0, n - 1 do
    local p = rd("ptr", ptrs + i * 8)
    local g = p and rd("u32", p)
    local game = g ~= nil and u32(g) or 0
    if g == nil or set == nil or not set[game] then
      if kept ~= i then VRFW.memory.write("ptr", ptrs + kept * 8, p) end
      kept = kept + 1
      GAMES[kept] = game
    end
  end
  return kept
end

VRFW.on("hook:" .. HOOK .. ":post", function(ev)
  local agg, entries = tonumber(ev.args and ev.args[1]) or 0, tonumber(ev.args and ev.args[2]) or 0
  local filter = tonumber(ev.args and ev.args[4]) or 0
  local is_pointer = VRFW.memory.is_pointer
  if not (is_pointer(agg) and is_pointer(entries) and is_pointer(filter)) then return end
  local n = rd("u32", agg + AGG.COUNT)
  if type(n) ~= "number" or n > AGG.MAX then return end
  GAMES = {}
  local tab = rd("u8", filter + AGG.TAB)
  local set = type(tab) == "number" and HIDDEN[tab] or nil
  if set ~= nil then COUNTS[tab] = { built = n, listed = n } end
  if n == 0 then return end
  local ptrs = pointer_array(agg, entries, n)
  if ptrs == nil then
    note(string.format("tab %s: the row pointers are in no known layout: every row listed, its games unknown", tostring(tab)))
    return
  end
  local kept = sift(ptrs, n, set)
  if kept ~= n then
    COUNTS[tab].listed = kept
    VRFW.memory.write("u32", agg + AGG.COUNT, kept)
    note(string.format("tab %d: %d of %d rows listed (the list tools hide the rest)", tab, kept, n))
  end
end)
