-- Internal: VRFW > save check (docs/framework/save-check.md): the «Revisar errores» row of Options. A on it saves the
-- game, backs up every slot (CMND_VRFW_BACKUP_NOW), runs every check declared on the menu host
-- `setting_top_menu.save_check` in order, saves again when one restored something and shows one summary. Event-driven:
-- the row's press runs it, nothing per frame. No engine call at load time. Log: «VRFW save_check …» lines.

VRFW.save_check = VRFW.save_check or {}
local S = VRFW.save_check

--- Internal: the menu host whose entries are the checks.
S.HOST = "setting_top_menu.save_check"
--- Internal: row type index of the save check row in the options list.
S.ROW_TYPE = 41                       -- t2[41]: an index no other entry uses (retail 0-4, mods 5-8, «Ajustar save» 40)
--- Internal: row type index of the licenses entry.
S.LICENSES_TYPE = 3                   -- t2[3] "Licencias"
--- Internal: hash of the small list item layer.
S.SMALL_LIST = VRFW.name_ids.mainmenu90_12_list_item_small
--- Internal: the reason of the backup set made before the checks.
S.BACKUP_REASON = "pre_save_check"
--- Internal: frames to wait for an auto-save job, at most.
S.SAVE_WAIT_FRAMES = 600              -- the auto-save's job: 10 s at most
--- Internal: command hashes.
S.C = {
  SLOT_ACTIVE = VRFW.commands.VRFW_SLOT_ACTIVE,          -- () -> slot
  SLOT_FLAGS = VRFW.commands.VRFW_SLOT_FLAGS,            -- (n) -> locked, isActive, hasFile
  SLOT_RESERVED = VRFW.commands.VRFW_SLOT_RESERVED,      -- (n) -> reserved, owner, enterable, rootMenu
  BACKUP_NOW = VRFW.commands.VRFW_BACKUP_NOW,            -- (reason) -> ok, set id or why
  TEXT_GET = VRFW.commands.TEXT_GET,                     -- (menu_text id) -> string
  AUTO_SAVE = VRFW.commands.SYSTEM_AUTO_SAVE,
  SAVE_WORKING = VRFW.commands.SAVE_WORKING,             -- a save / load job is running
  SE = VRFW.commands.SND_PLAY_SE,
}
--- Internal: hash of the confirm sound effect.
S.SE_DECIDE = VRFW.name_ids.sy0000
--- Internal: hash of the error sound effect.
S.SE_ERROR = VRFW.name_ids.sy0003
--- Internal: text keys of the row and the messages (menu_text rows, Interface/Saves/Texts/save_check.toml; the
--- refusals are the save adjust's own).
S.T = {
  ROW = "vrfw_save_check_row",
  ROW_HELP = "vrfw_save_check_row_help",
  LINE = "vrfw_save_check_line",                  -- {label}, {n}
  FAILED_LINE = "vrfw_save_check_failed_line",    -- {label}
  DONE = "vrfw_save_check_done",
  NOTHING = "vrfw_save_check_nothing",
  BACKUP_FAILED = "vrfw_save_check_backup_failed",
  NONE = "vrfw_save_check_none",
  LOCKED = "vrfw_save_tools_locked",
  RESERVED = "vrfw_save_tools_reserved",
  BUSY = "vrfw_save_tools_busy",
}

--- Internal: logger of the save check.
S.log = VRFW.logger.new("VRFW save_check")

--- Internal: the text of menu_text key `key` with `{name}` = value for each pair of `values`.
function S.text(key, values)
  local text = VRFW.host.command(S.C.TEXT_GET, VRFW.crc32(key))
  text = type(text) == "string" and text or ""
  for name, value in pairs(values or {}) do
    text = text:gsub("{" .. name .. "}", function() return tostring(value) end)
  end
  return text
end

--- Internal: the declared checks in run order: { key, label, run = function } (an entry whose function this VM lacks
--- is listed with run = nil and reported).
function S.checks()
  local out = {}
  for _, e in ipairs(VRFW.menu.entries(S.HOST)) do
    out[#out + 1] = {key = e.key, label = e.text, run = e.kind == "lua" and VRFW.menu.lua_function(e.value) or nil}
  end
  return out
end

-- Waits for the running save job; true when it ended in time.
local function save_settled()
  local k = 0
  while VRFW.host.command(S.C.SAVE_WORKING) == true and k < S.SAVE_WAIT_FRAMES do
    k = k + 1
    coroutine.yield()
  end
  return VRFW.host.command(S.C.SAVE_WORKING) ~= true, k
end

-- Starts an auto-save and waits for it; true when it ended in time.
local function save_now(why)
  VRFW.host.command(S.C.AUTO_SAVE)
  coroutine.yield()
  local done, k = save_settled()
  S.log(why, done and "saved in" or "the auto-save is still running after", k, "frames")
  return done
end

-- Why the active slot cannot be checked (a refusal text key), or nil.
local function refusal(slot)
  if type(slot) ~= "number" or slot < 1 then
    return S.T.BUSY
  end
  if VRFW.host.command(S.C.SLOT_FLAGS, slot) == true then
    return S.T.LOCKED
  end
  if VRFW.host.command(S.C.SLOT_RESERVED, slot) == true then
    return S.T.RESERVED
  end
  return nil
end

-- Runs one check; answers how many things it restored, or nil and why it failed.
local function run_check(c)
  if c.run == nil then
    return nil, "no function in this menu"
  end
  local ok, answer = pcall(c.run, c)
  if not ok then
    return nil, tostring(answer)
  end
  if type(answer) == "table" then
    if answer.log ~= nil and answer.log ~= "" then
      S.log(c.key, tostring(answer.log))
    end
    return tonumber(answer.count) or 0
  end
  return tonumber(answer) or 0
end

--- Internal: runs every check on the save being played after a backup; shows the summary.
function S.session()
  local checks = S.checks()
  if #checks == 0 then
    VRFW.question.notice(S.text(S.T.NONE))
    return
  end
  local slot = VRFW.host.command(S.C.SLOT_ACTIVE)
  local refused = refusal(slot)
  if refused ~= nil then
    S.log("slot", tostring(slot), "refused:", refused)
    funcLuaCommand(S.C.SE, S.SE_ERROR)
    VRFW.question.notice(S.text(refused))
    return
  end
  if not save_now("before the backup:") then
    VRFW.question.notice(S.text(S.T.BUSY))
    return
  end
  local backed, set = VRFW.host.command(S.C.BACKUP_NOW, S.BACKUP_REASON)
  if backed ~= true then
    S.log("backup of slot", slot, "FAILED:", tostring(set), ": nothing checked")
    funcLuaCommand(S.C.SE, S.SE_ERROR)
    VRFW.question.notice(S.text(S.T.BACKUP_FAILED))
    return
  end
  S.log("slot", slot, "backed up in set", tostring(set), ";", #checks, "check(s)")
  local lines, total = {}, 0
  for _, c in ipairs(checks) do
    local n, why = run_check(c)
    local label = S.text(c.label)
    if n == nil then
      S.log(c.key, "FAILED:", why)
      lines[#lines + 1] = S.text(S.T.FAILED_LINE, {label = label})
    else
      S.log(c.key, n, "restored")
      if n > 0 then
        total = total + n
        lines[#lines + 1] = S.text(S.T.LINE, {label = label, n = n})
      end
    end
  end
  if total > 0 and not save_now("after the checks:") then
    S.log("the save after the checks did not end in time: the next save keeps the restored state")
  end
  funcLuaCommand(S.C.SE, total > 0 and S.SE_DECIDE or S.SE_ERROR)
  lines[#lines + 1] = S.text(total > 0 and S.T.DONE or S.T.NOTHING)
  S.log("slot", slot, ":", total, "restored in all")
  VRFW.question.notice(table.concat(lines, "\n"))
end

if VRFW.host ~= nil then
  VRFW.host.on("setting_top_menu", "@edit", {
    id = "VRFW.save_check.row",
    fn = function(L)
      local t2 = L.t2
      if type(t2) ~= "table" then
        S.log("no locals of setting_top_menu (VRFW.debug off?): no «Revisar errores» row")
        return
      end
      t2[S.ROW_TYPE] = {
        buttonType = 1,
        buttonLayerName = S.SMALL_LIST,
        buttonTextName = VRFW.crc32(S.T.ROW),
        explanationTextName = VRFW.crc32(S.T.ROW_HELP),
        listItemOnTextureName = 0,
        listItemOffTextureName = 0,
        menuObjectName = 0,
      }
    end,
  })
  VRFW.host.on("setting_top_menu", "OnInit", {
    id = "VRFW.save_check.order",
    phase = "after",
    fn = function()
      local L = VRFW.host.hosts.setting_top_menu and VRFW.host.hosts.setting_top_menu.L
      local t, t2 = L and L.t, L and L.t2
      if type(t) ~= "table" or type(t2) ~= "table" or t2[S.ROW_TYPE] == nil or L.flag4 ~= true then
        return
      end
      -- right after «Ajustar save» when it is listed, else right after «Licencias»
      local tools = VRFW.save_tools ~= nil and VRFW.save_tools.ROW_TYPE or nil
      local at, after_tools = nil, nil
      for i, v in ipairs(t) do
        if v == S.ROW_TYPE then return end
        if v == S.LICENSES_TYPE then at = i end
        if tools ~= nil and v == tools then after_tools = i end
      end
      at = after_tools or at
      if at == nil then
        return
      end
      table.insert(t, at + 1, S.ROW_TYPE)
      S.log("«Revisar errores» row added")
    end,
  })
  VRFW.host.on("setting_top_menu", "OnDecideFocus", {
    id = "VRFW.save_check.decide",
    fn = function(nxt, a1, a2, ...)
      if a1 == S.SMALL_LIST and type(GetLitItemType) == "function" and GetLitItemType(a1, a2) == S.ROW_TYPE then
        return S.session()
      end
      return nxt(a1, a2, ...)
    end,
  })
end
