-- Player Bank name search probe (debug switch bank_search_probe, docs/framework/debug-flags.md): every time the bank
-- enters its name search (ChangeTabMode 1), its search field gets the focus (OnChangeFocus of the search tab) or the
-- field is decided (OnDecideFocus of the search tab: the game keyboard opens), one line names the event, the menu keys
-- held at that moment (X / CMD_FUNC4, A / CMD_ENTER and CMD_ENTER_CLICK, the mouse's left button), the pointer-moved
-- answers of both game builds, the pointer position and the Lua caller. Events only; registers in OnInit.
if VRFW.host ~= nil and VRFW.host.script() ~= nil and VRFW.bank_search_probe == nil then
  local N = VRFW.name_ids
  local P = {
    STEM = "chara_bank_menu",
    OWNER = "VRFW.bank_search_probe",
    SWITCH = "bank_search_probe",
    SEARCH_TAB = N.cmn06_21_list_tab_search,
    SEARCH_MODE = 1,                              -- ChangeTabMode's name search mode
    CHECK_INPUT = N.CMND_CHECK_INPUT_CMD,         -- (control, command) -> true while held
    MENU_CTRL = N.MENU_CTRL,
    KEYS = { "CMD_FUNC4", "CMD_ENTER", "CMD_ENTER_CLICK", "CMD_VRFW_MOUSE_LEFT" },
    POINTER_MOVED = { VRFW.commands.POINTER_MOVED, VRFW.commands.POINTER_MOVED_BY_MOUSE },
    DEPTH = 12,
    PLUMBING = { "191_bank_search_probe", "005_vrfw_host" },
  }
  --- Internal: The Player Bank name search probe (debug switch bank_search_probe).
  VRFW.bank_search_probe = P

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

  -- The first two Lua lines of other files above the probe, or "engine" when the game itself called in.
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
    return #found > 0 and table.concat(found, " < ") or "engine"
  end

  local function held()
    local down = {}
    for _, name in ipairs(P.KEYS) do
      if VRFW.host.command(P.CHECK_INPUT, P.MENU_CTRL, N[name]) == true then
        down[#down + 1] = name
      end
    end
    return #down > 0 and table.concat(down, "+") or "none"
  end

  local function pointer()
    local moved = {}
    for _, id in ipairs(P.POINTER_MOVED) do
      moved[#moved + 1] = tostring(VRFW.host.menu_command(id))
    end
    local x, y = VRFW.host.menu_command(VRFW.commands.POINTER_POSITION)
    return table.concat(moved, "/"), tostring(x) .. "," .. tostring(y)
  end

  local function note(what)
    local moved, at = pointer()
    P.log(what, "keys held:", held(), "pointer moved:", moved, "pointer at:", at, "caller:", caller())
  end

  local function start()
    P.debug = debug_library()
    P.log = VRFW.logger.new(P.OWNER)
    VRFW.host.on(P.STEM, "ChangeTabMode", { id = P.OWNER .. ".mode", phase = "before", fn = function(mode)
      if mode == P.SEARCH_MODE then
        note("name search on")
      end
    end })
    VRFW.host.on(P.STEM, "OnChangeFocus", { id = P.OWNER .. ".focus", phase = "before", fn = function(layer)
      if layer == P.SEARCH_TAB then
        note("search field focused")
      end
    end })
    VRFW.host.on(P.STEM, "OnDecideFocus", { id = P.OWNER .. ".decide", phase = "before", fn = function(layer)
      if layer == P.SEARCH_TAB then
        note("search field decided")
      end
    end })
  end

  VRFW.host.on(P.STEM, "OnInit", { id = P.OWNER .. ".start", phase = "before", fn = function()
    local ok, on = pcall(funcLuaCommand, VRFW.commands.VRFW_DEBUG_SWITCH, P.SWITCH)
    if ok and on == true then
      start()
    end
  end })
end
