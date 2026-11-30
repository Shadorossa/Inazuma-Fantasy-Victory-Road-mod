-- «Plantilla de equipo» pays the points of the save's former spirits and tells it once (owner 2026-11-28). Migration
-- 1401 counted and removed the spirits and left their totals in this mod's slot store; [config.spirit_conversion]
-- names the currencies paid and the store key. Each currency is paid once (its own paid mark, so a full bag waits for
-- the next visit); the OK window comes once every currency is paid. The marks are slot data, kept with the game save.
if VRFW.host ~= nil and VRFW.pending_notice ~= nil and VRFW.recruit ~= nil and VRFW.save ~= nil and VRFW.save.open() ~= nil then
  local C = {
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,   -- (mod, path) -> the values of a config key (one per array item)
    TEXT_GET = VRFW.commands.TEXT_GET,
    IN_STORY = VRFW.commands.IN_STORY,
    TEXT = "victoryroaddeluxe_spirits_converted",  -- {spirits} = the spirits, {points} = the points of each currency
  }

  local logger
  -- One line of this part's log.
  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe spirits converted")
    logger(...)
  end

  -- This mod's slot store: bound now to the mod of this file (VRFW.patch.file); it calls the engine only when used.
  local saved = VRFW.save.open()

  -- The values of [config.spirit_conversion] `path` of this mod.
  local function config(path)
    return VRFW.host.command(C.CONFIG_GET, saved.id, "spirit_conversion." .. path)
  end

  -- The waiting notice: 1 and its text once every currency is paid and the notice was not shown; 0 otherwise.
  local function pending()
    if VRFW.online_play() or VRFW.host.command(C.IN_STORY) == true then
      return 0
    end
    local key = config("key")
    if type(key) ~= "string" then
      return 0
    end
    local spirits, points = saved.get(key .. ".spirits", 0), saved.get(key .. ".points", 0)
    if spirits <= 0 or saved.get(key .. ".shown", 0) >= spirits then
      return 0
    end
    for _, currency in ipairs({ config("currencies") }) do
      local mark = key .. ".paid." .. currency
      local due = points - saved.get(mark, 0)
      if due > 0 then
        if not VRFW.recruit.give(VRFW.crc32(currency), due) then
          log("no room now for", due, currency)
          return 0
        end
        saved.set(mark, points)
        log("paid", due, currency)
      end
    end
    local text = VRFW.host.command(C.TEXT_GET, VRFW.crc32(C.TEXT))
    if type(text) ~= "string" or text == "" then
      log("text", C.TEXT, "missing")
      return 0
    end
    text = text:gsub("{spirits}", tostring(math.floor(spirits))):gsub("{points}", tostring(math.floor(points)))
    return 1, text, key, spirits
  end

  local source = {
    pending = pending,
    take = function()
      return true
    end,
    open = function(_, text, key, spirits)
      saved.set(key .. ".shown", spirits)
      log("notice shown:", spirits, "spirit(s)")
      return function() VRFW.question.notice(text) end
    end,
    log = log,
  }

  VRFW.pending_notice.on_open("VictoryRoadDeluxe.spirits_converted", source)
end
