-- vrfw: order = 550
-- Menu redirect: the declared VRFW.Menu.Redirect pairs, one winner per redirected menu; with `root = true` also the
-- game's own root reservations of the menu (docs/framework/menu-redirect.md §4).

--- Internal: The declared menu redirects of the script VM, answered by CMND_VRFW_MENU_REDIRECTS.
VRFW.menu_redirects = VRFW.menu_redirects or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("menu_redirects")

local PAIRS = {}  -- { from crc, to crc }

-- the root side (`root = true`): the detour on the game's ReserveMenu (Features/MenuEngine/Code/menu_redirects.toml) and its tables
local ROOT_HOOK = "VRFW.MenuRedirect.RootReserve"
local ROOT_TABLE = "VRFW.MenuRedirect.Roots"        -- from crc -> 1: the detour's pre handler runs for it
local RESERVED_TABLE = "VRFW.MenuRedirect.Reserved" -- from and to crcs -> 1: its post handler runs for them
local ROOTS = {}      -- from crc -> { to = crc, save = bool, key, from_name, to_name }
local real_once = {}  -- from crc -> true: its next accepted root reservation is the real menu (a pass-through)
local rewritten = nil -- { from, to, scene }: the reservation the pre handler rewrote, until its post handler sees it accepted
local landed = {}     -- reserved crc -> { from, scene }: an accepted reservation of `from` reserved it; taken when it opens
-- a target that is a menu scene's root menu with no scene up (menu_scene.lua's native table, filled only then) is
-- reached through its scene: the reservation names the scene loader, which loads the scene's map in this rpg scene,
-- and the title over that map opens the target (docs/framework/menu-redirect.md §4, menu-scene.md «A way back into a
-- scene's root menu»); the target never opens bare first
local SCENE_ROOT_TABLE = "VRFW.MenuScene.RootLoad"
local SCENE_LOADER = "setting_top_menu"
-- the game's return menu (Features/MenuEngine/Code/menu_redirects.toml): the screen the VS root opens straight at its open
local RETURN_MENU_GLOBAL = "menu_return_menu"

-- the menu registry name of a declaration field, trimmed; nil when empty
local function menu_name(v)
  if type(v) ~= "string" then return nil end
  local name = VRFW.strings.trim(v)
  if name == "" then return nil end
  return name
end

-- the winning declaration of each redirected menu: the higher `priority`, then the later declaration
local function winners(decls)
  local won = {}
  for _, d in ipairs(decls) do
    local from, to = menu_name(d.v.from), menu_name(d.v.to)
    if from == nil or to == nil then
      warn(string.format("%s: `from` and `to` must name a menu: left out", d.key))
    elseif from == to then
      warn(string.format("%s: menu %s redirected to itself: left out", d.key, from))
    else
      local priority = math.floor(tonumber(d.v.priority) or 0)
      local current = won[from]
      if current == nil or priority >= current.priority then
        if current ~= nil and current.to ~= to then
          warn(string.format("%s: menu %s was redirected by %s: %s wins (priority %d >= %d)", d.key, from, current.key,
            d.key, priority, current.priority))
        end
        won[from] = { to = to, priority = priority, key = d.key, root = d.v.root == true, save = d.v.save == true }
      else
        warn(string.format("%s: menu %s stays redirected by %s (priority %d > %d)", d.key, from, current.key,
          current.priority, priority))
      end
    end
  end
  return won
end

-- ReserveMenu, before the game's code, for a reservation of a root-redirected menu: the request names `to` instead,
-- unless a pass-through asked for the real menu (CMND_VRFW_MENU_ROOT_REAL)
local function on_root_reserve(ev)
  local request = ev.args[2]
  local from = tonumber(VRFW.memory.read("u32", request))
  local r = from and ROOTS[from]
  rewritten = nil
  if r == nil or real_once[from] then return nil end
  local ok, loads = pcall(VRFW.native.table_get, SCENE_ROOT_TABLE, r.to)
  local scene = ok and loads == 1
  local to = scene and VRFW.crc32(SCENE_LOADER) or r.to
  if VRFW.memory.write("u32", request, to) ~= true then
    warn(string.format("%s: the root reservation of %s could not be rewritten: %s opens", r.key, r.from_name, r.from_name))
    return nil
  end
  rewritten = { from = from, to = to, scene = scene }
  return nil
end

-- ReserveMenu, after the game's code, for an accepted reservation of a redirected menu or of a target: a refused
-- reservation (another one runs; its caller tries again) neither takes the pass-through's mark nor lands
local function on_root_reserved(ev)
  local menu = tonumber(VRFW.memory.read("u32", ev.args[2]))
  local w = rewritten
  rewritten = nil
  if menu ~= nil and real_once[menu] and ROOTS[menu] then
    real_once[menu] = nil
    info(string.format("root reservation of %s: the real menu (a pass-through asked for it)", ROOTS[menu].from_name))
  elseif w ~= nil and menu == w.to then
    local r = ROOTS[w.from]
    landed[w.to] = { from = w.from, scene = w.scene and r.to or nil }
    if w.scene then
      info(string.format("root reservation of %s reserves %s, which loads the scene of %s first (%s)", r.from_name,
        SCENE_LOADER, r.to_name, r.key))
    else
      info(string.format("root reservation of %s reserves %s instead (%s)", r.from_name, r.to_name, r.key))
    end
  end
  return nil
end

-- the root side: the tables and the detour, once, while a declaration asks for it
local function start_roots(roots)
  if #roots == 0 then return end
  local ok, done, why = pcall(VRFW.hook.apply, ROOT_HOOK)
  if not ok or done ~= true then
    warn(string.format("detour %s not installed (%s): the game's root reservations of %s stay its own", ROOT_HOOK,
      tostring(ok and why or done), table.concat(roots, ", ")))
    ROOTS = {}
    return
  end
  for from, r in pairs(ROOTS) do
    pcall(VRFW.native.table_set, ROOT_TABLE, from, 1)
    pcall(VRFW.native.table_set, RESERVED_TABLE, from, 1)
    pcall(VRFW.native.table_set, RESERVED_TABLE, r.to, 1)
  end
  pcall(VRFW.native.table_set, RESERVED_TABLE, VRFW.crc32(SCENE_LOADER), 1)
  VRFW.on("hook:" .. ROOT_HOOK, on_root_reserve)
  VRFW.on("hook:" .. ROOT_HOOK .. ":post", on_root_reserved)
  info("root reservations redirected: " .. table.concat(roots, ", "))
end

local function start()
  local schema, why = D.schema("VRFW.Menu.Redirect")
  if not schema then
    warn(why .. ": every script opens its own menus")
    return
  end
  local parts, roots = {}, {}
  local won = winners(D.load(schema, warn))
  for from, w in pairs(won) do
    if won[w.to] ~= nil then
      -- the menu side follows one step: a chain or a cycle would open a menu nobody declared as the target
      warn(string.format("%s: target %s of menu %s is itself redirected by %s: left out", w.key, w.to, from, won[w.to].key))
    else
      PAIRS[#PAIRS + 1] = { VRFW.crc32(from), VRFW.crc32(w.to) }
      parts[#parts + 1] = string.format("%s (%s -> %s)", w.key, from, w.to)
      if w.root then
        ROOTS[VRFW.crc32(from)] = { to = VRFW.crc32(w.to), save = w.save, key = w.key, from_name = from, to_name = w.to }
        roots[#roots + 1] = string.format("%s -> %s%s", from, w.to, w.save and " (saves at its open)" or "")
      end
    end
  end
  if #PAIRS == 0 then
    info("off: no mod redirects a menu")
  else
    table.sort(parts)
    info("on: " .. table.concat(parts, ", "))
  end
  table.sort(roots)
  start_roots(roots)
end

--- Internal: CMND_VRFW_MENU_REDIRECTS() -> n, from 1, to 1, … (the crc32 of each menu name).
function VRFW.menu_redirects.list()
  local out = {}
  for _, p in ipairs(PAIRS) do
    out[#out + 1] = p[1]
    out[#out + 1] = p[2]
  end
  return #PAIRS, table.unpack(out)
end

--- Internal: CMND_VRFW_MENU_ROOT_REAL(menu, on) -> true | false: on = true: the next accepted root reservation of `menu` (a root redirect's `from`, crc32) reserves the real menu; on = false drops that mark. False when `menu` has no root redirect.
function VRFW.menu_redirects.real_root(menu, on)
  menu = tonumber(menu)
  if menu == nil or ROOTS[menu] == nil then return false end
  real_once[menu] = on ~= false or nil
  return true
end

--- Internal: CMND_VRFW_MENU_ROOT_LANDED(menu) -> from, save, scene: the root menu `menu` (crc32) opened in place of `from` by a root redirect (answered once per redirected reservation); scene = the redirect's target (crc32) when `menu` is the scene loader that loads that target's scene first, else 0; 0, 0, 0 when it did not.
function VRFW.menu_redirects.root_landed(menu)
  menu = tonumber(menu)
  local l = menu and landed[menu]
  if l == nil then return 0, 0, 0 end
  landed[menu] = nil
  local r = ROOTS[l.from]
  return l.from, (r and r.save) and 1 or 0, l.scene or 0
end

--- Internal: CMND_VRFW_MENU_RETURN_SET(menu) -> true | false: the game's return menu (game profile Menu.ReturnMenu) is `menu` (crc32; 0 = none): soccer_top_menu opens that screen straight at its open, as after a match (docs/framework/menu-redirect.md §5). False when the variable is not known on this build.
function VRFW.menu_redirects.return_menu(menu)
  menu = tonumber(menu)
  local at = VRFW.memory.global_addr(RETURN_MENU_GLOBAL)
  if menu == nil or at == nil or at == 0 then return false end
  return VRFW.memory.write("u32", at, menu % 0x100000000) == true
end

start()
