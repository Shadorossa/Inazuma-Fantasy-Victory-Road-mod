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

  --- Team template bank opener: count, open and refuse.
  BasicQOL.template_bank = B
end
