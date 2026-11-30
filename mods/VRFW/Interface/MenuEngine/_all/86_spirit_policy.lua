-- lua_patch.scope: used
-- menu_engine: the SPIRIT POLICY of [VRFW.DropList.Spirits] (docs/framework/drops.md §5f): ToBank signs the noted spirits, HideSections hides the spirit screens, and a character select box stays unused while every spirit is refused.
if VRFW.spirit_policy == nil and VRFW.recruit ~= nil then
  local P = {
    POLICY = VRFW.commands.VRFW_SPIRITS_POLICY,       -- ([menu]) -> to_bank, hide_sections, one_card_per_player, refuses_every_spirit for the loaded save
    SPIRIT_INFO = VRFW.commands.GET_SPIRIT_INFO,      -- (mode, series) -> ok, a new spirit is shown
    NEW_SPIRIT = VRFW.commands.HAS_CHARA_SPIRIT,      -- (card) -> a spirit of this player is new
    RETIRE = VRFW.recruit.C.RETIRE,                   -- the bank's retire (funcLuaMenuCommand, handle): hands out the player's spirit
    CHRONICLE_DOCK_SPIRIT_ROW = 60,                   -- rpg_team_dock_menu_inc row kind of «Espíritu» (GetSortOflistItems)
    TEAM_DOCK_SPIRIT_ROW = 1,                         -- soccer_team_dock_menu row kind of «Espíritu»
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

  --- Advanced: True while the loaded save hides the player-spirit screens. Call: in a handler.
  function P.sections_hidden()
    local _, hide = VRFW.host.command(P.POLICY)
    return hide == true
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

  -- The team dock's «Espíritu» row leaves the list while the screens are hidden; its rule is declared before the retail OnInit.
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      if VRFW.team_dock ~= nil and VRFW.team_dock.half_rows ~= nil then
        VRFW.team_dock.half_rows.add({ id = P.OWNER .. ".team_dock", remove = { P.TEAM_DOCK_SPIRIT_ROW }, when = P.sections_hidden })
      end
      return game_init(...)
    end
  end, { id = P.OWNER .. ".team_dock_rows" })

  -- the first step of a menu of VRFW's [config.recruit] obtained_menus signs the noted spirits once (a duplicate copy it
  -- signs is converted at the slot's next read: the card box's release rule, docs/framework/card-box.md §2c)
  local checked = false
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if not checked then
        checked = true
        if stem ~= nil and VRFW.recruit.signing_menu(stem) then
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
