-- lua_patch.scope: every (hooks the spirit-mark, bank retire and menu-open commands any menu may call, the Chronicle dock rows, and the first Step of the [config.recruit] obtained_menus, which no menu names in its own patches)
-- menu_engine: the SPIRIT POLICY of [VRFW.DropList.Spirits] (docs/framework/drops.md §5f): ToBank signs the noted spirits, HideSections hides the spirit screens, and a character select box stays unused while every spirit is refused.
if VRFW.spirit_policy == nil then
  local P = {
    POLICY = VRFW.commands.VRFW_SPIRITS_POLICY,       -- ([menu]) -> to_bank, hide_sections, one_card_per_player, refuses_every_spirit for the loaded save
    SPIRIT_INFO = VRFW.commands.GET_SPIRIT_INFO,      -- (mode, series) -> ok, a new spirit is shown
    NEW_SPIRIT = VRFW.commands.HAS_CHARA_SPIRIT,      -- (card) -> a spirit of this player is new
    RETIRE = VRFW.commands.BANK_RETIRE,              -- the bank's retire (funcLuaMenuCommand, handle): hands out the player's spirit
    CHRONICLE_DOCK_SPIRIT_ROW = 60,                   -- rpg_team_dock_menu_inc row kind of «Espíritu» (GetSortOflistItems)
    OPEN_MENU = VRFW.commands.OPEN_MENU_OBJECT,       -- (menu, ...) opens a menu object
    CHARA_SELECT_BOX_MENU = VRFW.crc32("use_chara_select_box_menu"), -- the item list's character select box: picks a player spirit, then uses up the box
    PLAY_SOUND = VRFW.commands.SND_PLAY_SE,
    SOUND_REFUSED = VRFW.crc32("sy0003"),             -- the retail «not possible» sound
    OWNER = "VRFW.spirit_policy",
  }
  --- Advanced: Namespace: the player-spirit policy of the loaded save ([VRFW.DropList.Spirits] ToBank / HideSections).
  VRFW.spirit_policy = P

  local script = type(VRFW.patch) == "table" and VRFW.patch.script or nil
  local stem = type(script) == "string" and script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "") or nil

  -- The hide answer, kept until a menu opens or closes anywhere (VRFW.menu.presence: an option row or a save load
  -- happens in another menu): the new-spirit marks below ask it once per card row, ~66 commands per menu opening (owner
  -- log 2026-12-06). Asked at each call while no menu news reaches this script.
  local kept = { hide = nil, listening = nil }

  local function hide_now()
    local presence = VRFW.menu and VRFW.menu.presence
    if kept.listening == nil and presence ~= nil then
      kept.listening = presence.on_change(P.OWNER .. ".sections@" .. tostring(kept):gsub("^table: ", ""), function()
        kept.hide = nil
      end)
    end
    if not kept.listening or presence.version() == nil then
      return select(2, VRFW.host.command(P.POLICY)) == true
    end
    if kept.hide == nil then
      kept.hide = select(2, VRFW.host.command(P.POLICY)) == true
    end
    return kept.hide
  end

  --- Advanced: True while the loaded save hides the player-spirit screens. Call: in a handler.
  function P.sections_hidden()
    return hide_now()
  end

  -- the new-spirit marks answer «nothing new» while the screens are hidden
  VRFW.host.hook_command({P.SPIRIT_INFO, P.NEW_SPIRIT}, function(nxt, id, ...)
    if not P.sections_hidden() then
      return nxt(id, ...)
    end
    if id == P.SPIRIT_INFO then
      return true, false
    end
    return false
  end, P.OWNER .. ".marks")

  --- Advanced: True while the spirit stock refuses every player spirit added while `menu` (a name hash) is open. Call: in a handler.
  function P.refuses_every_spirit(menu)
    local _, _, _, refused = VRFW.host.command(P.POLICY, menu)
    return refused == true
  end

  -- a character select box would be used up for a spirit the stock refuses: its screen does not open and the box stays
  VRFW.host.hook_command(P.OPEN_MENU, function(nxt, id, menu, ...)
    if VRFW.ids.unsigned_or(menu, nil) ~= P.CHARA_SELECT_BOX_MENU or not P.refuses_every_spirit(P.CHARA_SELECT_BOX_MENU) then
      return nxt(id, menu, ...)
    end
    VRFW.host.command(P.PLAY_SOUND, P.SOUND_REFUSED)
    if P.log == nil then P.log = VRFW.logger.new(P.OWNER) end
    P.log("character select box kept: no player spirit is given while the rule of [VRFW.DropList.Spirits] holds")
    return nil
  end, P.OWNER .. ".chara_select_box")

  -- the spirit the bank's retire hands out is no obtained player: it stays a spirit
  VRFW.host.hook_command(P.RETIRE, function(nxt, id, ...)
    local before = {}
    for _, e in ipairs(VRFW.recruit.obtained()) do
      before[e.card .. ":" .. e.rarity] = true
    end
    local answer = table.pack(nxt(id, ...))
    for _, e in ipairs(VRFW.recruit.obtained()) do
      if not before[e.card .. ":" .. e.rarity] then
        VRFW.host.command(VRFW.recruit.C.OBTAINED_DONE, e.card, e.rarity)
      end
    end
    return table.unpack(answer, 1, answer.n)
  end, P.OWNER .. ".retire", { menu = true })

  -- the Chronicle team dock lists its rows without «Espíritu» while the screens are hidden
  VRFW.host.wrap("GetSortOflistItems", function(game_sort_rows)
    return function(...)
      local list = game_sort_rows(...)
      if type(list) ~= "table" or not P.sections_hidden() then
        return list
      end
      local shown = {}
      for _, kind in ipairs(list) do
        if kind ~= P.CHRONICLE_DOCK_SPIRIT_ROW then
          shown[#shown + 1] = kind
        end
      end
      return shown
    end
  end, { id = P.OWNER .. ".chronicle_dock_rows" })

  -- the first step of a menu of VRFW's [config.recruit] obtained_menus signs the noted spirits once (a duplicate copy it
  -- signs is converted at the slot's next read: the card box's release rule, docs/framework/card-box.md §2c)
  local checked = false
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if not checked then
        checked = true
        if stem ~= nil and VRFW.obtained_menus.has(stem) then
          local ok, err = pcall(VRFW.recruit.sign_obtained, stem)
          if not ok then
            VRFW.recruit.log(stem, "signing the obtained players failed:", tostring(err))
          end
        end
      end
      return game_step(...)
    end
  end, { id = P.OWNER .. ".sign" })
end
