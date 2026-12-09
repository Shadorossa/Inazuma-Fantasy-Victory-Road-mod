-- lua_patch.scope: lazy
-- VRFW.team_warning: opens the team warning window (docs/framework/team-warning.md) over this menu: why the player's
-- team cannot play (title, rule lines, a count and a hint on the left) and his team's lineup drawn like the team dock
-- on the right, the players that break the rule marked. The contents go to the script side first
-- (Features/MenuEngine/Scripts/team_warning.lua) and the screen reads them back (Features/MenuEngine/Menus/team_warning).
-- Defines functions only: no engine call at load time.
if VRFW.team_warning == nil then
  local M = {}
  --- Advanced: Namespace of the team warning window: show(spec) opens it.
  VRFW.team_warning = M

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW team warning")
    logger(...)
  end

  local function shown(menu)
    local Cmd = VRFW.commands
    return VRFW.host.menu_command(Cmd.IS_EXIST_MENU_OBJECT, menu) == true
      or VRFW.host.command(Cmd.IS_OPENING_MENU_OBJECT, menu) == true
  end

  -- The opener's bottom bars under the window: hidden while it is up and shown again once it has closed, so one row of
  -- prompts shows in one place (docs/framework/footer-prompts.md §6.5). Hiding keeps the opener's own entries as they
  -- are: they cannot be read back, and some openers (the free match list) never write them from Lua.
  local function hide_bars(layers)
    local Cmd, bars = VRFW.commands, {}
    for _, layer in ipairs(layers) do
      if VRFW.host.menu_command(Cmd.IS_EXIST_LAYER, layer) == true then
        for idx = 0, (tonumber(VRFW.host.menu_command(Cmd.GET_CREATE_LAYER_NUM, layer)) or 0) - 1 do
          if VRFW.host.menu_command(Cmd.IS_LAYER_VISIBLE, layer, idx) == true then
            VRFW.host.menu_command(Cmd.SET_LAYER_VISIBLE, layer, idx, false)
            bars[#bars + 1] = {layer, idx}
          end
        end
      end
    end
    return bars
  end

  local function show_bars(bars)
    for _, b in ipairs(bars) do
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, b[1], b[2], true)
    end
  end

  -- The bars a window that did not wait hid, shown again by the first menu change after the window has gone.
  local pending = nil              -- {menu = the window, bars = {{layer, instance}}}
  local function restore_pending()
    if pending ~= nil and not shown(pending.menu) then
      show_bars(pending.bars)
      pending = nil
    end
  end

  -- The handles of `marks` as "%.0f" numbers joined by "," (handles reach past 2^31).
  local function Marks(marks)
    local out = {}
    for _, handle in ipairs(marks or {}) do
      if type(handle) == "number" and handle ~= 0 then
        out[#out + 1] = string.format("%.0f", VRFW.ids.unsigned(handle))
      end
    end
    return table.concat(out, ",")
  end

  -- The rule card (spec.card) as one text for the script side: "key\31value" fields joined by "\30"; a list's items
  -- joined by "\29", an item's parts by "\28". M.decode reads it back in the screen.
  local FIELD, KEY, ITEM, PART = "\30", "\31", "\29", "\28"

  local function number_text(h)
    return string.format("%.0f", VRFW.ids.unsigned(h))
  end

  --- Advanced: The rule card of a team warning spec (M.show's spec.card) as one text; "" for none.
  function M.encode(card)
    if type(card) ~= "table" then
      return ""
    end
    local fields = {}
    local function put(k, v)
      fields[#fields + 1] = k .. KEY .. tostring(v or "")
    end
    put("rule", card.rule)
    put("sub", card.sub)
    put("route", card.route)
    put("pass", card.pass or 0)
    put("total", card.total or 0)
    put("extra", table.concat(card.extra or {}, ITEM))
    local rows = {}
    for _, r in ipairs(card.rows or {}) do
      rows[#rows + 1] = table.concat({number_text(r.handle), r.name or "", r.value or ""}, PART)
    end
    put("rows", table.concat(rows, ITEM))
    local badges = {}
    for h, v in pairs(card.badges or {}) do
      badges[#badges + 1] = number_text(h) .. PART .. tostring(v)
    end
    put("badges", table.concat(badges, ITEM))
    local oks = {}
    for _, h in ipairs(card.oks or {}) do
      oks[#oks + 1] = number_text(h)
    end
    put("oks", table.concat(oks, ITEM))
    local ch = card.challenge
    if type(ch) == "table" then
      put("challenge", table.concat({tostring(ch.game or 0), tostring(ch.diff or ""), ch.beaten and "1" or "0",
        tostring(ch.tt or 0)}, PART))
    end
    return table.concat(fields, FIELD)
  end

  local function split(s, sep)
    local out = {}
    if s == nil or s == "" then
      return out
    end
    for part in (s .. sep):gmatch("(.-)" .. sep) do
      out[#out + 1] = part
    end
    return out
  end

  --- Advanced: The rule card of M.encode's text as a table: rule, sub, route, pass, total, extra = {line}, rows =
  --- {{handle, name, value}}, badges = {[handle] = text}, oks = {[handle] = true}, challenge = {game, diff, beaten, tt}
  --- (nil when the window explains no match challenge); nil for an empty text.
  function M.decode(text)
    if type(text) ~= "string" or text == "" then
      return nil
    end
    local f = {}
    for _, field in ipairs(split(text, FIELD)) do
      local k, v = field:match("^([^" .. KEY .. "]*)" .. KEY .. "(.*)$")
      if k ~= nil then
        f[k] = v
      end
    end
    local card = {rule = f.rule or "", sub = f.sub or "", route = f.route or "", pass = tonumber(f.pass) or 0,
      total = tonumber(f.total) or 0, extra = split(f.extra, ITEM), rows = {}, badges = {}, oks = {}}
    for _, row in ipairs(split(f.rows, ITEM)) do
      local p = split(row, PART)
      card.rows[#card.rows + 1] = {handle = tonumber(p[1]) or 0, name = p[2] or "", value = p[3] or ""}
    end
    for _, b in ipairs(split(f.badges, ITEM)) do
      local p = split(b, PART)
      if tonumber(p[1]) ~= nil then
        card.badges[tonumber(p[1])] = p[2] or ""
      end
    end
    for _, h in ipairs(split(f.oks, ITEM)) do
      if tonumber(h) ~= nil then
        card.oks[tonumber(h)] = true
      end
    end
    local ch = split(f.challenge, PART)
    if #ch >= 4 then
      card.challenge = {game = tonumber(ch[1]) or 0, diff = tonumber(ch[2]), beaten = ch[3] == "1",
        tt = tonumber(ch[4]) or 0}
    end
    return card
  end

  --- Advanced: Opens the team warning window over this menu: `spec` = { title, lines = { rule line, ... }, count = the
  --- line under the rules ("" = none), hint = the last line, set / team = the team set and team type whose lineup is
  --- drawn, marks = { handle, ... } of the players to mark, wait = true to wait in this menu's coroutine until the
  --- window closes, guides = the opener's bottom bar layers the window hides while it is up (default the base button
  --- guides, left and right), card = optional rule card: the window's layout with a rule card, docs/framework/team-warning.md:
  --- { rule, sub, extra = {line}, route, pass, total, rows = {{handle, name, value}}, badges = {[handle] = text},
  --- oks = {handle}, challenge = {game, diff, beaten, tt} } }. Answers true when the window opened (or, with wait,
  --- opened and closed); false when it could not.
  function M.show(spec)
    local Cmd = VRFW.commands
    if VRFW.host.command(Cmd.VRFW_TEAM_WARNING_SET, spec.title or "", table.concat(spec.lines or {}, "\n"),
        spec.count or "", spec.hint or "", spec.set or -1, spec.team or 0, Marks(spec.marks),
        M.encode(spec.card)) ~= true then
      log("show: the script side does not answer")
      return false
    end
    local head = VRFW.host.command(Cmd.VRFW_TEAM_WARNING)
    local L = type(head) == "table" and head.layout or nil
    if type(L) ~= "table" or type(L.menu) ~= "string" then
      log("show: VRFW's options.toml has no [config.team_warning] menu")
      return false
    end
    local menu = VRFW.crc32(L.menu)
    if shown(menu) then
      log("show: the window is already up")
      return false
    end
    local waits = spec.wait == true and VRFW.host.in_coroutine()
    if spec.wait == true and not waits then
      log("show: wait asked outside a coroutine: not waiting")
    end
    -- a window that does not wait has its bars shown again on a menu change; without that news they stay as they are
    local bars = {}
    if waits or VRFW.menu.presence.on_change("VRFW.team_warning.bars", restore_pending) then
      restore_pending()
      bars = hide_bars(spec.guides or {VRFW.name_ids.mainmenu01_06_base_button_guide,
        VRFW.name_ids.mainmenu01_06_base_button_guide_right})
    end
    VRFW.host.command(Cmd.OPEN_MENU_OBJECT, menu)
    log("show:", #(spec.lines or {}), "rule line(s), marks", #(spec.marks or {}), spec.wait and "waiting" or "",
      "bars hidden", #bars)
    if not waits then
      pending = #bars > 0 and {menu = menu, bars = bars} or nil
      return true
    end
    -- the caller's coroutine stays parked while the window is up, as the game's own message window parks it
    local waited = 0
    while not shown(menu) and waited < (tonumber(L.open_wait) or 0) do
      waited = waited + 1
      coroutine.yield()
    end
    local opened = shown(menu)
    while shown(menu) do
      coroutine.yield()
    end
    show_bars(bars)
    log("show", opened and "closed" or "never shown")
    return opened
  end
end
