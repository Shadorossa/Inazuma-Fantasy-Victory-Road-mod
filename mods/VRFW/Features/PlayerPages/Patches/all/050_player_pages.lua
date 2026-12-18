-- lua_patch.scope: lazy
-- menu_engine: the player page's page registry, VRFW.PlayerPages (VRFW base feature).
if VRFW.player_pages == nil then
  local P = {
    SND = VRFW.commands.SND_PLAY_SE,            -- CMND_SND_PLAY_SE (the retail page step sound)
    SE_STEP = 2629173176,        -- sy0009
    ANIME = VRFW.commands.PLAY_ANIME_TYPE,          -- CMND_PLAY_ANIME_TYPE
    L_STATUS = 730911947,        -- soccer11_05_formation_status_base
    ANIM_NEXT = 3183130249,      -- the retail page-step animations of the status base
    ANIM_PREV = 1203080170,
    ANIM_GROUP = 3627544126,
    K_LEFT = VRFW.name_ids.left,
    K_RIGHT = 3033167124,
    RETAIL = {
      {name = "VRFW.Moves", index = 0, type = 1},
      {name = "VRFW.Equipment", index = 1, type = 0},
      -- for_card: the page is offered only to a card that shows a passive row (none for a card whose roster place gives
      -- the none layout: the card lists; docs/framework/passive-config.md section 2c)
      {name = "VRFW.TeamPassives", index = 2, type = 2, foreign = false, for_card = function(card)
        return VRFW.passive_rows == nil or VRFW.passive_rows.offered(card)
      end},
      {name = "VRFW.SixthSense", index = 3, type = 3, foreign = false},
    },
    decls = {},                  -- name -> declaration
    screens = {},                -- screen name -> {active = fn(), hides = {page name -> true}, keep_content = bool}
    step_listeners = {},         -- P.on_step functions
    list = nil,                 -- resolved order (declarations), nil = resolve at the next use
    by_index = nil,
    wrapped = {},
    chained = {},                -- retail page change function name -> true once its chain is set in this menu
    card_answers = {},           -- "<page name>:<card>" -> the page's for_card answer, until the plate shows a card again
    contents = {},               -- page name -> {owner -> fn(card)}: mods that draw their own content on the page
  }
  --- Advanced: State of the player pages; pages are registered by declaration.
  VRFW.player_pages = P

  local logger
  --- Internal: Logs through the player-pages logger.
  function P.log(...)
    logger = logger or VRFW.logger.new("VRFW.PlayerPages")
    logger(...)
  end

  --- Advanced: a mod's page (see the header); a second add with the same name replaces the first; answers true, or false, why.
  function P.add(d)
    if type(d) ~= "table" or type(d.name) ~= "string" or type(d.index) ~= "number" or type(d.type) ~= "number" then
      return false, "a page needs a name, an index and a type"
    end
    P.decls[d.name] = d
    --- Internal: cached page list, rebuilt after a new declaration.
    P.list = nil
    return true
  end

  --- Advanced: Declares screen `name` that hides pages of the plate while it shows it: `s.active()` answers true while
  --- the screen shows the plate, `s.hides` lists the page names it hides there, `s.keep_content` true keeps a hidden
  --- page for a card a mod draws its own content on (has_content); a second call with the same name replaces the
  --- first; answers true, or false, why.
  function P.screen(name, s)
    if type(name) ~= "string" or type(s) ~= "table" or type(s.active) ~= "function" or type(s.hides) ~= "table" then
      return false, "a screen name and {active = fn, hides = {page names}} expected"
    end
    local hides = {}
    for _, page in ipairs(s.hides) do
      if type(page) ~= "string" then
        return false, "screen " .. name .. ": a page name expected in hides"
      end
      hides[page] = true
    end
    P.screens[name] = {active = s.active, hides = hides, keep_content = s.keep_content == true}
    return true
  end

  --- Internal: True when a declared screen that shows the plate now hides page `name` for card `card` (nil = the
  --- plate's card).
  function P.screen_hides(name, card)
    for _, s in pairs(P.screens) do
      if s.hides[name] then
        local ok, on = pcall(s.active)
        if ok and on == true and not (s.keep_content and P.has_content(name, card)) then
          return true
        end
      end
    end
    return false
  end

  --- Advanced: The resolved page list (built once).
  function P.resolve()
    if P.list ~= nil then
      return P.list
    end
    local list, byIndex = {}, {}
    for _, r in ipairs(P.RETAIL) do
      list[#list + 1] = r
    end
    local pend, last = {}, {}
    for _, d in pairs(P.decls) do
      if d.last then
        last[#last + 1] = d
      else
        pend[#pend + 1] = d
      end
    end
    local byName = function(a, b) return a.name < b.name end
    table.sort(pend, byName)
    table.sort(last, byName)
    local function pos(name)
      for i, e in ipairs(list) do
        if e.name == name then
          return i
        end
      end
      return nil
    end
    local firsts = 0
    local moved = true
    while moved and #pend > 0 do
      moved = false
      local rest = {}
      for _, d in ipairs(pend) do
        local a, b = d.after ~= nil and pos(d.after) or nil, d.before ~= nil and pos(d.before) or nil
        if d.first then
          firsts = firsts + 1
          table.insert(list, firsts, d)
          moved = true
        elseif a ~= nil then
          table.insert(list, a + 1, d)
          moved = true
        elseif b ~= nil then
          table.insert(list, b, d)
          moved = true
        else
          rest[#rest + 1] = d
        end
      end
      pend = rest
    end
    for _, d in ipairs(pend) do
      P.log("page " .. d.name .. ": anchor " .. tostring(d.after or d.before) .. " not declared: placed at the end")
      list[#list + 1] = d
    end
    for _, d in ipairs(last) do
      list[#list + 1] = d
    end
    local out = {}
    for _, d in ipairs(list) do
      if byIndex[d.index] == nil then
        byIndex[d.index] = d
        out[#out + 1] = d
      else
        P.log("page " .. d.name .. ": index " .. d.index .. " already taken by " .. byIndex[d.index].name .. ": left out")
      end
    end
    P.list, P.by_index = out, byIndex
    return out
  end

  --- Internal: The team editor shows a team that is not one of the player's (lua\_all\081_team_editor.lua).
  function P.foreign_team()
    local editor = VRFW.team_editor
    if type(editor) ~= "table" or type(editor.foreign) ~= "function" then
      return false
    end
    local ok, v = pcall(editor.foreign)
    return ok and v ~= nil
  end

  --- Advanced: The card the plate shows: on the plate the handle its retail page fills read
  --- (GetPersonalPlateSelectCharaStHdlAuto), on a screen that pages the plate the handle it sends the plate's page
  --- changes (GetTargetCharacterStatusHandle); nil when the screen has neither or shows no card.
  function P.card()
    local get = _ENV.GetPersonalPlateSelectCharaStHdlAuto or _ENV.GetTargetCharacterStatusHandle
    if type(get) ~= "function" then
      return nil
    end
    local ok, hdl = pcall(get)
    return ok and type(hdl) == "number" and hdl ~= 0 and hdl or nil
  end

  --- Internal: The answer of page d's `for_card` for card `card`, kept until the plate shows a card again
  --- (P.forget_cards): the dots and the pointer read the pages every frame, the answer changes only with the card.
  function P.for_card(d, card)
    local key = d.name .. ":" .. tostring(card)
    local v = P.card_answers[key]
    if v == nil then
      local ok, answer = pcall(d.for_card, card)
      v = not (ok and answer == false)
      P.card_answers[key] = v
    end
    return v
  end

  --- Advanced: Mod `owner` draws its own content on page `name` for every card `fn(card)` answers true for, in place
  --- of the page's retail content; a second call with the same owner replaces the first; answers true, or false, why.
  function P.add_content(name, owner, fn)
    if type(name) ~= "string" or type(owner) ~= "string" or type(fn) ~= "function" then
      return false, "a page name, an owner and a function expected"
    end
    local owners = P.contents[name] or {}
    owners[owner] = fn
    P.contents[name] = owners
    return true
  end

  --- Advanced: True when a mod draws its own content on page `name` for card `card` (nil = the plate's card); the
  --- answer is kept until the plate shows a card again.
  function P.has_content(name, card)
    card = card or P.card()
    local owners = P.contents[name]
    if owners == nil or card == nil then
      return false
    end
    local key = "content:" .. name .. ":" .. tostring(card)
    local v = P.card_answers[key]
    if v == nil then
      v = false
      for _, fn in pairs(owners) do
        local ok, answer = pcall(fn, card)
        if ok and answer == true then
          v = true
          break
        end
      end
      P.card_answers[key] = v
    end
    return v
  end

  --- Internal: The plate shows a card again (another card, or the same one after a roster write): the pages ask
  --- their for_card again.
  function P.forget_cards()
    P.card_answers = {}
  end

  --- Internal: True when page d is removed on this screen for card `card` (nil = the plate's card): a foreign team's
  --- page, a page a declared screen hides, or a page whose `for_card(card)` refuses that card.
  function P.removed(d, card)
    if d.foreign == false and P.foreign_team() then
      return true
    end
    if type(d.for_card) == "function" and not P.for_card(d, card or P.card()) then
      return true
    end
    return P.screen_hides(d.name, card)
  end

  --- Internal: True when page d is shown (for card `card`, nil = the plate's card).
  function P.on(d, card)
    if type(d.enabled) == "function" then
      local ok, v = pcall(d.enabled)
      if ok and v == false then
        return false
      end
    end
    return not P.removed(d, card)
  end

  --- Internal: The page a plate lands on when it is asked for page `index` with card `card` (nil = the plate's card):
  --- `index` when that page is shown, else the next shown page after it in direction `dir` (+1 / -1, default +1),
  --- wrapping; `index` when no page is shown or `index` is no declared page. A card change keeps the page index, so a
  --- page that is not offered to the new card is left here, never drawn empty.
  function P.landing(index, card, dir)
    local list = P.resolve()
    local at = nil
    for i, d in ipairs(list) do
      if d.index == index then
        at = i
      end
    end
    if at == nil or P.on(list[at], card) then
      return index
    end
    local step = (dir or 1) < 0 and -1 or 1
    for n = 1, #list - 1 do
      local d = list[(at - 1 + step * n) % #list + 1]
      if P.on(d, card) then
        return d.index
      end
    end
    return index
  end

  --- Internal: The shown pages' indices in order; `count` = only indices below it (a screen whose page table has `count` rows).
  function P.order(count)
    local o = {}
    for _, d in ipairs(P.resolve()) do
      if (count == nil or d.index < count) and P.on(d) then
        o[#o + 1] = d.index
      end
    end
    return o
  end

  --- Internal: Page index -> page type (nil = no such page).
  function P.type(index)
    P.resolve()
    local d = P.by_index[index]
    return d ~= nil and d.type or nil
  end

  --- Advanced: The slot of each page, by index.
  function P.slots()
    local m, slot = {}, 0
    for _, d in ipairs(P.resolve()) do
      if not P.removed(d) then
        slot = slot + 1
        if P.on(d) then
          m[slot] = d.index
        end
      end
    end
    return m
  end
  --- Advanced: The slot of the first page of type t; nil when there is none.
  function P.slot_of_type(t)
    local slot = 0
    for _, d in ipairs(P.resolve()) do
      if not P.removed(d) then
        slot = slot + 1
        if d.type == t then
          return slot
        end
      end
    end
    return nil
  end

  --- Advanced: a pointer click: the next Step answers `index` once (nil = clear).
  function P.go_to(index)
    --- Internal: page index requested by go_to.
    P.target = index
  end

  --- Advanced: A mod that edits the rows of page type `ptype` names the row it focuses (nil when it stops), so the plate shows that row.
  function P.set_row_focus(ptype, row)
    --- Internal: page type -> the row a mod's editor focuses.
    P.row_focus_of = P.row_focus_of or {}
    if P.row_focus_of[ptype] == row then
      return
    end
    P.row_focus_of[ptype] = row
    for _, listener in ipairs(P.row_focus_listeners or {}) do
      if listener.ptype == ptype then
        local ok, err = pcall(listener.fn, row)
        if not ok then
          P.log("row focus listener " .. listener.owner .. " failed: " .. tostring(err))
        end
      end
    end
  end

  --- Advanced: Runs `fn(row)` each time the focused row of page type `ptype` changes (`row` nil when the editor stops),
  --- so a plate repaints that page's rows on the change; a second call with the same `owner` replaces the first.
  function P.on_row_focus(ptype, owner, fn)
    --- Internal: {ptype, owner, fn} of each row focus listener.
    P.row_focus_listeners = P.row_focus_listeners or {}
    for _, listener in ipairs(P.row_focus_listeners) do
      if listener.owner == owner then
        listener.ptype, listener.fn = ptype, fn
        return
      end
    end
    P.row_focus_listeners[#P.row_focus_listeners + 1] = {ptype = ptype, owner = owner, fn = fn}
  end

  --- Advanced: The row of page type `ptype` a mod's editor focuses, or nil when none edits it.
  function P.row_focus(ptype)
    return P.row_focus_of ~= nil and P.row_focus_of[ptype] or nil
  end

  --- Advanced: A plate that splits the rows of page type `ptype` into sub-pages names `fn(row)` -> the row a mod's editor
  --- focuses on the sub-page after the one that holds `row` (nil when the rows fit one sub-page); a second call with the
  --- same `owner` replaces the first.
  function P.on_next_row_page(ptype, owner, fn)
    --- Internal: page type -> {owner, fn} of the plate that pages its rows.
    P.row_pagers = P.row_pagers or {}
    P.row_pagers[ptype] = {owner = owner, fn = fn}
  end

  --- Advanced: For a mod's editor on the rows of page type `ptype`: the row to focus for the sub-page key (the row on the
  --- sub-page after the one that holds `row`), or nil when the plate shows every row at once.
  function P.next_row_page(ptype, row)
    local pager = P.row_pagers ~= nil and P.row_pagers[ptype] or nil
    if pager == nil then
      return nil
    end
    local ok, next_row = pcall(pager.fn, row)
    if not ok then
      P.log("row pager " .. pager.owner .. " failed: " .. tostring(next_row))
      return nil
    end
    return next_row
  end

  --- Advanced: Marks the page dots of this plate as drawn by the mod `owner`, so the framework leaves them alone.
  function P.set_dots_owner(owner)
    --- Internal: owner id of the page dots.
    P.dots_owner = owner
  end

  -- The retail plate page changes a declaration's `page_change` runs around.
  local PAGE_CHANGES = { "ChangePersonalPlatePageByCharaHdl", "ChangePersonalPlatePageByCharaParamId" }

  --- Advanced: Chains the `page_change(fname, orig, a1, a2, ...)` of every declared page (resolve order, the last one
  --- outermost) around the retail plate page changes of this menu, once per menu: the first call sets it (a mod's plate
  --- or page graft, which runs before the framework's plate patches; else the patches' attach). It is a host wrap of
  --- the caller's screen (`level`: whose screen, 1 = the caller's, as VRFW.host.wrap), so a wrap of the same functions
  --- set after it (VictoryRoadDeluxe's plate: G.filled, the page type it maps) runs outside it, before the hooks.
  function P.chain_page_changes(level)
    for _, fname in ipairs(PAGE_CHANGES) do
      if not P.chained[fname] and VRFW.host.wrap(fname, function(orig)
        return function(a1, a2, ...)
          local call = orig
          for _, d in ipairs(P.resolve()) do
            if type(d.page_change) == "function" then
              local under, change = call, d.page_change
              call = function(b1, b2, ...)
                return change(fname, under, b1, b2, ...)
              end
            end
          end
          return call(a1, a2, ...)
        end
      end, { id = "VRFW.player_pages.page_change." .. fname, level = (level or 1) + 1 }) then
        P.chained[fname] = true
      end
    end
  end

  --- Advanced: A mod whose plate draws the status base's page titles itself calls it with its `fn(ptype)`; nil gives the plate back to the retail titles.
  function P.set_plate_decor(fn)
    --- Advanced: The status-base decor of the plate that owns the page titles, nil = the retail plate.
    P.plate_decor = fn
  end

  --- Advanced: Draws the status base for page type `ptype`: the owning plate's decor, then every declared page's `decor(ptype)`; a plate that owns the titles calls it on each page change.
  function P.decor(ptype)
    if type(P.plate_decor) == "function" then
      pcall(P.plate_decor, ptype)
    end
    for _, d in pairs(P.decls) do
      if type(d.decor) == "function" then
        pcall(d.decor, ptype)
      end
    end
  end

  --- Advanced: a mod's `fn(next, order)`, run after every step with the page it lands on and the shown order; answers true, or false, why.
  function P.on_step(fn)
    if type(fn) ~= "function" then
      return false, "a function expected"
    end
    P.step_listeners[#P.step_listeners + 1] = fn
    return true
  end

  --- Advanced: The page after `cur` in direction dir (+1 E / -1 Q), wrapping; `count` as in Order.
  function P.step(cur, dir, count)
    local o = P.order(count)
    local nxt = P.next_page(cur, dir, o)
    for _, fn in ipairs(P.step_listeners) do
      pcall(fn, nxt, o)
    end
    return nxt
  end

  --- Internal: The page after `cur` in direction dir within the order `o`.
  function P.next_page(cur, dir, o)
    local t = P.target
    P.target = nil
    if type(t) == "number" then
      for _, v in ipairs(o) do
        if v == t then
          return t
        end
      end
    end
    if #o == 0 then
      return cur or 0
    end
    local k = 0
    for i, v in ipairs(o) do
      if v == cur then
        k = i
      end
    end
    if k == 0 then
      k = dir < 0 and #o or 1
    else
      k = k + dir
    end
    if k > #o then
      k = 1
    elseif k < 1 then
      k = #o
    end
    return o[k]
  end

  local function Wrap(name, make)
    local cur = _ENV[name]
    if type(cur) ~= "function" or P.wrapped[cur] then
      return false
    end
    local w = make(cur)
    P.wrapped[w] = true
    _ENV[name] = VRFW.host.record_wrapper(w, cur)
    return true
  end

  --- Internal: Wraps the retail plate page functions so the added pages work.
  function P.attach()
    P.chain_page_changes(2)
    Wrap("GetPersonalPlatePageType", function(orig)
      return function(a1, ...)
        local t = type(a1) == "number" and a1 > 3 and P.type(a1) or nil
        if t ~= nil then
          return t
        end
        return orig(a1, ...)
      end
    end)
    Wrap("ChangePageInfo", function(orig)
      return function(a1, ...)
        if P.force ~= nil then
          a1 = P.force
          P.force = nil
        elseif type(a1) == "number" then
          P.forget_cards()
          a1 = P.landing(a1)               -- a refresh for another card (the album's next row) leaves a page not offered to it
        end
        return orig(a1, ...)
      end
    end)
    -- the screens that hand the plate a card with their own page index and type (team dock, banks): a page not
    -- offered to that card is left for the next shown one
    for _, name in ipairs({"UpdateCharaStHdlPersonalPlate", "UpdateCharaStHdlPersonalPlateFromCharaBank"}) do
      Wrap(name, function(orig)
        return function(a1, a2, a3, ...)
          P.forget_cards()
          if type(a1) == "number" and a1 ~= 0 and type(a2) == "number" and type(GetPersonalPlatePageType) == "function" then
            local index = P.landing(a2, a1)
            if index ~= a2 then
              a2, a3 = index, GetPersonalPlatePageType(index)
            end
          end
          return orig(a1, a2, a3, ...)
        end
      end)
    end
    Wrap("SetPersonalPlatePageFromCharaBank", function(orig)
      return function(a1, a2, a3, ...)
        if type(a1) == "number" and type(GetPersonalPlatePageType) == "function" then
          local index = P.landing(a1, nil, a3 and 1 or -1)
          if index ~= a1 then
            a1, a2 = index, GetPersonalPlatePageType(index)
          end
        end
        return orig(a1, a2, a3, ...)
      end
    end)
    Wrap("OnFunctionCommonLeftAndRight", function(orig)
      return function(a1, a2, a3, ...)
        if a1 ~= P.K_LEFT and a1 ~= P.K_RIGHT then
          return orig(a1, a2, a3, ...)
        end
        local cur = a3
        if type(cur) ~= "number" then
          cur = type(GetNowPageIdx) == "function" and GetNowPageIdx() or 0
        end
        P.force = P.step(cur, a1 == P.K_RIGHT and 1 or -1)
        local inrange = cur
        if inrange < 0 or inrange > 3 then
          inrange = 0
        end
        local ok, r = pcall(orig, a1, a2, inrange, ...)
        P.force = nil
        if not ok then
          error(r, 0)
        end
        return r
      end
    end)
    -- the plate's own next / previous page (retail: +-1 over 0..3), with the retail guards, sound and animation
    local function Shift(dir)
      if type(IsChangeMemberMode) == "function" and IsChangeMemberMode() then
        return
      end
      if type(IsShownDetailInfo) == "function" and IsShownDetailInfo() then
        return
      end
      funcLuaCommand(P.SND, P.SE_STEP)
      local nxt = P.step(GetNowPageIdx(), dir)
      ChangePersonalPlatePageByCharaHdl(GetTargetCharacterStatusHandle(), GetPersonalPlatePageType(nxt))
      SetNowPageIdx(nxt)
      funcLuaMenuCommand(P.ANIME, P.L_STATUS, 0, dir > 0 and P.ANIM_NEXT or P.ANIM_PREV, 0, P.ANIM_GROUP)
    end
    if type(ChangePersonalPlatePageByCharaHdl) == "function" and type(SetNowPageIdx) == "function" then
      Wrap("SetPersonalPlateNextPage", function(orig)
        return function()
          return Shift(1)
        end
      end)
      Wrap("SetPersonalPlatePrevPage", function(orig)
        return function()
          return Shift(-1)
        end
      end)
    end
  end
end
