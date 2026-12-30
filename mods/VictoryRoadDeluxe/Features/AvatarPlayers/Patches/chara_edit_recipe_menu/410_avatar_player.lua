-- Avatar attribute screen: «Save as player» makes the avatar being edited a player of the club
-- (docs/mods/victoryroaddeluxe-avatar-players.md). The editor's parts are written to the saved editor entry first, as the
-- screen's own «Código de avatar» does; the script (Scripts/avatar_players.lua) keeps the look, then the player signs.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VRFW.host ~= nil and VictoryRoadDeluxe.avatar_player == nil then
  local COMMAND = "CMND_VICTORYROADDELUXE_AVATAR_PLAYER_"
  local K = {
    FUNCTION = VRFW.crc32("victoryroaddeluxe_avatar_player_save"),
    MENU = VRFW.name_ids.chara_edit_recipe_menu,
    PLAN = VRFW.crc32(COMMAND .. "PLAN"),
    KEEP = VRFW.crc32(COMMAND .. "KEEP"),
    DROP = VRFW.crc32(COMMAND .. "DROP"),
    UPDATE_PARTS = VRFW.commands.UPDATE_CHARA_EDIT_PARTS_PARAM,   -- menu (mode id): the editor's parts into the saved entry
    PARTS_DONE = VRFW.commands.CHARA_EDIT_PARTS_DONE,             -- menu () -> true once that write is done
    SOUND = VRFW.commands.SND_PLAY_SE,
    SE_DECIDE = VRFW.name_ids.sy0000,
    SE_REFUSED = VRFW.name_ids.sy0003,
  }
  -- the reasons with a notice of their own; any other shows «fail»
  local SHOWN = {no_name = true, full = true, bank_full = true}
  local F = {}
  VictoryRoadDeluxe.avatar_player = F
  local log = VRFW.logger.new("VictoryRoadDeluxe avatar player")

  -- The text of row `key` with {1} filled with `value`.
  local function text(key, value)
    return VRFW.text_fold.fill_template(VRFW.host.text("victoryroaddeluxe_avatar_player_" .. key), value)
  end

  -- The editor's mode id of the avatar being edited (the retail editor helpers of this script); nil when there is none.
  local function edited()
    local editor = rawget(_ENV, "CHARA_EDIT_MENU")
    if type(editor) ~= "table" then return nil end
    local handle = editor.GetTempEditCharaStHdl()
    local mode = editor.GetCharaEditModeId(handle)
    if type(mode) ~= "number" or mode == 0 then return nil end
    return mode
  end

  -- Writes the editor's parts to the saved entry of `mode`; whether the game did so within
  -- options.toml [config.avatar_players] parts_write_seconds.
  local function parts_written(mode)
    local wait = VRFW.key_repeat.wait_seconds(VRFW.host.config("VictoryRoadDeluxe", "avatar_players.parts_write_seconds", "number"))
    VRFW.host.menu_command(K.UPDATE_PARTS, mode)
    wait:start()
    while VRFW.host.menu_command(K.PARTS_DONE) ~= true do
      if wait:over() then return false end
      coroutine.yield()
    end
    return true
  end

  -- Logs the reason, plays the refusal sound and shows its notice.
  local function refuse(why)
    log("not saved:", tostring(why))
    VRFW.host.command(K.SOUND, K.SE_REFUSED)
    VRFW.question.notice(text(SHOWN[why] and why or "fail"))
  end

  -- Keeps the look for the planned card and, for a new player, signs the card; true, or false and why.
  local function save(mode, plan)
    local kept, why = VRFW.host.command(K.KEEP, mode, plan.card)
    if kept ~= true then return false, why end
    if plan.known then return true end
    local handle, refused = VRFW.recruit.sign(plan.card, plan.level)
    if handle == nil then
      VRFW.host.command(K.DROP, plan.card)
      return false, refused
    end
    return true
  end

  --- Asks, then makes the avatar being edited a player of the club or changes the look of the one with his name.
  function F.save()
    local mode = edited()
    if mode == nil then return refuse("no avatar in the editor") end
    if not parts_written(mode) then return refuse("the editor did not write its parts") end
    local plan, why = VRFW.host.command(K.PLAN, mode)
    if type(plan) ~= "table" then return refuse(why) end
    VRFW.host.command(K.SOUND, K.SE_DECIDE)
    if not VRFW.question.ask(text(plan.known and "ask_known" or "ask_new", plan.name)) then return end
    local saved, reason = save(mode, plan)
    if not saved then return refuse(reason) end
    VRFW.host.command(VRFW.recruit.C.AUTO_SAVE)
    VRFW.question.notice(text(plan.known and "done_known" or "done_new", plan.name))
  end

  VRFW.host.on("chara_edit_recipe_menu", "OnFunction", {id = "VictoryRoadDeluxe.avatar_player", phase = "around", fn = function(nxt, a1, ...)
    if a1 ~= K.FUNCTION then return nxt(a1, ...) end
    local ok, err = pcall(VRFW.menu_input.while_off, K.MENU, F.save)
    if not ok then refuse("error: " .. tostring(err)) end
  end})
end
