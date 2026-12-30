-- lua_patch.scope: lazy
-- The top bar itself (docs/framework/top-bar.md): its entries, layout, drawing, input and shortcuts. 010_top_bar.lua
-- keeps what every menu needs (the input guard, the wrappers, the rules, the hand-off params) and installs this part
-- at its Init only in a menu that shows the bar (the title, or a menu whose layout has the vrfw_topbar_icon layer):
-- the other menus never load these 50 KB (docs/plans/lua-patch-lazy-load.md §2.7).
VRFW.top_bar_ui = VRFW.top_bar_ui or {}

--- Internal: Installs the top bar's own code in this VM with the shared state `S` of 010_top_bar.lua; answers its
--- functions (DeferPoll, Layout, LoadAtlases, LoadEntries, Poll, WrapFocus, WrapStep).
function VRFW.top_bar_ui.install(S)
  local TB, C, K, TT, Log, P, Clear, Take, Crc, HostFn, ResolveMenu, NavIdle, StartedWait =
    S.TB, S.C, S.K, S.TT, S.Log, S.P, S.Clear, S.Take, S.Crc, S.HostFn, S.ResolveMenu, S.NavIdle, S.StartedWait
  local L_ICON, L_PLATE, L_BACK, L_DPLATE, L_DICON, HEADER, NODE_POS, NODE_QUAD, Q, BLOCK_MENUS =
    S.L_ICON, S.L_PLATE, S.L_BACK, S.L_DPLATE, S.L_DICON, S.HEADER, S.NODE_POS, S.NODE_QUAD, S.Q, S.BLOCK_MENUS

  -- `active_only` hosts: the menu's own Lua wants it active (its last MENU_ACTIVE for itself, kept by the input guard;
  local function OwnActive()
    if not TB.host.active_only then return true end
    local gd = VRFW.top_bar.guard
    return gd == nil or gd.wish ~= false
  end

  local function OpenYields()
    for _, m in ipairs(TB.host.open_yield or {}) do
      if funcLuaMenuCommand(C.EXISTS, m) == true then return true end
    end
    return false
  end

  local function SessionOpen()
    local open, _, _, _, _, _, swapped = VRFW.host.command(C.SESSION)
    return open == true, open == true and swapped == true
  end

  local function ReadEntry(i)
    local key, text, icon, kind, value, _owner, _vid, menus, steps, group, aspect,
      _ord, _pon, _poff, _fl, _pl, _it, _lk, _lt, _gt, dmenu, dvs, dmode, direct =
      funcLuaCommand(VRFW.commands.VRFW_MENU_ENTRY, "top_bar", i)
    if key == nil then return nil end
    -- an entry whose id names a mode switched off ([modes] of a mod's config, CMND_VRFW_MODE_ENABLED) is left out
    local id = tostring(key):match("([^%.]+)$")
    local okm, known, mode_on = pcall(funcLuaCommand, VRFW.commands.VRFW_MODE_ENABLED, id)
    if okm and known == true and mode_on == false then return nil end
    -- a shortcut into a mode the framework blocks (online guard) is left out
    if kind == "title" then
      local okb, blocked = pcall(funcLuaCommand, VRFW.commands.VRFW_BLOCKED, value)
      if okb and blocked == true then return nil end
    end
    local e = {key = key, kind = kind, value = value, menus = {}, steps = tostring(steps or ""),
               group = tostring(group or ""), aspect = (type(aspect) == "number" and aspect > 0) and aspect or 1}
    if direct == true and kind == "title" then
      e.direct = {menu = (type(dmenu) == "number" and dmenu ~= 0) and dmenu or 0, vs = dvs == true,
                  mode = (type(dmode) == "number" and dmode >= 0) and dmode or 0}
    end
    local tex, spr = tostring(icon or ""):match("^(.*):([^:]+)$")
    if tex ~= nil then
      e.tex, e.tex_crc, e.spr = tex, CRC32(tex), CRC32(spr)
    end
    for m in tostring(menus or ""):gmatch("[^,%s]+") do e.menus[#e.menus + 1] = Crc(m) end
    if text ~= nil and text ~= "" then
      local okt, t = pcall(funcLuaCommand, VRFW.commands.VRFW_TEXT_GET, text)
      e.label = (okt and type(t) == "string" and t ~= "") and t or nil
    end
    return e
  end

  local function LoadEntries()
    local out = {}
    local ok, n = pcall(funcLuaCommand, VRFW.commands.VRFW_MENU_ENTRY_COUNT, "top_bar")
    if not ok or type(n) ~= "number" then return out end
    local bar, rows, groups = {}, {}, {}
    for i = 1, n do
      local e = ReadEntry(i)
      if e ~= nil and e.group ~= "" then
        rows[e.group] = rows[e.group] or {}
        table.insert(rows[e.group], e)
      elseif e ~= nil and e.kind == "group" then
        if groups[e.value] == nil then
          groups[e.value] = e
          bar[#bar + 1] = e
        else
          Log("group", e.value, "declared again by", e.key, ": the first,", groups[e.value].key, ", is kept")
        end
      elseif e ~= nil then
        bar[#bar + 1] = e
      end
    end
    local want = rawget(VRFW, "top_bar_order")
    if type(want) == "table" then
      local rank = {}
      for i, k in ipairs(want) do if rank[k] == nil then rank[k] = i end end
      local pos = {}
      for i, e in ipairs(bar) do pos[e] = i end
      table.sort(bar, function(a, b)
        local ra, rb = rank[a.key] or (1000 + pos[a]), rank[b.key] or (1000 + pos[b])
        return ra < rb
      end)
    end
    for g, list in pairs(rows) do
      if groups[g] == nil then Log("group", g, "not declared: its", #list, "entries are left out") end
    end
    TB.own_n = 0
    for _, a in ipairs(TB.own or {}) do
      local tex, spr = tostring(a.icon or ""):match("^(.*):([^:]+)$")
      if tex ~= nil and type(a.run) == "function" and #out < TB.MAX then
        out[#out + 1] = {key = "screen." .. tostring(a.key), kind = "screen", run = a.run, own = true, menus = {},
                         steps = "", group = "", tex = tex, tex_crc = CRC32(tex), spr = CRC32(spr),
                         aspect = (type(a.aspect) == "number" and a.aspect > 0) and a.aspect or 1}
        TB.own_n = TB.own_n + 1
      else
        Log("screen action", tostring(a.key), "left out (needs icon \"<atlas>:<sprite>\" and run, within", TB.MAX, "icons)")
      end
    end
    for _, e in ipairs(bar) do
      if e.kind == "group" then
        local list = rows[e.value] or {}
        e.items = {}
        for k = 1, math.min(#list, TB.DROP_MAX) do e.items[k] = list[k] end
        if #list > TB.DROP_MAX then Log("group", e.value, ":", #list, "entries, the first", TB.DROP_MAX, "are shown") end
        if #e.items == 0 then
          Log("group", e.value, "left out: no entry")
        elseif not TB.has_drop then
          Log("group", e.value, "left out: this menu has no dropdown layers (vrfw_topbar_drop_icon)")
        else
          out[#out + 1] = e
        end
      else
        out[#out + 1] = e
      end
      if #out >= TB.MAX then break end
    end
    return out
  end

  -- every atlas the row and its dropdowns use (crc32 of the path -> the path)
  local function Atlases()
    local t = {}
    for _, e in ipairs(TB.entries) do
      if e.tex_crc ~= nil then t[e.tex_crc] = e.tex end
      for _, it in ipairs(e.items or {}) do
        if it.tex_crc ~= nil then t[it.tex_crc] = it.tex end
      end
    end
    return t
  end

  -- the shortcuts from the right edge leftwards; the screen's own actions (the first own_n entries) centred on the screen
  local function Layout()
    local n, own = #TB.entries, TB.own_n or 0
    local x = TB.right or TB.RIGHT
    local cell = TB.SIZE * TB.CELL_K
    TB.xs, TB.ws = {}, {}
    for i = n, own + 1, -1 do
      TB.ws[i], TB.xs[i] = cell, x - cell / 2
      x = x - cell - TB.GAP
    end
    local left = TB.SCREEN_W / 2 - (own * cell + (own - 1) * TB.GAP) / 2
    for i = 1, own do
      TB.ws[i], TB.xs[i] = cell, left + cell / 2 + (i - 1) * (cell + TB.GAP)
    end
  end

  local function X(i)  -- centre x of icon i (1-based)
    if TB.xs[i] == nil then Layout() end
    return TB.xs[i] or (TB.right or TB.RIGHT)
  end

  local function W(i)  -- width of icon i's cell (the same for every shortcut)
    if TB.ws[i] == nil then Layout() end
    return TB.ws[i] or TB.SIZE * TB.CELL_K
  end

  local function IconSize(i)
    local asp = TB.entries[i] and TB.entries[i].aspect or 1
    local w = math.min(TB.SIZE * asp, W(i))
    return w, w / asp
  end

  local function DropGroup()
    local g = TB.sel ~= nil and TB.entries[TB.sel] or nil
    if g == nil or g.kind ~= "group" or TB.dshut then return nil end
    return g
  end

  local function DropBox(gi)
    local g = TB.entries[gi]
    local count = #g.items
    local cell = TB.DROP_CELL
    for _, it in ipairs(g.items) do cell = math.max(cell, math.ceil(TB.DROP_ICON * (it.aspect or 1)) + 16) end
    local w = count * cell + 2 * TB.DROP_PAD
    local h = TB.DROP_H + 2 * TB.DROP_PAD
    local left = X(gi) - w / 2
    left = math.min(left, TB.SCREEN_W - TB.SCREEN_MARGIN - w)
    left = math.max(TB.SCREEN_MARGIN, left)
    local top = TB.Y + TB.PLATE / 2 + TB.DROP_GAP
    return left, top, w, h, cell
  end

  -- centre x of the dropdown's icon k (1-based) in a box of DropBox
  local function DropCellX(left, cell, k)
    return left + TB.DROP_PAD + (k - 0.5) * cell
  end

  -- the dropdown icon under the pointer (0 = on the open dropdown but on no icon, nil = not on it).
  local function DropPointed(mx, my)
    local g = DropGroup()
    if g == nil or type(mx) ~= "number" or type(my) ~= "number" then return nil end
    local left, top, w, h, cell = DropBox(TB.sel)
    -- from the bar's bottom edge (the gap under the icon belongs to the dropdown) to the panel's bottom
    if mx < left or mx > left + w or my < TB.Y + TB.PLATE / 2 - 2 or my > top + h then return nil end
    if my < top + TB.DROP_PAD or my > top + h - TB.DROP_PAD then return 0 end
    local k = math.floor((mx - left - TB.DROP_PAD) / cell) + 1
    if k >= 1 and k <= #g.items then return k end
    return 0
  end

  local function Quad(layer, idx, tex, spr, x, y, s, on, h)
    if not on or tex == nil then
      funcLuaMenuCommand(C.VISIBLE, layer, idx, false)
      funcLuaMenuCommand(C.POS, layer, -4000, 4000, 0, idx)
      return
    end
    funcLuaMenuCommand(C.VISIBLE, layer, idx, true)
    funcLuaMenuCommand(C.SCALE, layer, s / Q, (h or s) / Q, 1, idx)
    funcLuaMenuCommand(C.SPRITE, layer, tex, spr, NODE_QUAD, 0, idx)
    funcLuaMenuCommand(C.POS, layer, x, -y, 0, idx)
  end

  local function HideDropLabels()
    local label_fn = VRFW.top_bar_drop_label
    if type(label_fn) ~= "function" then return end
    for k = 1, TB.DROP_MAX do pcall(label_fn, TB.menu, k, nil, 0, 0, false, false) end
  end

  local function DrawDrop(show)
    if not TB.has_drop then return end
    local g = show and DropGroup() or nil
    if g == nil then
      if TB.drop_drawn then
        Quad(L_DPLATE, 0, nil, nil, 0, 0, 0, false)
        Quad(L_DPLATE, 1, nil, nil, 0, 0, 0, false)
        for k = 1, TB.DROP_MAX do Quad(L_DICON, k - 1, nil, nil, 0, 0, 0, false) end
        HideDropLabels()
        TB.drop_drawn = false
      end
      return
    end
    if not TB.drop_drawn then HideDropLabels() end
    --- Internal: true when the drop-down layers are drawn.
    TB.drop_drawn = true
    local left, top, w, h, cell = DropBox(TB.sel)
    local middle_y = top + h / 2
    Quad(L_DPLATE, 0, TB.plate_tex, CRC32("vrfw_tb_back"), left + w / 2, middle_y, w, TB.plate_tex ~= nil, h)
    if TB.dsel ~= nil and TB.plate_tex ~= nil then
      Quad(L_DPLATE, 1, TB.plate_tex, CRC32("vrfw_tb_hover"), DropCellX(left, cell, TB.dsel), middle_y, cell - 4, true,
        TB.DROP_H - 4)
    else
      Quad(L_DPLATE, 1, nil, nil, 0, 0, 0, false)
    end
    for k = 1, TB.DROP_MAX do
      local it = g.items[k]
      if it ~= nil then
        local icon_h = TB.DROP_ICON * ((TB.dsel == k) and TB.HOVER_SCALE or 1)
        Quad(L_DICON, k - 1, it.tex_crc, it.spr, DropCellX(left, cell, k), middle_y, icon_h * (it.aspect or 1),
          it.tex ~= nil, icon_h)
        local grey = (TB.block or it.cur) and 0.55 or 1
        VRFW.screen_kit.tint(L_DICON, k - 1, grey, grey, grey)
      else
        Quad(L_DICON, k - 1, nil, nil, 0, 0, 0, false)
      end
    end
  end

  local function BadgeSig()
    local bs = VRFW.top_bar_badges
    if type(bs) ~= "table" then return "" end
    local t = {}
    for k, b in pairs(bs) do
      if type(b) == "table" then t[#t + 1] = tostring(k) .. "=" .. tostring(b.tex) .. ":" .. tostring(b.sprite) end
    end
    table.sort(t)
    return table.concat(t, ",")
  end

  -- the bar's layers to their TB.PRIO draw priority (every instance, children included), once per showing
  local function Raise()
    --- Internal: true once the top-bar layers are raised to their draw priority.
    TB.raised = true
    local n = 0
    for name, prio in pairs(TB.PRIO) do
      local layer = CRC32(name)
      local ok, cnt = pcall(funcLuaMenuCommand, C.LAYER_NUM, layer)
      if ok and type(cnt) == "number" then
        for idx = 0, cnt - 1 do
          if pcall(funcLuaMenuCommand, C.DRAW_PRIO, layer, idx, prio, true) then n = n + 1 end
        end
      end
    end
    if TB.DEBUG then Log("dbg draw priorities set on", n, "instances") end
  end

  -- Steps between a Draw's position writes and the first screen place read that shows them (IconPlace).
  local GPOS_LAG = 2

  local function Draw()
    --- Internal: true when a bar instance opened since the last Draw (drawn once at the next Step).
    TB.draw_due = false
    --- Internal: the icons' screen places read since this Draw (IconPlace), kept from Step places_from on.
    TB.icon_places, TB.places_from = {}, TB.frame + GPOS_LAG
    --- Internal: signature of the badges drawn last.
    TB.badge_sig = BadgeSig()
    local show = TB.shown and TB.tex_ready and not TB.fading
    if show and not TB.raised then Raise() end
    local n, own = #TB.entries, TB.own_n or 0
    local first = own + 1   -- the first shortcut (the screen's own actions come before it)
    -- the glass strip under icons a .. b (instance k of the back layer)
    local function Strip(k, a, b, on)
      local l, r = X(a) - W(a) / 2, X(b) + W(b) / 2
      local w = (r - l) + (TB.PLATE - TB.SIZE * TB.CELL_K) + 16
      Quad(L_BACK, k, TB.plate_tex, CRC32("vrfw_tb_back"), (l + r) / 2, TB.Y, w, on, TB.PLATE + 12)
    end
    if TB.has_back and n >= first then
      Strip(0, first, n, show and TB.back_on)
    end
    if TB.host.open then
      local hint = show and n > 0 and not TB.nav and not TB.open_off
      local hf = VRFW.top_bar_hint
      if type(hf) == "function" then
        local hx = n >= first and X(first) - W(first) / 2 or (own > 0 and X(1) - W(1) / 2 or TB.RIGHT)
        local okh, err = pcall(hf, TB.menu, hx - TB.GAP - 17, TB.Y, hint)
        if not okh then Log("hint error", tostring(err)) end
      end
    end
    for i = 1, TB.MAX do
      local e = TB.entries[i]
      local on = show and e ~= nil and e.tex ~= nil
      local idx = i - 1
      if on then
        local sel, cur = TB.sel == i, TB.cur[i] == true
        local sc = sel and TB.HOVER_SCALE or 1
        local iw, ih = IconSize(i)
        Quad(L_ICON, idx, e.tex_crc, e.spr, X(i), TB.Y, iw * sc, true, ih * sc)
        local g = (TB.block and not cur) and 0.55 or 1
        VRFW.screen_kit.tint(L_ICON, idx, g, g, g)
        local plate = sel and "vrfw_tb_hover" or (cur and "vrfw_tb_current" or nil)
        if plate ~= nil and TB.plate_tex ~= nil then
          Quad(L_PLATE, idx, TB.plate_tex, CRC32(plate), X(i), TB.Y, W(i) + TB.PLATE - TB.SIZE * TB.CELL_K, true, TB.PLATE)
        else
          Quad(L_PLATE, idx, nil, nil, 0, 0, 0, false)
        end
      else
        Quad(L_ICON, idx, nil, nil, 0, 0, 0, false)
        Quad(L_PLATE, idx, nil, nil, 0, 0, 0, false)
      end
    end
    local badge = nil
    local bs = VRFW.top_bar_badges
    if show and type(bs) == "table" then
      for i = 1, math.min(n, TB.MAX) do
        local b = bs[TB.entries[i].key]
        if type(b) == "table" and type(b.tex) == "string" and type(b.sprite) == "string" then
          badge = i
          Quad(L_PLATE, TB.MAX, CRC32(b.tex), CRC32(b.sprite), X(i) + W(i) / 2 - 2, TB.Y - TB.SIZE / 2 + 4, 18, true)
          break
        end
      end
    end
    if badge == nil then Quad(L_PLATE, TB.MAX, nil, nil, 0, 0, 0, false) end
    DrawDrop(show)
  end

  -- the game is in a state where leaving for the title is safe
  local function Blocked()
    if funcLuaCommand(C.MSG_BUSY) == true then return "message window" end
    if funcLuaCommand(C.IS_FADE) == true then return "fade" end
    -- a save still being written refuses only a host with its own way out; every other press waits for it itself (CoverScreen)
    if HostFn(TB.host.leave) ~= nil and funcLuaCommand(C.SAVE_WORKING) == true then return "saving" end
    if VRFW.param.has(K.BUSY) then return "a shortcut is in flight" end
    local _, swapped = SessionOpen()
    if swapped then
      if not (TB.host.session and HostFn(TB.host.leave) ~= nil) then
        return "overlay session (leave from its own menu)"
      end
    else
      local ok, act = pcall(funcLuaCommand, C.SLOT_ACTIVE)
      if ok and type(act) == "number" and act > 0 then
        local okr, res = pcall(funcLuaCommand, C.SLOT_RESERVED, act)
        if okr and res == true then return "reserved slot " .. act .. " (no session)" end
      end
    end
    for _, m in ipairs(BLOCK_MENUS) do
      if funcLuaMenuCommand(C.EXISTS, m) == true then return "window menu" end
    end
    return nil
  end

  -- A top-bar texture came in: once every one is in, the bar is ready to show (the next Refresh draws it).
  local function TextureIn(path)
    if not TB.tex_out[path] then return end
    TB.tex_out[path] = nil
    if next(TB.tex_out) ~= nil then return end
    TB.tex_ready = true
    if TB.DEBUG then Log("dbg textures in") end
  end

  -- Asks for the icon atlases and the plates atlas; the bar shows once they are all in.
  local function LoadAtlases()
    local paths = {}
    for _, path in pairs(Atlases()) do paths[path] = true end
    if TB.plates_atlas ~= nil then paths[TB.plates_atlas] = true end
    TB.tex_out, TB.tex_ready, TB.tex_drawn = {}, false, false
    for path in pairs(paths) do
      if not VRFW.paint.texture_in(path) then TB.tex_out[path] = true end
    end
    if next(TB.tex_out) == nil then
      TB.tex_ready = true
      return
    end
    for path in pairs(TB.tex_out) do
      VRFW.paint.texture(path, "VRFW.top_bar", TextureIn)
    end
  end

  local function DebugDump(tag)
    for i = 1, #TB.entries do
      local e = TB.entries[i]
      local ok, gx, gy = pcall(funcLuaMenuCommand, C.GPOS, L_ICON, i - 1)
      Log("dbg", tag, i, e.key, "idx", i - 1, "pos", X(i), -TB.Y, "visible", TB.shown and TB.tex_ready and e.tex ~= nil,
        "gpos", ok and tostring(gx) or "err", ok and tostring(gy) or "")
    end
  end

  local function Select(i, sound)
    if i == TB.sel then return end
    TB.sel, TB.dsel, TB.dshut = i, nil, false
    --- Internal: the wait after which a selection made without the pointer goes (nil = not started).
    TB.sel_wait = nil
    if i ~= nil and sound then funcLuaCommand(C.SE, C.SE_MOVE) end
    Draw()
  end

  local function FocusPos(layer, idx)
    if layer == nil then return nil, nil end
    local gx, gy = VRFW.host.menu_command(C.GPOS, layer, idx or 0)
    if type(gx) == "number" and type(gy) == "number" then return gx, gy end
    return nil, nil
  end

  local function NavEnter(why)
    local pick = nil
    for i = 1, #TB.entries do
      if TB.cur[i] then pick = i end
    end
    local fx = FocusPos(TB.flayer, TB.fidx)
    if pick == nil then
      pick = #TB.entries
      if fx ~= nil then
        local best = nil
        for i = 1, #TB.entries do
          local d = math.abs(X(i) - fx)
          if best == nil or d < best then best, pick = d, i end
        end
      end
    end
    TB.nav, TB.mouse, TB.release, TB.nav_idle, TB.open_wait, TB.open_long = true, false, nil, nil, nil, false
    --- Internal: focus layer and index the navigation started from.
    TB.nav_from = {layer = TB.flayer, idx = TB.fidx}
    VRFW.top_bar.guard.beat(true)
    --- Internal: index of the selected top-bar icon, or nil.
    TB.sel = nil
    Select(pick, true)
    Log("nav enter", why, "icon", pick, "from", tostring(TB.flayer), tostring(TB.fidx), "x", tostring(fx))
  end

  local function NavLeave(key, why)
    TB.nav, TB.dsel = false, nil
    --- Internal: key code of the button held on leaving the top bar, or 0.
    TB.release = key or 0
    Select(nil, false)
    Log("nav leave", why)
  end

  -- The devices' answers (the game pad's held buttons, the Windows keys) are kept until the input news moves: the
  -- loader tells a change of both (input_news.rs watches the keys asked here and the pad), so a quiet frame asks nothing.
  -- The bar's keys come from the devices too where the menu controls may not answer: a standalone row (over a route
  -- board or a free walk) and a root menu over a menu scene's map (its field state runs under the menu: the «Game
  -- modes» hub, owner 2026-12-08). Logged once per VM.
  local function DevicesRead()
    local why = nil
    if TB.host.standalone ~= nil then
      why = "a standalone row"
    elseif VRFW.menu_scene.root_menu_up() then
      why = "a root menu over a menu scene"
    end
    if why ~= nil and not TB.dev_logged then
      TB.dev_logged = true
      Log("keys and the left button read from the devices too:", why)
    end
    return why ~= nil
  end

  local function DevHeld(cmd)
    if not DevicesRead() and not (TB.open_raw and cmd == C.OPEN) then return false end
    local d = C.DEV[cmd]
    if d == nil then return false end
    local lib = VRFW.input_news
    local news = lib ~= nil and lib.keys_version() or nil
    if news == nil or news ~= TB.dev_news or TB.dev_held == nil then
      TB.dev_news, TB.dev_held = news, {}
      local ok, held = pcall(funcLuaCommand, C.PAD)
      TB.pad = (ok and type(held) == "number" and held >= 0) and held or 0
    end
    local known = TB.dev_held[cmd]
    if known ~= nil then return known end
    local on = d.pad ~= nil and math.floor(TB.pad / d.pad) % 2 == 1
    for _, vk in ipairs(d.vk or {}) do
      if on then break end
      local ok, v = pcall(funcLuaCommand, C.VKEY, vk)
      on = ok and v == true
    end
    TB.dev_held[cmd] = on
    return on
  end

  local function Held(cmd, analog)
    -- the menu controls' answers follow the input news (VRFW.input_news.down): a host whose devices are read every frame
    -- (standalone row, raw open key) asks them only after input news too (owner log 2026-12-05: ~175,000 a run, then
    -- 38,720 raw key reads of a standalone row)
    local news = VRFW.input_news
    if news.down(cmd, C.MENU_CTRL) == true then return true end
    if analog and news.down(cmd, C.ANALOG_CTRL) == true then return true end
    if DevHeld(cmd) then
      if TB.DEBUG and not TB.dbg_dev then
        TB.dbg_dev = true
        Log("dbg device input", cmd, "(MENU_CTRL silent in this menu)")
      end
      return true
    end
    return false
  end

  -- Input news (VRFW.input_news): true when the keys and the pointer must be read this frame. A frame with no news
  -- reads nothing: the answers of the last read stand (each key read every frame was 13-15 input commands a frame of
  -- every menu with the bar). A host whose keys come from the devices themselves (a standalone row, the open key read
  -- raw) follows the same news: the loader also tells a change of the Windows keys asked and of the game pad.
  local function Fresh()
    if TB.fresh_frame == TB.frame then return TB.fresh end
    TB.fresh_frame = TB.frame
    local lib = VRFW.input_news
    local news = lib ~= nil and lib.version() or nil
    TB.fresh = news == nil or news ~= TB.news
    TB.news = news
    return TB.fresh
  end

  -- Key news (VRFW.input_news.keys_version): true when the keys must be read this frame. A pointer move alone is news
  -- for the pointer (Fresh) but changes no key: the keys of the last read stand (owner log 2026-12-11: 13 input
  -- commands a frame of every menu with the bar while the mouse moved).
  local function KeysFresh()
    if TB.keys_fresh_frame == TB.frame then return TB.keys_fresh end
    TB.keys_fresh_frame = TB.frame
    local lib = VRFW.input_news
    local news = lib ~= nil and lib.keys_version() or nil
    TB.keys_fresh = news == nil or news ~= TB.keys_news
    TB.keys_news = news
    return TB.keys_fresh
  end

  local function NavRelease()
    if TB.release == nil then return end
    --- Internal: frames the leave key has been held.
    TB.release_t = (TB.release_t or 0) + 1
    if KeysFresh() or TB.release_held == nil then TB.release_held = TB.release ~= 0 and Held(TB.release, true) end
    if TB.release ~= 0 and TB.release_t < 120 and TB.release_held then
      return
    end
    TB.release_held = nil
    TB.release, TB.release_t = nil, 0
    if TB.co == nil then
      VRFW.top_bar.guard.beat(false)   -- every guard gives its menu back the state it wants
      Log("nav menu active again")
    end
  end

  local function UndoWrap(old)
    --- Internal: true while the top bar itself moves the game focus.
    TB.self_focus = true
    pcall(funcLuaMenuCommand, C.FOCUS_SET, TB.flayer, TB.fidx, false)
    pcall(funcLuaMenuCommand, C.FOCUS_SET, old.layer, old.idx, true)
    if type(OnChangeFocus) == "function" then pcall(OnChangeFocus, old.layer, old.idx) end
    TB.self_focus = false
    TB.flayer, TB.fidx = old.layer, old.idx
  end

  -- While the header hides the rank plate, a script's show of it is turned into a hide (it was hidden again every
  -- frame before); installed once, at the first hide (only a bar host with a rank plate gets the command hook).
  local function RankHook()
    if TB.rank_hooked then return end
    TB.rank_hooked = true
    VRFW.host.hook_command(C.VISIBLE, function(nxt, id, layer, idx, on, ...)
      if on == true and TB.rank_hide and TB.rank ~= nil and layer == TB.rank.plate and (idx == nil or idx == 0) then
        TB.rank_was = true                       -- what the menu wants once the hide ends
        return nxt(id, layer, idx, false, ...)
      end
      return nxt(id, layer, idx, on, ...)
    end, "VRFW.top_bar.rank_plate", {menu = true})
  end

  -- Refresh asks the game what the bar shows (header open, menus, fade, blocks, rank plate): only when something can
  -- have changed it (owner rule 2026-11-29: no call loops), at most every CHECK_EVERY frames: a layer change of this
  -- menu (VRFW.host.layers.version), a menu opening or closing (VRFW.menu.presence.version, which also runs over the
  -- settle frames after it), VRFW.top_bar.changed() (hide, a gate owner, textures in), and while a passing state holds
  -- (a fade, a block, the textures or the menu not ready yet).
  local function RefreshDue()
    local lv, pv = VRFW.host.layers.version(), VRFW.menu.presence.version()
    local moved = lv == nil or pv == nil or lv ~= TB.key_layers or pv ~= TB.key_menus
    TB.key_layers, TB.key_menus = lv, pv
    local passing = TB.fading or TB.block or not TB.tex_ready or not TB.menu_ok
    local due = TB.refresh_due or moved or passing
    TB.refresh_due = false
    return due
  end

  local function Refresh()
    ResolveMenu()
    local raw = nil
    if TB.menu ~= nil then raw = funcLuaCommand(C.IS_OPEN, TB.menu, HEADER) end
    local open = raw ~= nil and raw ~= false and raw ~= 0
    if TB.DEBUG and raw ~= TB.dbg_open then
      TB.dbg_open = raw
      Log("dbg header open (raw)", tostring(raw), "menu", TB.menu, "header", HEADER)
    end
    local back = false
    if not open and TB.host.standalone ~= nil and TB.menu ~= nil then
      local r = funcLuaCommand(C.IS_OPEN, TB.menu, TB.host.standalone)
      open = r ~= nil and r ~= false and r ~= 0
      back = open
    end
    if open and not OwnActive() then open = false end
    if open and VRFW.param.has(K.HIDE) then open = false end
    if open and TB.host.gate ~= nil then
      local gf = HostFn(TB.host.gate)
      local okg, g = false, nil
      if gf ~= nil then okg, g = pcall(gf) end
      open = okg and g == true
    end
    if back ~= TB.back_on then
      TB.back_on = back
      TB.dbg_gpos = false
    end
    local function IsCur(e)
      for _, m in ipairs(e.menus) do
        if m == TB.menu or m == TB.self_crc or funcLuaMenuCommand(C.EXISTS, m) == true then return true end
      end
      return false
    end
    local cur, rows_changed = {}, false
    for i, e in ipairs(TB.entries) do
      if IsCur(e) then cur[i] = true end
      for _, it in ipairs(e.items or {}) do
        local c = IsCur(it)
        if c ~= (it.cur == true) then rows_changed = true end
        it.cur = c
        if c then cur[i] = true end
      end
    end
    local block = Blocked() ~= nil
    local open_off = TB.host.open == true and OpenYields()
    if open_off ~= (TB.open_off == true) then
      TB.open_off = open_off
      Log("open button", open_off and "left to the menu on top (open_yield)" or "enters the bar again")
    end
    local right = TB.RIGHT
    local rank = false
    local RK = TB.rank or {}
    if open and RK.plate then
      local r = funcLuaCommand(C.IS_OPEN, TB.menu, RK.plate)
      rank = r ~= nil and r ~= false and r ~= 0
    end
    local hide = false
    if rank then
      local hf = VRFW.top_bar_rank_hide
      if type(hf) == "function" then
        local okh, h = pcall(hf, TB.menu)
        hide = okh and h == true
      end
    end
    if hide ~= (TB.rank_hide == true) then
      TB.rank_hide = hide
      if hide then
        -- the plate's own visibility (the menu may hide it itself), given back when the hide ends
        local okv, v = pcall(funcLuaMenuCommand, VRFW.commands.IS_LAYER_VISIBLE, RK.plate, 0)
        TB.rank_was = not okv or v ~= false
        pcall(RankHook)
        pcall(funcLuaMenuCommand, C.VISIBLE, RK.plate, 0, false)   -- the menu's later shows are dropped (RankHook)
      elseif RK.plate and TB.rank_was ~= false then
        pcall(funcLuaMenuCommand, C.VISIBLE, RK.plate, 0, true)
      end
      Log("rank plate", hide and "hidden (the header shows something else there)" or "shown again")
    end
    if hide then rank = false end
    if rank and TB.host.rank_centre and RK.node and RK.centre_x then
      pcall(funcLuaMenuCommand, NODE_POS, HEADER, 0, RK.node, 0, RK.centre_x)
      if TB.DEBUG and not TB.rank_log then
        TB.rank_log = true
        local okp, gx, gy = pcall(funcLuaMenuCommand, C.GPOS, RK.plate, 0)
        Log("dbg rank plate centred, gpos", okp and tostring(gx) or "err", okp and tostring(gy) or "")
      end
    elseif rank and RK.avoid then
      right = RK.avoid
    end
    local moved = right ~= TB.right
    if moved then
      TB.right = right
      Layout()
      TB.dbg_gpos = false
      Log("row right edge", right, rank and "(rank plate at its retail place)" or "")
    end
    local was_ready, ready = TB.tex_drawn, TB.tex_ready
    TB.tex_drawn = ready
    local fading = open and funcLuaCommand(C.IS_FADE) == true
    local changed = open ~= TB.shown or block ~= TB.block or ready ~= was_ready or moved or open_off ~= (TB.open_drawn == true)
      or rows_changed or BadgeSig() ~= (TB.badge_sig or "") or fading ~= TB.fading
    --- Internal: true while the top bar is fading.
    TB.fading = fading
    --- Internal: true while the open icon is drawn off.
    TB.open_drawn = open_off
    for i = 1, #TB.entries do
      if (cur[i] == true) ~= (TB.cur[i] == true) then changed = true end
    end
    TB.cur, TB.block = cur, block
    if open ~= TB.shown then
      TB.shown = open
      TB.sel, TB.dsel = nil, nil
      if not open then TB.raised = false end   -- priorities applied again at the next showing
      if not open and TB.nav then NavLeave(0, "header closed") end
      Log(open and "shown" or "hidden", #TB.entries, "texture", TB.tex_ready and "ready" or "loading",
        "standalone", tostring(TB.back_on))
      TB.dbg_gpos = false
    end
    if changed then Draw() end
    if TB.DEBUG and TB.shown and TB.tex_ready and not TB.dbg_gpos then
      TB.dbg_gpos = true
      DebugDump("open")
    end
  end

  -- commands pressed this frame and not the last one (MENU_CTRL, arrows also from the analog table); the first read
  -- after the bar was hidden only takes the keys' state, so a key held while it showed up is no press
  -- (one table kept for the bar's life, no closure: the edges are read every frame while the bar shows)
  local edges, edges_primed = {}, false
  local function EdgeOne(cmd, analog)
    local now = Held(cmd, analog)
    local was = TB.prev[cmd]
    TB.prev[cmd] = now
    edges[cmd] = edges_primed and now and not was
  end
  local function Edges()
    if TB.prev ~= nil and not KeysFresh() then
      for cmd in pairs(edges) do edges[cmd] = false end   -- no key news: no key changed
      return edges
    end
    edges_primed = TB.prev ~= nil
    TB.prev = TB.prev or {}
    for _, c in ipairs(C.NAV) do EdgeOne(c, true) end
    EdgeOne(C.CLICK) EdgeOne(C.ENTER_CLICK) EdgeOne(C.ENTER) EdgeOne(C.CANCEL) EdgeOne(C.OPEN)
    return edges
  end

  -- The screen place of icon i (GET_MESH_GLOBAL_POSITION), kept from the first read after a Draw until the next Draw
  -- (only Draw moves the icons; the read lags a position write by GPOS_LAG Steps). Every pointer move asked it for every
  -- icon (owner log 2026-12-05: ~130,000 commands from 010_top_bar.lua Pointed).
  local function IconPlace(i)
    local places = TB.icon_places
    local kept = places ~= nil and places[i] or nil
    if kept ~= nil then return kept[1], kept[2] end
    local gx, gy = funcLuaMenuCommand(C.GPOS, L_ICON, i - 1)
    if places ~= nil and type(gx) == "number" and type(gy) == "number" and TB.frame >= TB.places_from then
      places[i] = {gx, gy}
    end
    return gx, gy
  end

  -- The icon under the pointer at (mx, my), the position the Step read this frame.
  local function Pointed(mx, my)
    if type(mx) ~= "number" or type(my) ~= "number" then return nil end
    local py = -my
    local half = TB.PLATE / 2
    for i = 1, #TB.entries do
      local gx, gy = IconPlace(i)
      local hw = (W(i) + TB.PLATE - TB.SIZE * TB.CELL_K) / 2
      if type(gx) == "number" and type(gy) == "number" and math.abs(mx - gx) <= hw and math.abs(py - gy) <= half then
        return i
      end
    end
    return nil
  end

  -- The cut to black before a reset: a save still being written ends first, with the menu on screen, so the black never waits for a write.
  local function CoverScreen()
    if VRFW.reset.wait_save() then Log("waited for the running save before the black") end
    VRFW.reset.fade(true)
    while not funcLuaCommand(C.FADE_DONE) do coroutine.yield() end
    while funcLuaCommand(C.BUSY) do coroutine.yield() end
  end

  local function ResetToTitle(save)
    -- the title reads the save file: the write ends first, with the menu still on screen
    if save then
      VRFW.reset.wait_save()
      VRFW.reset.save(true)
    end
    CoverScreen()
    funcLuaMenuCommand(VRFW.commands.NEXT_ROOT_MENU, 0)
    funcLuaCommand(VRFW.commands.SKIP_PRESS_START, true)
    funcLuaCommand(VRFW.commands.VS_MENU_STATE, false)
    funcLuaCommand(VRFW.commands.VS_MENU_STATE_2, false)
    Log("reset (the title takes over)")
    funcLuaCommand(C.GAME_RESET)
    for _ = 1, 900 do coroutine.yield() end
    Log("still here 900 frames after the reset: screen and input back")
    Clear(TT.go, TT.box, K.BUSY, K.TARGET, K.DEFER)
    VRFW.reset.fade(false)
    if TB.menu ~= nil then funcLuaMenuCommand(C.MENU_ACTIVE, TB.menu, true) end
  end

  local function ResetDirect(e, item)
    local d = e.direct
    CoverScreen()
    Log("reset straight into", d.vs and "the VS menu" or tostring(d.menu), "title mode", d.mode)
    -- the game kept in memory, the save started in the background, the next state, the reset (VRFW.reset, 004_reset.lua)
    local straight = VRFW.reset.straight({ menu = d.menu, vs = d.vs, title_mode = d.mode, bgm_stop = true, save = true,
      log = function(text) Log("direct:", text) end }) == "straight"
    if straight then
      P(K.DIRECT, CRC32(e.key))
      Log("direct: no title, the next state opens", tostring(e.key), "(InitState loads the kept slot first)")
    else
      P(TT.go, item)
    end
    for _ = 1, 900 do coroutine.yield() end
    Log("still here 900 frames after the reset: screen and input back")
    Clear(TT.go, TT.box, K.BUSY, K.TARGET, K.DEFER, K.DIRECT)
    VRFW.reset.fade(false)
    if TB.menu ~= nil then funcLuaMenuCommand(C.MENU_ACTIVE, TB.menu, true) end
  end

  -- The root menu the shortcut is pressed in (crc32): this menu when it is the scene's root, else the root of a shortcut
  -- that is up under it; a menu that stands for another one names it (VRFW.top_bar.origin). nil = none known.
  local function Origin()
    if TB.origin ~= nil then return TB.origin() end
    if VRFW.host.menu_command(VRFW.commands.IS_SCENE_ROOT) == true then return VRFW.ids.unsigned(TB.menu) end
    for _, e in ipairs(TB.entries) do
      for _, it in ipairs(e.items or {e}) do
        local root = it.direct ~= nil and (it.direct.vs and it.menus[1] or it.direct.menu) or 0
        if root ~= nil and root ~= 0 and funcLuaMenuCommand(C.EXISTS, root) == true then return VRFW.ids.unsigned(root) end
      end
    end
    return nil
  end

  local function GoCo(e, path)
    local from = Origin()
    VRFW.param.clear_u32(TB.FROM)
    P(K.BUSY, 1)
    funcLuaCommand(C.SE, C.SE_GO)
    funcLuaMenuCommand(C.MENU_ACTIVE, TB.menu, false)
    for _, k in ipairs(TT.clear) do P(k, nil) end
    Clear(TT.box, K.DEFER, K.STEP)
    P(K.TARGET, CRC32(e.key))
    local item = Crc(e.value)
    if e.kind == "focus" then
      item = TT.item
      P(TT.box, CRC32(e.value))
    end
    if path ~= "direct" then P(path == "session" and K.DEFER or TT.go, item) end
    Log("go", e.key, e.kind, e.value, "path", path, "steps", e.steps ~= "" and e.steps or "-")
    coroutine.yield()
    local leave = HostFn(TB.host.leave)
    if path == "leave" and leave ~= nil then
      -- the host's own exit (it resets to the title its own way)
      leave()
      for _ = 1, 900 do coroutine.yield() end
      Log("leave: still here 900 frames after", TB.host.leave)
      Clear(TT.go, TT.box, K.BUSY, K.TARGET)
      return
    elseif path == "session" and leave ~= nil then
      P(K.BUSY, nil)
      Log("session: the host leaves the session first; the title opens the target after it is closed")
      leave()
      return
    end
    -- the screen's own handlers (VRFW.top_bar.on_leaving) run once, the screen still open, before the mode ends
    for id, fn in pairs(TB.leaving) do
      local ok, err = pcall(fn, e.key)
      Log("leaving:", id, ok and "done" or ("error " .. tostring(err)))
    end
    -- a mode entered here (a mode's own screen) ends before the reset, so the next mode can be entered
    local mode = VRFW.mode ~= nil and VRFW.mode.drop ~= nil and VRFW.mode.drop() or nil
    if mode ~= nil then Log("mode", mode, "ended by the shortcut") end
    if mode == nil and from ~= nil then VRFW.param.set_u32(TB.FROM, from) end
    if path == "direct" then
      ResetDirect(e, item)
      return
    end
    ResetToTitle(not TB.unsaved_exit)
  end

  -- the screen's own action: refused only while a message window, a fade or a shortcut is up (it stays on the screen)
  local function ScreenBlocked()
    if funcLuaCommand(C.MSG_BUSY) == true then return "message window" end
    if funcLuaCommand(C.IS_FADE) == true then return "fade" end
    if VRFW.param.has(K.BUSY) then return "a shortcut is in flight" end
    return nil
  end

  local function GoEntry(e, cur)
    if e == nil then return end
    if e.kind == "screen" then
      local why = ScreenBlocked()
      if why ~= nil then
        Log("refused", e.key, why)
        funcLuaCommand(C.SE, C.SE_NO)
        return
      end
      if TB.nav then NavLeave(nil, "screen action") end
      TB.sel = nil
      Draw()
      Log("go", e.key, "the screen's own action")
      local ok, err = pcall(e.run, e)
      if not ok then Log("screen action error", e.key, tostring(err)) end
      return
    end
    local why = Blocked()
    if why == nil and cur then why = "current mode" end
    if why == nil and e.kind ~= "title" and e.kind ~= "focus" and e.kind ~= "lua" then why = "action " .. tostring(e.kind) end
    if why == nil and (e.kind == "title" or e.kind == "focus") and TT.go == nil then why = "no [top_bar_title] hand-off declared" end
    if why == nil and e.kind == "focus" and (TT.item == nil or TT.box == nil) then why = "no focus_item / focus_param in [top_bar_title]" end
    if why ~= nil then
      Log("refused", e.key, why)
      funcLuaCommand(C.SE, C.SE_NO)
      return
    end
    if TB.nav then TB.nav, TB.release = false, nil end
    -- the navigation ends here on every path (served in place, a lua entry, a shortcut): every guard gives its menu back
    VRFW.top_bar.guard.beat(false)
    TB.sel = nil
    if e.kind == "lua" then
      local f = HostFn(e.value)
      if type(f) == "function" then pcall(f, e) end
      return
    end
    local path = "reset"
    if HostFn(TB.host.leave) ~= nil then
      if not TB.host.session then
        path = "leave"
      elseif select(2, SessionOpen()) then
        path = "session"
      end
    elseif e.direct ~= nil and e.kind == "title" and TB.DIRECT == true and not TB.unsaved_exit then
      path = "direct"
    end
    --- Internal: index of the selected drop-down row, or nil.
    TB.dsel = nil
    --- Internal: coroutine running the chosen entry.
    TB.co = coroutine.create(GoCo)
    local ok, err = coroutine.resume(TB.co, e, path)
    if not ok then Log("error", err) TB.co = nil end
  end

  local function Go(i)
    local e = TB.entries[i]
    if e == nil or e.kind == "group" then return end   -- a group's icon only opens its dropdown
    GoEntry(e, TB.cur[i])
  end

  local function DropSelect(k, sound)
    if k == TB.dsel then return end
    TB.dsel = k
    if k ~= nil and sound then funcLuaCommand(C.SE, C.SE_MOVE) end
    Draw()
  end

  local function PollNav(E)
    if TB.nav then
      local g = TB.sel ~= nil and TB.entries[TB.sel] or nil
      local grp = g ~= nil and g.kind == "group"
      if TB.dsel ~= nil and grp then
        if E[C.LEFT] then
          if TB.dsel > 1 then DropSelect(TB.dsel - 1, true) end
        elseif E[C.RIGHT] then
          if TB.dsel < #g.items then DropSelect(TB.dsel + 1, true) end
        elseif E[C.UP] then
          TB.dshut = true
          DropSelect(nil)
          Log("nav drop closed (up)")
        elseif TB.host.open and E[C.OPEN] then
          NavLeave(C.OPEN, "open")
        elseif E[C.CANCEL] then
          funcLuaCommand(C.SE, C.SE_BACK)
          TB.dshut = true
          DropSelect(nil)
          Log("nav drop closed (back)")
        elseif E[C.ENTER] then
          local it = g.items[TB.dsel]
          if it ~= nil then GoEntry(it, it.cur) end
        end
        if TB.nav then
          TB.sel_wait = nil
          if E[C.UP] or E[C.DOWN] or E[C.LEFT] or E[C.RIGHT] then TB.nav_idle = nil end
          if NavIdle() then NavLeave(0, "idle") end
        end
        return true
      end
      if E[C.LEFT] then
        if TB.sel ~= nil and TB.sel > 1 then Select(TB.sel - 1, true) end
      elseif E[C.RIGHT] then
        if TB.sel ~= nil and TB.sel < #TB.entries then Select(TB.sel + 1, true) end
      elseif (E[C.DOWN] or E[C.ENTER]) and grp then
        TB.dshut = false                             -- DOWN (or A) on a group: into its dropdown, first icon
        DropSelect(1, true)
        Log("nav drop", g.value, "icon 1")
      elseif E[C.DOWN] then
        NavLeave(C.DOWN, "down")
      elseif TB.host.open and E[C.OPEN] then
        NavLeave(C.OPEN, "open")
      elseif E[C.CANCEL] then
        funcLuaCommand(C.SE, C.SE_BACK)
        NavLeave(C.CANCEL, "back")
      elseif E[C.ENTER] then
        if TB.sel ~= nil then Go(TB.sel) end
      end
      if TB.nav then
        TB.sel_wait = nil                            -- the bar focus does not fade, but 10 s without a key = back
        if E[C.LEFT] or E[C.RIGHT] then TB.nav_idle = nil end
        if NavIdle() then NavLeave(0, "idle") end
      end
      return true
    end
    local hold = TB.host.open_hold or 0
    if TB.host.open and hold > 0 then
      if TB.prev[C.OPEN] and TB.release == nil and TB.co == nil and not OpenYields() then
        TB.open_wait = TB.open_wait or StartedWait(hold)
        if not TB.open_long and TB.open_wait:over() then
          TB.open_long = true
          TB.up = nil
          NavEnter("open held " .. hold .. " frames")
          return true
        end
      elseif not TB.prev[C.OPEN] then
        TB.open_wait, TB.open_long = nil, false
      end
    elseif TB.host.open and E[C.OPEN] and TB.release == nil and TB.co == nil and not OpenYields() then
      TB.up = nil
      NavEnter("open")
      return true
    end
    local up = TB.up
    if up ~= nil then
      up.t = up.t + 1
      if TB.fev ~= up.fev then
        TB.up = nil
        local _, ny = FocusPos(TB.flayer, TB.fidx)
        if up.y ~= nil and ny ~= nil and ny < up.y - 8 then
          Log("nav up wrapped the menu's focus", tostring(up.layer), tostring(up.idx), "->", tostring(TB.flayer),
            tostring(TB.fidx), "y", up.y, "->", ny, ": undone")
          UndoWrap(up)
          NavEnter("wrap")
        end
      elseif up.t >= TB.NAV_WAIT then
        TB.up = nil
        NavEnter("top-most (focus did not move)")
      end
    elseif E[C.UP] and TB.host.dpad ~= false and TB.flayer ~= nil and TB.release == nil and not TB.mouse
        and TB.co == nil then
      local okf, act = pcall(funcLuaMenuCommand, VRFW.commands.IS_CTRL_FOCUS_ACTIVE, TB.flayer)
      if okf and act == true then
        local _, y = FocusPos(TB.flayer, TB.fidx)
        TB.up = {t = 0, fev = TB.fev, layer = TB.flayer, idx = TB.fidx, y = y}
      end
    end
    return false
  end

  local function Poll()
    if TB.nav or TB.release ~= nil then VRFW.top_bar.guard.beat(true) end
    if TB.co ~= nil then
      local ok, err = coroutine.resume(TB.co)
      if not ok then Log("error", err) end
      if not ok or coroutine.status(TB.co) == "dead" then TB.co = nil end
      return
    end
    --- Internal: frame counter of the top bar.
    TB.frame = TB.frame + 1
    if TB.DEBUG and TB.dbg_steps == 0 then
      TB.dbg_steps = 1
      Log("dbg step alive")
    end
    if TB.frame % TB.CHECK_EVERY == 0 and RefreshDue() then Refresh() end
    NavRelease()
    if not TB.shown or #TB.entries == 0 or not TB.tex_ready then
      TB.up = nil
      TB.prev = nil                              -- no key is read while the bar is hidden
      if TB.nav then NavLeave(0, "row hidden") end
      return
    end
    local E = Edges()
    local mx, my, moved = TB.px, TB.py, false
    if TB.px == nil or Fresh() then mx, my = VRFW.screen_space.pointer("center", 1, "top") end
    if type(mx) == "number" and type(my) == "number" and (TB.px == nil or Fresh()) then
      moved = funcLuaMenuCommand(C.MOVED) == true
      if not moved and TB.px ~= nil and (math.abs(mx - TB.px) > 1 or math.abs(my - TB.py) > 1) then
        moved = true
      end
      TB.px, TB.py = mx, my
    end
    local keys = E[C.UP] or E[C.DOWN] or E[C.LEFT] or E[C.RIGHT]
    if moved then
      if TB.DEBUG and not TB.dbg_ptr then
        TB.dbg_ptr = true
        local gx, gy = funcLuaMenuCommand(C.GPOS, L_ICON, 0)
        Log("dbg pointer", mx, my, "icon1 gpos", tostring(gx), tostring(gy))
      end
      if TB.nav then NavLeave(0, "pointer") end
      TB.up = nil
      TB.mouse = true
      local d = DropPointed(mx, my)
      if d ~= nil then
        TB.drop_out = nil
        DropSelect(d > 0 and d or nil, d > 0)
      else
        local k = Pointed(mx, my)
        if k ~= nil then
          TB.drop_out = nil
          Select(k, true)                    -- another icon: its own (or no) dropdown
          if k == TB.sel and TB.dsel ~= nil then DropSelect(nil) end
        elseif TB.sel ~= nil then
          if DropGroup() ~= nil then
            if TB.drop_out == nil then TB.drop_out = StartedWait(TB.DROP_GRACE) end
            if TB.dsel ~= nil then DropSelect(nil) end
          else
            Select(nil, false)
          end
        end
      end
    elseif keys and TB.mouse then
      TB.mouse = false                       -- the menu's arrows lead again: the pointer's highlight goes
      TB.drop_out = nil
      Select(nil, false)
    end
    if TB.drop_out ~= nil then
      if not TB.mouse or DropGroup() == nil then
        TB.drop_out = nil
      else
        if TB.drop_out:over() then
          TB.drop_out = nil
          Select(nil, false)
        end
      end
    end
    if E[C.CLICK] or (TB.mouse and E[C.ENTER_CLICK]) then
      local d = DropPointed(mx, my)
      if d ~= nil and d > 0 then
        local it = TB.entries[TB.sel].items[d]
        return GoEntry(it, it.cur)           -- an icon of the open dropdown
      elseif d == nil then
        local k = Pointed(mx, my)
        if k ~= nil then return Go(k) end
        if TB.mouse and DropGroup() ~= nil then
          TB.drop_out = nil
          Select(nil, false)
        end
      end
    end
    if not TB.nav and TB.mouse and E[C.CANCEL] and DropGroup() ~= nil then
      TB.drop_out = nil
      Select(nil, false)
    end
    if PollNav(E) then return end
    if Fresh() or TB.key_down == nil then TB.key_down = funcLuaCommand(C.CHECK_INPUT, C.MENU_CTRL, C.KEY) == true end
    if TB.key_down then
      if TB.hold_wait == nil then
        TB.hold_wait, TB.held_long = StartedWait(TB.HOLD), false
      end
      if not TB.held_long and TB.hold_wait:over() then
        TB.held_long = true
        if TB.sel ~= nil then return Go(TB.sel) end
        Select(1, true)
      end
    elseif TB.hold_wait ~= nil then
      if not TB.held_long then
        TB.mouse = false
        Select(TB.sel == nil and 1 or (TB.sel % #TB.entries) + 1, true)
      end
      TB.hold_wait = nil
    end
    if TB.sel ~= nil and not TB.mouse then
      TB.sel_wait = TB.sel_wait or StartedWait(TB.SEL_FRAMES)
      if TB.sel_wait:over() then Select(nil, false) end
    end
  end

  local function DeferPoll()
    if TB.co ~= nil then
      local ok, err = coroutine.resume(TB.co)
      if not ok then Log("error", err) end
      if not ok or coroutine.status(TB.co) == "dead" then TB.co = nil end
      return
    end
    TB.frame = TB.frame + 1
    if TB.frame % 10 ~= 0 or not VRFW.param.has(K.DEFER) then
      TB.defer_t = 0
      return
    end
    --- Internal: frames waited before the deferred start.
    TB.defer_t = TB.defer_t + 10
    local open = SessionOpen()
    local host = false
    for _, m in ipairs(TT.session) do
      if funcLuaMenuCommand(C.EXISTS, m) == true then host = true end
    end
    if open or host or TT.go == nil or funcLuaCommand(C.SAVE_WORKING) == true or funcLuaCommand(C.MSG_BUSY) == true then
      if TB.defer_t >= TB.DEFER_MAX then
        Log("deferred target dropped: still", open and "in the session" or (host and "under the session host" or "busy"),
          "after", TB.defer_t, "frames")
        Clear(K.DEFER, TT.box, K.TARGET)
      end
      return
    end
    local item = Take(K.DEFER)
    Log("deferred target", tostring(item), "after", TB.defer_t, "frames: session closed, reset into it")
    P(TT.go, item)
    TB.co = coroutine.create(function()
      coroutine.yield()
      ResetToTitle(false)                    -- the title saved on arrival; the session's sink is off again
    end)
    local ok, err = coroutine.resume(TB.co)
    if not ok then Log("error", err) TB.co = nil end
  end

  local function WrapFocus()
    -- A screen without one of these functions keeps it undefined (VRFW.host.wrap answers false).
    for _, name in ipairs({ "OnChangeFocus", "OnFocusLayerShift" }) do
      VRFW.host.wrap(name, function(game_focus)
        return function(a1, a2, ...)
          if not TB.self_focus then TB.fev, TB.flayer, TB.fidx = TB.fev + 1, a1, a2 end
          return game_focus(a1, a2, ...)
        end
      end, { id = "VRFW.top_bar.focus_" .. name })
    end
    local raw = funcLuaMenuCommand
    funcLuaMenuCommand = function(id, ...)
      if id == C.FOCUS_SET and not TB.self_focus and select("#", ...) >= 3 then
        local a1, a2, a3 = ...
        if a3 == true then TB.fev, TB.flayer, TB.fidx = TB.fev + 1, a1, a2 end
      end
      return raw(id, ...)
    end
  end

  local function WrapStep(poll)
    if TB.wrapped then return end
    --- Internal: true once the menu Step function is wrapped.
    TB.wrapped = true
    local function polled(...)
      if TB.on then
        local ok, err = pcall(poll)
        if not ok then Log("error", err) TB.on = false end
        if TB.on and TB.draw_due then pcall(Draw) end
      end
      return ...
    end
    local wrapped = VRFW.host.wrap("Step", function(game_step)
      return function(...)
        return polled(game_step(...))
      end
    end, { id = "VRFW.top_bar.step" })
    if not wrapped then
      -- A screen with no Step of its own gets one that only polls the bar.
      Step = function()
        return polled()
      end
    end
  end

  return {DeferPoll = DeferPoll, Layout = Layout, LoadAtlases = LoadAtlases, LoadEntries = LoadEntries, Poll = Poll, WrapFocus = WrapFocus, WrapStep = WrapStep}
end
