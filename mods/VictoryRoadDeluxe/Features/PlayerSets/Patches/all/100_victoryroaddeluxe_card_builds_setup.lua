-- lua_patch.scope: used
-- Card builds, the part that loads with the menu (docs/plans/mods/victoryroaddeluxe-card-builds.md): the team loadout
-- field "VictoryRoadDeluxe.build" registers here, and the notice of what a dock switch left out shows here. The rest
-- (codec, store, writers) is the lazy library VictoryRoadDeluxe.card_builds (100_victoryroaddeluxe_card_builds.lua),
-- loaded by the first call of the field (a real team switch) or by any other use of it. S.MENUS names the menus that
-- switch teams or edit builds, so the loader runs this file in them.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.card_builds_setup == nil then
  local S = {
    FIELD = "VictoryRoadDeluxe.build",               -- the team loadout field of a dock's live build
    SWITCH_SCREENS = { "soccer_team_dock_menu", "soccer_battle_setting_flow_formation_menu" },  -- screens whose switch shows a notice
    MENUS = { "soccer_team_dock_menu", "soccer_battle_setting_flow_formation_menu", "team_dock_formation_menu",
              "victoryroaddeluxe_skill_board_menu", "vrfw_skill_slot_menu", "soccer_vs_mydock_menu", "sub_window_group",
              "chara_bank_menu", "enjoy_team_select_menu_campaign", "enjoy_team_select_menu_offline", "bb_stadium_top_menu",
              "soccer_top_menu" },             -- the Battle Bay tiles and hub play a team's sets (TL.play)
    --- The text key of the automatic name of an extra build of each kind («Miximax: <PARTNER>», «Modo cambio: <PARTNER>»).
    EXTRA_NAMES = { miximax = "VictoryRoadDeluxe.CardBuildMiximaxName", change = "VictoryRoadDeluxe.CardBuildChangeName" },
    notes = nil,                                     -- the parts this switch left out: { { handle, text } } (B.note)
    held = nil,                                      -- the items of this switch another player holds: { { handle, item, new } }
    notice_co = nil,                                 -- the notice of those parts while it shows
  }
  VictoryRoadDeluxe.card_builds_setup = S

  --- True when a switch left something to ask or to tell.
  function S.waiting()
    return (S.notes ~= nil and #S.notes > 0) or (S.held ~= nil and #S.held > 0)
  end

  -- A team loadout callback `name` of the library (VictoryRoadDeluxe.card_builds.field), which loads at its first call.
  local function field_call(name)
    return function(...)
      return VictoryRoadDeluxe.card_builds.field[name](...)
    end
  end

  -- The parts a dock switch left out are shown once the screen steps again (the switch runs inside the game's hooks).
  -- Nothing to show asks nothing of the library.
  for _, screen in ipairs(VRFW.host ~= nil and S.SWITCH_SCREENS or {}) do
    VRFW.host.on(screen, "Step", { id = "VictoryRoadDeluxe.card_builds_notes", phase = "after", fn = function()
      if S.notice_co == nil and S.waiting() then
        VictoryRoadDeluxe.card_builds.show_notes(screen)
      end
      if S.notice_co == nil then return end
      local ok, err = coroutine.resume(S.notice_co)
      if not ok then VictoryRoadDeluxe.card_builds.log("notice failed:", tostring(err)) end
      if not ok or coroutine.status(S.notice_co) == "dead" then S.notice_co = nil end
    end })
  end

  -- The automatic name of set `slot` of card `card` while it holds a miximax: «Miximax: <partner>», like his miximax
  -- extra builds (owner 2026-12-21: a set the player named keeps his name). nil while it holds none.
  local function miximax_set_name(card, slot)
    local exists, _, _, _, _, _, partner = VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_MIXIMAX_FUSION_GET, card, slot)
    local B = VictoryRoadDeluxe.card_builds
    if exists ~= true or B == nil then return nil end
    return B.text(S.EXTRA_NAMES.miximax, B.player_name(partner))
  end

  -- Deleting a set undoes the miximax it holds as the base's or the partner's set (owner 2026-12-21): the question names
  -- each one, and once the player said yes each is undone (a base whose partner's set goes keeps his build as a set).
  local DELETE_TEXT = { BASE = "VictoryRoadDeluxe.CardBuildDeleteLosesMiximax",
    PARTNER = "VictoryRoadDeluxe.CardBuildDeleteLosesPartnerMiximax" }
  local miximax_delete = {
    notes = function(card, slot)
      local B = VictoryRoadDeluxe.card_builds
      local list = table.pack(VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_MIXIMAX_ON_SET, card, slot))
      local lines = {}
      for i = 1, list.n - 1, 2 do
        local base, partner = list[i], list[i + 1]
        if type(base) == "number" and B ~= nil then
          lines[#lines + 1] = VRFW.ids.unsigned(base) == VRFW.ids.unsigned(card)
            and B.text(DELETE_TEXT.BASE, B.player_name(partner)) or B.text(DELETE_TEXT.PARTNER, B.player_name(base))
        end
      end
      return lines
    end,
    gone = function(card, slot)
      local list = table.pack(VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_MIXIMAX_SET_GONE, card, slot))
      local B = VictoryRoadDeluxe.card_builds
      for i = 1, list.n - 1, 2 do
        if type(list[i]) == "number" and B ~= nil then B.keep_extra(list[i], list[i + 1]) end
      end
    end,
  }

  local function register(TL)
    TL.extra_names(S.EXTRA_NAMES)
    TL.set_namer(miximax_set_name)
    TL.delete_watcher(miximax_delete)
    local ok, why = TL.field(S.FIELD, { collect = field_call("collect"), collect_many = field_call("collect_many"),
      apply = field_call("apply"), default = field_call("default"), leave = field_call("leave"),
      begin = field_call("begin"), finish = field_call("finish"),
      unfinished = field_call("unfinished"), undressed = field_call("undressed"), holds = field_call("holds") })
    if not ok then VictoryRoadDeluxe.card_builds.log("team loadout field not registered:", tostring(why)) end
  end

  if VRFW.team_loadout_setup ~= nil then
    register(VRFW.team_loadout_setup)
  else
    VRFW.team_loadout_queue = VRFW.team_loadout_queue or {}
    table.insert(VRFW.team_loadout_queue, register)
  end
end
