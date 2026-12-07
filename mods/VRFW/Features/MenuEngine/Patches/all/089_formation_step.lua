-- lua_patch.scope: used
-- Formation picker steps (owner 2026-12-03, «Cada paso, más barato»): a step of the formation picker moves the pitch
-- cards to the focused formation; it no longer draws them again. Retail OnMoveListItem (soccer_formation_menu_inc)
-- runs UpdateMainMemberIcomFormationPos on every step, and that fills every pitch card again
-- (UpdateMemberCharaIconInfoByChrStHdl: the full card draw, under every mod's card hooks) and sends every card's draw
-- priority again, though only the cards' places changed. During a step:
--   * a card is filled again only when what it shows changed: its arguments, with the formation replaced by the
--     position the formation gives that slot (the only part of the fill the formation decides: the position label);
--   * a draw priority is sent only when it differs from the one this picker session sent to that card;
--   * a layer known to exist is not asked again.
-- The memo lives for one picker session: it starts empty when the picker list opens (OnOpenGeneralSubListLayer) and
-- keeps only what the steps drew. Nothing but the steps changes the cards while the list is open; deciding a formation
-- or closing the list leaves the steps, and the next opening starts a new session.
-- Each session ends with one log line (steps, pitch refreshes, fills drawn and kept, priorities kept), so a screen that
-- refreshes the pitch more than once a step shows in the log. Load: wraps only, no engine call.
if VRFW.formation_step == nil then
  local S = {
    OWNER = "VRFW.formation_step",
    -- the menus whose formation list steps through OnMoveListItem (retail menus that run soccer_formation_menu_inc)
    SCREENS = { "team_dock_formation_menu", "soccer_formation_menu", "soccer_battle_setting_flow_formation_menu",
      "select_myteam_formation_menu" },
    STEP = "OnMoveListItem",
    OPEN = "OnOpenGeneralSubListLayer",
    REFRESH = "UpdateMainMemberIcomFormationPos",
    FILL = "UpdateMemberCharaIconInfoByChrStHdl",
    FILL_FORMATION_ARG = 3,              -- the fill's formation argument
    FILL_LAYER_ARG = 7,                  -- the fill's layer argument (retail: a7 or team00_01_chara_card_for_soccer)
    FILL_INSTANCE_ARG = 8,               -- the fill's card instance argument (retail: a8 or the slot, a2)
    CARD_LAYER = VRFW.name_ids.team00_01_chara_card_for_soccer,   -- the fill's layer when it names none
    FORMATION_INFO = VRFW.commands.GET_SOCCER_FORMATION_INFO,
    POSITION_KIND = 6,                   -- CMND_GET_SOCCER_FORMATION_INFO kind: the position type of (formation, slot)
    SET_PRIORITY = VRFW.commands.SET_DRAW_PRIORITY,   -- (layer, instance, priority, children)
    LAYER_EXISTS = VRFW.commands.IS_EXIST_LAYER,      -- (layer, instance) -> true
  }
  --- Advanced: Namespace of the formation picker's step memo.
  VRFW.formation_step = S

  local pack, unpack = table.pack, table.unpack
  local session        -- the memo of the open picker: cards, priorities, layers, counts
  local stepping = false

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new(S.OWNER .. ":")
    logger(...)
  end

  local function close_session()
    local s = session
    session = nil
    if s ~= nil and s.steps > 0 then
      log("picker session:", s.steps, "steps,", s.refreshes, "pitch refreshes in steps,", s.outside, "outside,",
        "fills drawn", s.drawn, "kept", s.kept, "| priorities sent", s.sent, "kept", s.same)
    end
  end

  local function open_session()
    close_session()
    session = { cards = {}, priority = {}, exists = {}, steps = 0, refreshes = 0, outside = 0, drawn = 0, kept = 0,
                sent = 0, same = 0 }
  end

  -- the key of a fill: its arguments, the formation replaced by the position type it gives a pitch slot
  local function fill_key(n, ...)
    local key = { n = n, ... }
    local slot = key[2] or 0
    local position = nil
    if type(IsMainMember) == "function" and IsMainMember(slot) == true then
      local found, kind = VRFW.host.real_command(S.FORMATION_INFO, S.POSITION_KIND, key[S.FILL_FORMATION_ARG] or 0, slot)
      position = found and kind or false
    end
    key[S.FILL_FORMATION_ARG] = position
    return key
  end

  local function same_key(a, b)
    if a == nil or a.n ~= b.n then
      return false
    end
    for i = 1, b.n do
      if a[i] ~= b[i] then
        return false
      end
    end
    return true
  end

  -- the card fill during a step: drawn only when its key changed since the step that drew it last
  local function memo_fill(fill)
    return function(...)
      local s = session
      if s == nil then
        return fill(...)
      end
      local n = select("#", ...)
      local layer = select(S.FILL_LAYER_ARG, ...) or S.CARD_LAYER
      local instance = select(S.FILL_INSTANCE_ARG, ...) or (select(2, ...) or 0)
      local id = tostring(layer) .. ":" .. tostring(instance)
      local key = fill_key(n, ...)
      local card = s.cards[id]
      if card ~= nil and same_key(card.key, key) then
        s.kept = s.kept + 1
        return unpack(card.result, 1, card.result.n)
      end
      local result = pack(fill(...))
      s.cards[id] = { key = key, result = result }
      s.priority[instance] = nil     -- a drawn card takes its priority again
      s.drawn = s.drawn + 1
      return unpack(result, 1, result.n)
    end
  end

  local function set_priority(nxt, id, layer, instance, priority, ...)
    local s = session
    local card_priority = s ~= nil and (s.priority[instance] or {}) or nil
    if card_priority ~= nil and card_priority[layer] == priority and priority ~= nil then
      s.same = s.same + 1
      return
    end
    if card_priority ~= nil then
      card_priority[layer] = priority
      s.priority[instance] = card_priority
      s.sent = s.sent + 1
    end
    return nxt(id, layer, instance, priority, ...)
  end

  local function layer_exists(nxt, id, layer, instance, ...)
    local s = session
    local k = tostring(layer) .. ":" .. tostring(instance)
    if s ~= nil and s.exists[k] then
      return true
    end
    local r = pack(nxt(id, layer, instance, ...))
    if s ~= nil and r[1] == true then
      s.exists[k] = true
    end
    return unpack(r, 1, r.n)
  end

  local OVERRIDES = { menu = { [S.SET_PRIORITY] = set_priority, [S.LAYER_EXISTS] = layer_exists } }

  local function run_step(step, ...)
    return VRFW.host.with_commands(OVERRIDES, step, ...)
  end

  -- the memo runs inside the retail fill: a bad argument index must stop the install at load, never a step
  local function check_arguments()
    for _, field in ipairs({ "FILL_FORMATION_ARG", "FILL_LAYER_ARG", "FILL_INSTANCE_ARG" }) do
      if type(S[field]) ~= "number" then
        error(S.OWNER .. ": " .. field .. " is not an argument index (" .. tostring(S[field]) .. ")", 0)
      end
    end
  end

  local function install()
    if type(_ENV[S.STEP]) ~= "function" or type(_ENV[S.REFRESH]) ~= "function" or type(_ENV[S.FILL]) ~= "function" then
      return
    end
    check_arguments()
    VRFW.host.wrap(S.STEP, function(step)
      return function(...)
        if session == nil then
          open_session()
        end
        session.steps = session.steps + 1
        stepping = true
        -- the fill is wrapped for the step only, over every mod's wrapper: a kept card runs none of them
        local r = pack(pcall(VRFW.host.with_function, S.FILL, memo_fill, run_step, step, ...))
        stepping = false
        if not r[1] then
          error(r[2], 0)
        end
        return unpack(r, 2, r.n)
      end
    end, { id = S.OWNER .. "." .. S.STEP })
    VRFW.host.wrap(S.REFRESH, function(refresh)
      return function(...)
        local s = session
        if s ~= nil then
          if stepping then
            s.refreshes = s.refreshes + 1
          else
            s.outside = s.outside + 1
          end
        end
        return refresh(...)
      end
    end, { id = S.OWNER .. "." .. S.REFRESH })
    if type(_ENV[S.OPEN]) == "function" then
      VRFW.host.wrap(S.OPEN, function(open)
        return function(...)
          open_session()
          return open(...)
        end
      end, { id = S.OWNER .. "." .. S.OPEN })
    end
  end

  local script = VRFW.host.script()
  for _, stem in ipairs(S.SCREENS) do
    if script == stem then
      install()
    end
  end
end
