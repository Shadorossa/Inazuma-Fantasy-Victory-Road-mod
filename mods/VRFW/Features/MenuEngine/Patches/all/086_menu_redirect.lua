-- lua_patch.scope: menus (hooks menu commands and wraps OnInit at load)

-- VRFW › menu redirect, menu side (every script VM): opening a declared menu opens its replacement, and a root menu
-- opened in place of a root-redirected one logs it and saves when asked (docs/framework/menu-redirect.md).
if VRFW.menu_redirect == nil then
  local K = VRFW.commands
  local OWNER = "VRFW.menu_redirect"
  local M = {
    map = nil,                  -- from menu crc -> to menu crc (this VM), read at the first menu command
    open = {},                  -- from menu crc -> to menu crc, while a redirected open is up
    log = nil,
  }
  --- Advanced: The menu redirects of this VM: opening a declared menu opens its replacement.
  VRFW.menu_redirect = M

  local function unsigned(v) return VRFW.ids.unsigned_or(v, nil) end

  local function log(...)
    if M.log == nil then M.log = VRFW.logger.new("VRFW.MenuRedirect") end
    M.log(...)
  end

  -- the declared pairs, read through the command under every hook; a failed read is logged and tried again later
  local function load()
    local r = table.pack(pcall(VRFW.host.real_command, VRFW.crc32("CMND_VRFW_MENU_REDIRECTS")))
    if not r[1] or type(r[2]) ~= "number" then
      log("CMND_VRFW_MENU_REDIRECTS did not answer (" .. tostring(r[2]) .. "): menus open unredirected until it does")
      return nil
    end
    local map = {}
    for i = 1, r[2] do
      local from, to = unsigned(r[1 + 2 * i]), unsigned(r[2 + 2 * i])
      if from ~= nil and to ~= nil and from ~= to then
        map[from] = to
      end
    end
    return map
  end

  --- Advanced: The menu opened instead of `menu` (a crc32 of its registry name), or nil when it is not redirected.
  function M.target(menu)
    if M.map == nil then
      M.map = load()
      if M.map == nil then return nil end
    end
    local from = unsigned(menu)
    return from ~= nil and M.map[from] or nil
  end

  -- The first open of each menu that was already up, logged once per VM with the Lua lines that asked for it: a flow
  -- should close or reuse a menu that is up, never open it again (owner 2026-11-29: the miximax pick should leave only
  -- the bank open). The watchdog's `menus open [... xN]` counts opens since the last CMND_CLOSE_MENU_OBJECT, and a
  -- menu that closes itself never goes through it, so xN alone does not show a second copy; this line does.
  local reopened = {}
  local function opener()
    local dbg = rawget(_ENV, "debug") or VRFW.debug
    if type(dbg) ~= "table" or type(dbg.getinfo) ~= "function" then
      return "?"
    end
    local lines = {}
    for level = 3, 12 do
      local info = dbg.getinfo(level, "Sl")
      if info == nil then
        break
      end
      local src = tostring(info.source):gsub("^[=@]", ""):gsub("^patch:", "")
      if not src:find("_command_hooks", 1, true) and not src:find("_menu_redirect", 1, true) and info.currentline ~= nil
        and info.currentline > 0 then
        lines[#lines + 1] = src .. ":" .. tostring(info.currentline)
        if #lines == 3 then
          break
        end
      end
    end
    return #lines > 0 and table.concat(lines, " < ") or "the game (no Lua line)"
  end
  local function note_reopen(menu)
    local key = unsigned(menu)
    if key == nil or reopened[key] then
      return
    end
    local ok, up = pcall(VRFW.host.real_menu_command, K.IS_EXIST_MENU_OBJECT, menu)
    if ok and up == true then
      reopened[key] = true
      local where_ok, where = pcall(opener)
      log(string.format("menu 0x%08X opened again while it is up, asked by %s", key,
        where_ok and where or "?"))
    end
  end

  -- CMND_OPEN_MENU_OBJECT(menu, …): a redirected menu opens its target, and its later checks answer for the target
  local function open(nxt, id, menu, ...)
    local to = M.target(menu)
    note_reopen(to or menu)
    if to == nil then
      return nxt(id, menu, ...)
    end
    local from = unsigned(menu)
    M.open[from] = to
    log(string.format("menu 0x%08X opened as 0x%08X", from, to))
    return nxt(id, to, ...)
  end

  -- a command about one menu: while a redirected open of it is up, it is about the target
  local function about_open(nxt, id, menu, ...)
    local from = unsigned(menu)
    local to = from ~= nil and M.open[from] or nil
    if to == nil then
      return nxt(id, menu, ...)
    end
    return nxt(id, to, ...)
  end

  -- CMND_IS_EXIST_MENU_OBJECT(menu): the redirected open ends when its target is gone
  local function exists(nxt, id, menu, ...)
    local from = unsigned(menu)
    local to = from ~= nil and M.open[from] or nil
    if to == nil then
      return nxt(id, menu, ...)
    end
    local up = nxt(id, to, ...)
    if up ~= true then M.open[from] = nil end
    return up
  end

  -- the root side (docs/framework/menu-redirect.md §4): the game's own root reservations of a `root = true` redirect's
  -- `from` reserve its `to` (VRFW's menu_redirects script, on the game's ReserveMenu)

  --- Advanced: The next root reservation of `menu` (its registry name or crc32) reserves the real menu, not the menu its root redirect names: a pass-through that must reach it (VRFW.mode.open_direct). `on` = false drops that mark. Answers true when `menu` has a root redirect. Not at load.
  function M.real_root(menu, on)
    if type(menu) == "string" then menu = VRFW.crc32(menu) end
    local ok, done = pcall(VRFW.host.real_command, VRFW.crc32("CMND_VRFW_MENU_ROOT_REAL"), menu, on ~= false)
    return ok and done == true
  end

  --- Advanced: The game's return menu is `menu` (its registry name or crc32; 0 = none): soccer_top_menu opens that screen straight at its open, as the game reopens it after a match, and never draws its own page (docs/framework/menu-redirect.md §5). Answers true when written. Not at load.
  function M.return_menu(menu)
    if type(menu) == "string" then menu = VRFW.crc32(menu) end
    local ok, done = pcall(VRFW.host.real_command, VRFW.crc32("CMND_VRFW_MENU_RETURN_SET"), menu)
    return ok and done == true
  end

  -- this VM's menu opened in place of a root-redirected menu: the line, and the game's autosave the declaration asks
  -- for (the retail menu saves when it opens: after a match among others). The scene loader opened for a target that is
  -- a menu scene's root menu selects that scene before its own OnInit handlers ask the scene's state (this wrap runs
  -- around the menu's OnInit, before every `after` handler), and the autosave runs in the background.
  local HERE = VRFW.host.script()
  local function land()
    local r = table.pack(pcall(VRFW.host.real_command, VRFW.crc32("CMND_VRFW_MENU_ROOT_LANDED"), VRFW.crc32(HERE)))
    local from = r[1] and unsigned(r[2]) or nil
    if from == nil or from == 0 then return end
    local save = r[3] == 1 and VRFW.reset ~= nil
    local scene = unsigned(r[4])
    if scene ~= nil and scene ~= 0 then
      local key, why = VRFW.reset.scene_landing(scene, save)
      log(string.format("%s opened in place of root menu 0x%08X for root menu 0x%08X: %s", HERE, from, scene,
        key and ("it loads " .. key .. " first (no title, no save read)" .. (save and ", the autosave in the background" or ""))
          or ("no scene selected (" .. tostring(why) .. "): Options opens as the game's")))
      return
    end
    local saving = save and VRFW.reset.save(false) or false
    log(string.format("%s opened in place of root menu 0x%08X%s", HERE, from,
      save and (saving and ": the game's autosave runs" or ": no save job after the autosave request") or ""))
  end
  if HERE ~= nil then
    VRFW.host.wrap("OnInit", function(original)
      return function(...)
        local r = table.pack(original(...))
        local ok, err = pcall(land)
        if not ok then log(HERE, "root redirect landing failed:", tostring(err)) end
        return table.unpack(r, 1, r.n)
      end
    end, { id = "VRFW.menu_redirect.root_landing", stem = HERE })
  end

  VRFW.host.hook_command(K.OPEN_MENU_OBJECT, open, OWNER)
  VRFW.host.hook_command({ K.CLOSE_MENU_OBJECT, K.IS_CLOSING_MENU_OBJECT, K.IS_OPEN_MENU_OBJECT }, about_open, OWNER)
  VRFW.host.hook_command(K.IS_EXIST_MENU_OBJECT, exists, OWNER, { menu = true })
end
