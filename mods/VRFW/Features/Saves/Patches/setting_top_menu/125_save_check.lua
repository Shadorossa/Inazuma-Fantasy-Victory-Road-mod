-- Internal: VRFW > save check (docs/framework/save-check.md): the «Revisar errores» row of Options. A on it saves the
-- game, backs up every slot (CMND_VRFW_BACKUP_NOW), runs every check declared on the menu host
-- `setting_top_menu.save_check` in order, saves again when one restored something and shows one summary. Event-driven:
-- the row's press runs it, nothing per frame. No engine call at load time. Log: «VRFW save_check …» lines.

VRFW.save_check = VRFW.save_check or {}
local SaveCheck = VRFW.save_check

--- Internal: the menu host whose entries are the checks.
SaveCheck.HOST = "setting_top_menu.save_check"
--- Internal: row type index of the save check row in the options list.
SaveCheck.ROW_TYPE = 41                       -- t2[41]: an index no other entry uses (retail 0-4, mods 5-8, «Ajustar save» 40)
--- Internal: row type index of the licenses entry.
SaveCheck.LICENSES_TYPE = 3                   -- t2[3] "Licencias"
--- Internal: hash of the small list item layer.
SaveCheck.SMALL_LIST = VRFW.name_ids.mainmenu90_12_list_item_small
--- Internal: the reason of the backup set made before the checks.
SaveCheck.BACKUP_REASON = "pre_save_check"
--- Internal: frames to wait for an auto-save job, at most.
SaveCheck.SAVE_WAIT_FRAMES = 600              -- the auto-save's job: 10 s at most
--- Internal: command hashes.
SaveCheck.C = {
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
SaveCheck.SE_DECIDE = VRFW.name_ids.sy0000
--- Internal: hash of the error sound effect.
SaveCheck.SE_ERROR = VRFW.name_ids.sy0003
--- Internal: text keys of the row and the messages (menu_text rows, Features/Saves/Texts/save_check.toml; the
--- refusals are the save adjust's own).
SaveCheck.T = {
  ROW = "vrfw_save_check_row",
  ROW_HELP = "vrfw_save_check_row_help",
  LINE = "vrfw_save_check_line",                  -- {1} = the label, {2} = the count
  FAILED_LINE = "vrfw_save_check_failed_line",    -- {1} = the label
  DONE = "vrfw_save_check_done",
  NOTHING = "vrfw_save_check_nothing",
  BACKUP_FAILED = "vrfw_save_check_backup_failed",
  NONE = "vrfw_save_check_none",
  LOCKED = "vrfw_save_tools_locked",
  RESERVED = "vrfw_save_tools_reserved",
  BUSY = "vrfw_save_tools_busy",
}

--- Internal: logger of the save check.
SaveCheck.log = VRFW.logger.new("VRFW save_check")

--- Internal: the text of menu_text key `key` with {1}, {2}... filled from the arguments.
function SaveCheck.text(key, ...)
  local text = VRFW.host.command(SaveCheck.C.TEXT_GET, VRFW.crc32(key))
  return VRFW.text_fold.fill_template(type(text) == "string" and text or "", ...)
end

--- Internal: the declared checks in run order: { key, label, run = function } (an entry whose function this VM lacks
--- is listed with run = nil and reported).
function SaveCheck.checks()
  local out = {}
  for _, e in ipairs(VRFW.menu.entries(SaveCheck.HOST)) do
    out[#out + 1] = {key = e.key, label = e.text, run = e.kind == "lua" and VRFW.menu.lua_function(e.value) or nil}
  end
  return out
end

-- Waits for the running save job; true when it ended in time.
local function save_settled()
  local k = 0
  while VRFW.host.command(SaveCheck.C.SAVE_WORKING) == true and k < SaveCheck.SAVE_WAIT_FRAMES do
    k = k + 1
    coroutine.yield()
  end
  return VRFW.host.command(SaveCheck.C.SAVE_WORKING) ~= true, k
end

-- Starts an auto-save and waits for it; true when it ended in time.
local function save_now(why)
  VRFW.host.command(SaveCheck.C.AUTO_SAVE)
  coroutine.yield()
  local done, k = save_settled()
  SaveCheck.log(why, done and "saved in" or "the auto-save is still running after", k, "frames")
  return done
end

-- Why the active slot cannot be checked (a refusal text key), or nil.
local function refusal(slot)
  if type(slot) ~= "number" or slot < 1 then
    return SaveCheck.T.BUSY
  end
  if VRFW.host.command(SaveCheck.C.SLOT_FLAGS, slot) == true then
    return SaveCheck.T.LOCKED
  end
  if VRFW.host.command(SaveCheck.C.SLOT_RESERVED, slot) == true then
    return SaveCheck.T.RESERVED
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
      SaveCheck.log(c.key, tostring(answer.log))
    end
    return tonumber(answer.count) or 0
  end
  return tonumber(answer) or 0
end

--- Internal: runs every check on the save being played after a backup; shows the summary.
function SaveCheck.session()
  local checks = SaveCheck.checks()
  if #checks == 0 then
    VRFW.question.notice(SaveCheck.text(SaveCheck.T.NONE))
    return
  end
  local slot = VRFW.host.command(SaveCheck.C.SLOT_ACTIVE)
  local refused = refusal(slot)
  if refused ~= nil then
    SaveCheck.log("slot", tostring(slot), "refused:", refused)
    funcLuaCommand(SaveCheck.C.SE, SaveCheck.SE_ERROR)
    VRFW.question.notice(SaveCheck.text(refused))
    return
  end
  if not save_now("before the backup:") then
    VRFW.question.notice(SaveCheck.text(SaveCheck.T.BUSY))
    return
  end
  local backed, set = VRFW.host.command(SaveCheck.C.BACKUP_NOW, SaveCheck.BACKUP_REASON)
  if backed ~= true then
    SaveCheck.log("backup of slot", slot, "FAILED:", tostring(set), ": nothing checked")
    funcLuaCommand(SaveCheck.C.SE, SaveCheck.SE_ERROR)
    VRFW.question.notice(SaveCheck.text(SaveCheck.T.BACKUP_FAILED))
    return
  end
  SaveCheck.log("slot", slot, "backed up in set", tostring(set), ";", #checks, "check(s)")
  local lines, total = {}, 0
  for _, c in ipairs(checks) do
    local n, why = run_check(c)
    local label = SaveCheck.text(c.label)
    if n == nil then
      SaveCheck.log(c.key, "FAILED:", why)
      lines[#lines + 1] = SaveCheck.text(SaveCheck.T.FAILED_LINE, label)
    else
      SaveCheck.log(c.key, n, "restored")
      if n > 0 then
        total = total + n
        lines[#lines + 1] = SaveCheck.text(SaveCheck.T.LINE, label, n)
      end
    end
  end
  if total > 0 and not save_now("after the checks:") then
    SaveCheck.log("the save after the checks did not end in time: the next save keeps the restored state")
  end
  funcLuaCommand(SaveCheck.C.SE, total > 0 and SaveCheck.SE_DECIDE or SaveCheck.SE_ERROR)
  lines[#lines + 1] = SaveCheck.text(total > 0 and SaveCheck.T.DONE or SaveCheck.T.NOTHING)
  SaveCheck.log("slot", slot, ":", total, "restored in all")
  VRFW.question.notice(table.concat(lines, "\n"))
end

if VRFW.host ~= nil then
  VRFW.host.on("setting_top_menu", "@edit", {
    id = "VRFW.save_check.row",
    fn = function(L)
      local t2 = L.t2
      if type(t2) ~= "table" then
        SaveCheck.log("no locals of setting_top_menu (VRFW.debug off?): no «Revisar errores» row")
        return
      end
      t2[SaveCheck.ROW_TYPE] = {
        buttonType = 1,
        buttonLayerName = SaveCheck.SMALL_LIST,
        buttonTextName = VRFW.crc32(SaveCheck.T.ROW),
        explanationTextName = VRFW.crc32(SaveCheck.T.ROW_HELP),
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
      local L = VRFW.host.locals("setting_top_menu")
      local t, t2 = L and L.t, L and L.t2
      if type(t) ~= "table" or type(t2) ~= "table" or t2[SaveCheck.ROW_TYPE] == nil or L.flag4 ~= true then
        return
      end
      -- right after «Ajustar save» when it is listed, else right after «Licencias»
      local tools = VRFW.save_tools ~= nil and VRFW.save_tools.ROW_TYPE or nil
      local at, after_tools = nil, nil
      for i, v in ipairs(t) do
        if v == SaveCheck.ROW_TYPE then return end
        if v == SaveCheck.LICENSES_TYPE then at = i end
        if tools ~= nil and v == tools then after_tools = i end
      end
      at = after_tools or at
      if at == nil then
        return
      end
      table.insert(t, at + 1, SaveCheck.ROW_TYPE)
      SaveCheck.log("«Revisar errores» row added")
    end,
  })
  VRFW.host.on("setting_top_menu", "OnDecideFocus", {
    id = "VRFW.save_check.decide",
    fn = function(nxt, a1, a2, ...)
      if a1 == SaveCheck.SMALL_LIST and type(GetLitItemType) == "function" and GetLitItemType(a1, a2) == SaveCheck.ROW_TYPE then
        return SaveCheck.session()
      end
      return nxt(a1, a2, ...)
    end,
  })
end
