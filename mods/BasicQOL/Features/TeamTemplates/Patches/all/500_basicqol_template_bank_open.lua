-- lua_patch.scope: lazy
-- The team template bank opened from a menu (BasicQOL's screen basicqol_template_bank_menu, Menus/template_bank): the
-- team dock (R3 / N) and the free match's team list open it, wait for it and read the pick; its layout and parameter
-- names: BasicQOL's options.toml [config.template_bank] (docs/mods/basicqol.md B4).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.template_bank == nil then
  local B = {
    MOD = "BasicQOL", CONFIG = "template_bank.",
    INFO = VRFW.crc32("CMND_BASICQOL_TEMPLATE_INFO"),         -- -> usable, template count, slot
    BASE_GUIDE = VRFW.crc32("mainmenu01_06_base_button_guide"), -- the owner menu's button guide, handed to the bank
    USE = VRFW.crc32("CMND_BASICQOL_TEMPLATE_USE"),           -- (template, owner, 1 = online squad) -> team set
    LET_GO = VRFW.crc32("CMND_BASICQOL_TEMPLATE_LET_GO"),     -- (owner): its template may leave its dock again
    OF_DOCK = VRFW.crc32("CMND_BASICQOL_TEMPLATE_OF_DOCK"),   -- (team set) -> the template that dock holds
    ACTIVE_SET = VRFW.crc32("CMND_GET_VS_USE_TEAM_SET"),      -- -> the team set of the team that plays
    CURSOR = VRFW.crc32("cmn05_01_cursor"),
    SOUND_OPEN = VRFW.crc32("sy0000"),
    SOUND_REFUSED = VRFW.crc32("sy0003"),
    REFUSED_TEXT = { [4] = "basicqol_template_refused_busy" },   -- refusal code of CMND_BASICQOL_TEMPLATE_USE -> text row
    REFUSED_TEXT_OTHER = "basicqol_template_refused_error",
  }
  local log = nil

  local function Log(...)
    log = log or VRFW.logger.new("BasicQOL template bank, opener")
    log(...)
  end

  local function config(key, kind)
    return VRFW.host.config(B.MOD, B.CONFIG .. key, kind)
  end

  local function up(menu)
    return VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, menu) == true
      or VRFW.host.command(VRFW.commands.IS_OPENING_MENU_OBJECT, menu) == true
  end

  --- How many templates the save has while the bank can be used (a slot 2+ save outside the blocked modes); nil
  --- otherwise. Call only from OnInit, Step or another callback.
  function B.count()
    local usable, count = VRFW.host.command(B.INFO)
    if usable ~= true or type(count) ~= "number" or count < 1 then
      return nil
    end
    return count
  end

  --- BasicQOL.template_bank.open({shown, active, guide_owner, pick_only}): opens the bank over the calling menu on
  --- template `shown` with `active` marked (0 = none) and waits inside the caller's coroutine until it closes. Answers
  --- the template picked (nil for Back or when it did not open) and whether it wrote a template (a paste, an import, a
  --- delete or a move). `guide_owner` = the menu whose button guide the bank writes (cleared first; nil = the bank's
  --- own guide): the caller writes its keys back after. `pick_only` = only Accept and the pages (no copy, file,
  --- delete or move). Call only from a coroutine of a callback.
  function B.open(o)
    local count = B.count()
    if count == nil then
      return nil, false
    end
    local menu, result, changed = VRFW.crc32(config("menu", "string")), VRFW.crc32(config("result_param", "string")),
      VRFW.crc32(config("changed_param", "string"))
    local open_wait = config("open_wait", "number")
    VRFW.param.replace(config("shown_param", "string"), o.shown or 1)
    VRFW.param.replace(config("active_param", "string"), o.active or 0)
    VRFW.param.replace(config("pick_only_param", "string"), o.pick_only and 1 or 0)
    VRFW.param.clear(result)
    VRFW.param.clear(changed)
    if o.guide_owner ~= nil then
      VRFW.host.menu_command(VRFW.commands.GUIDE_RESET, o.guide_owner, B.BASE_GUIDE, 0)
      VRFW.param.replace(VRFW.menu_keys.GUIDE_OWNER, o.guide_owner)
    end
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    local waited = 0
    while not up(menu) and waited < open_wait do
      waited = waited + 1
      coroutine.yield()
    end
    local opened = up(menu)
    while up(menu) do
      coroutine.yield()
    end
    VRFW.param.clear(VRFW.menu_keys.GUIDE_OWNER)
    local pick = math.floor(tonumber(VRFW.param.take(result)) or 0)
    local wrote = tonumber(VRFW.param.take(changed)) == 1
    Log(opened and "closed" or "never came up", "after", waited, "frames to open, pick", pick,
      wrote and "(a template was written)" or "")
    return opened and pick >= 1 and pick <= count and pick or nil, opened and wrote
  end

  --- The refusal of template `template` (code of CMND_BASICQOL_TEMPLATE_USE): the refused sound and its notice, with
  --- the input of menu `menu` off while the notice is up. Call only from a coroutine of a callback.
  function B.refuse(template, code, menu)
    Log("template", template, "refused, code", tostring(code))
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, B.SOUND_REFUSED)
    local text = VRFW.host.text(B.REFUSED_TEXT[code] or B.REFUSED_TEXT_OTHER)
    if text ~= "" then
      VRFW.menu_input.set(menu, false)
      VRFW.question.notice(text)
      VRFW.menu_input.set(menu, true)
    end
  end

  --- BasicQOL.template_bank.pick_own_team({menu, owner, guide_owner}): the bank in place of the game's list of docks of
  --- menu `menu` (its OpenSubWinTeamDock), to pick the team that plays; call it only while count() answers. A pick puts
  --- the template into a dock (kept for `owner` meanwhile) and goes through the menu's own CallbackCloseTeamDockSubWin,
  --- which gives back its input, cursor and keys and makes that dock the team that plays; Back and an empty template keep the team. Answers
  --- the template that plays now, nil when it did not change. Call only from a coroutine of a callback.
  function B.pick_own_team(o)
    local active = VRFW.host.command(B.OF_DOCK, VRFW.host.command(B.ACTIVE_SET))
    active = type(active) == "number" and active or 0
    -- as the game's list opens: the menu takes no key and its cursor goes
    VRFW.menu_input.set(o.menu, false)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, B.CURSOR, 0, false)
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, B.SOUND_OPEN)
    local picked = B.open({shown = math.max(active, 1), active = active, guide_owner = o.guide_owner, pick_only = true})
    local card = picked ~= nil and BasicQOL.template_cards.read(picked) or nil
    if picked ~= nil and (card == nil or #card.members == 0) then
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, B.SOUND_REFUSED)    -- an empty template plays no match
      picked = nil
    end
    local set, code
    if picked ~= nil then
      set, code = VRFW.host.command(B.USE, picked, o.owner, 0)
    end
    if type(set) ~= "number" then
      CallbackCloseTeamDockSubWin(-1)
      if picked ~= nil then
        B.refuse(picked, code, o.menu)
      end
      return nil
    end
    CallbackCloseTeamDockSubWin(set - VRFW.host.real_command(VRFW.commands.FIRST_DOCK_SET))
    -- the team that plays now points at that dock, which keeps the template there
    VRFW.host.command(B.LET_GO, o.owner)
    Log("template", picked, "plays (team set", set .. ")")
    return picked
  end

  --- Team template bank opener: count, open, pick_own_team and refuse.
  BasicQOL.template_bank = B
end
