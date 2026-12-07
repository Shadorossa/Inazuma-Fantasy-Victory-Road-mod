-- Player Bank open probe (debug switch bank_open_probe, docs/framework/debug-flags.md): the first Player Bank of the
-- session logs, in order, every list rebuild and its caller: the list tab set and list refresh commands, the bank's
-- tab, filter and setup functions, the card filter tab and bank player filter commands, each with the card level
-- fills (command 0x09CD6A91, about 5 per grid card in the 2026-12-03 census) counted since the line before. One line
-- per event, written once in the session (CMND_VRFW_LOG_ONCE), at most MAX_LINES. Registers in OnInit only.
if VRFW.host ~= nil and VRFW.host.script() ~= nil and VRFW.bank_open_probe == nil then
  local P = {
    STEM = "chara_bank_menu",
    OWNER = "VRFW.bank_open_probe",
    SWITCH = "bank_open_probe",
    MAX_LINES = 80,
    DEPTH = 12,
    LEVEL_FILL = 164457105,   -- 0x09CD6A91: the card's level cap and grey-out (retail UpdateLevelCapAndGrayout)
    MENU_COMMANDS = { LIST_TAB_SET = VRFW.commands.LIST_TAB_SET, LIST_REFRESH = VRFW.commands.LIST_REFRESH },
    SCRIPT_COMMANDS = { CARD_FILTER_TAB_SET = VRFW.commands.VRFW_CARD_FILTER_TAB_SET,
      BANK_FILTER_ON = VRFW.commands.VRFW_BANK_FILTER_ON },
    FUNCTIONS = { "OnSetupLayer", "OnListTabChanged", "SetCharaBankListFilter", "UpdateList" },
    -- OnSetupLayer is noted only for the bank's card list: one line per card instance spent the 80 lines before the
    -- first list rebuild (owner log 2026-12-03)
    SETUP_LAYERS = { [VRFW.crc32("team14_01_chara_bank_list")] = true },
    -- stack frames that are the hooks' own plumbing, not a caller
    PLUMBING = { "190_bank_open_probe", "085_command_hooks", "005_vrfw_host" },
    lines = 0,
    fills = 0,
  }
  --- Internal: The Player Bank open probe (debug switch bank_open_probe).
  VRFW.bank_open_probe = P

  local function debug_library()
    local global = rawget(_ENV, "debug")
    if type(global) == "table" and type(global.getinfo) == "function" then
      return global
    end
    local given = rawget(VRFW, "debug")
    if type(given) == "table" and type(given.getinfo) == "function" then
      return given
    end
    return nil
  end

  local function plumbing(source)
    for _, part in ipairs(P.PLUMBING) do
      if source:find(part, 1, true) then
        return true
      end
    end
    return false
  end

  -- The first two Lua lines of other files above the probe: "975_03_...:1567 < 083_bank_set_grid.lua:498".
  local function caller()
    local d = P.debug
    if d == nil then
      return "?"
    end
    local found = {}
    for level = 3, P.DEPTH do
      local info = d.getinfo(level, "Sl")
      if info == nil then
        break
      end
      local source = tostring(info.short_src)
      if info.what ~= "C" and not plumbing(source) then
        found[#found + 1] = source .. ":" .. tostring(info.currentline)
        if #found == 2 then
          break
        end
      end
    end
    return #found > 0 and table.concat(found, " < ") or "?"
  end

  local function note(what, ...)
    if P.lines >= P.MAX_LINES then
      return
    end
    P.lines = P.lines + 1
    local args = {}
    for i = 1, select("#", ...) do
      args[#args + 1] = tostring((select(i, ...)))
    end
    P.log.once_in_session("#" .. P.lines, what, "(" .. table.concat(args, ", ") .. ")", "level fills before:", P.fills,
      "caller:", caller())
    P.fills = 0
  end

  local function start()
    P.debug = debug_library()
    P.log = VRFW.logger.new(P.OWNER)
    VRFW.host.hook_command(P.LEVEL_FILL, function(nxt, id, ...)
      P.fills = P.fills + 1
      return nxt(id, ...)
    end, P.OWNER .. ".fills", { menu = true })
    VRFW.host.hook_command(P.LEVEL_FILL, function(nxt, id, ...)
      P.fills = P.fills + 1
      return nxt(id, ...)
    end, P.OWNER .. ".fills")
    for name, id in pairs(P.MENU_COMMANDS) do
      VRFW.host.hook_command(id, function(nxt, cmd, ...)
        note(name, ...)
        return nxt(cmd, ...)
      end, P.OWNER .. "." .. name, { menu = true })
    end
    for name, id in pairs(P.SCRIPT_COMMANDS) do
      VRFW.host.hook_command(id, function(nxt, cmd, ...)
        note(name, ...)
        return nxt(cmd, ...)
      end, P.OWNER .. "." .. name)
    end
    for _, point in ipairs(P.FUNCTIONS) do
      VRFW.host.on(P.STEM, point, { id = P.OWNER .. "." .. point, phase = "before", fn = function(...)
        if point ~= "OnSetupLayer" or P.SETUP_LAYERS[(...)] then
          note(point, ...)
        end
      end })
    end
    note("OnInit")
  end

  VRFW.host.on(P.STEM, "OnInit", { id = P.OWNER .. ".start", phase = "before", fn = function()
    local ok, on = pcall(funcLuaCommand, VRFW.commands.VRFW_DEBUG_SWITCH, P.SWITCH)
    if ok and on == true then
      start()
    end
  end })
end
