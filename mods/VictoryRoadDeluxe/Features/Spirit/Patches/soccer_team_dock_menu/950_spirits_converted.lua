-- «Plantilla de equipo» pays the points of the save's former spirits and tells it once (owner 2026-11-28). Migration
-- 1402 counted and removed the spirits and left their totals in this mod's slot store; [config.spirit_conversion]
-- names the store key, [config.duplicate_points] the currencies paid. Each currency is paid once (its own paid mark, so a full bag waits for
-- the next visit); the OK window comes once every currency is paid. The marks are slot data, kept with the game save.
if VRFW.host ~= nil and VRFW.pending_notice ~= nil and VRFW.recruit ~= nil and VRFW.save ~= nil and VRFW.save.open() ~= nil then
  local C = {
    IN_STORY = VRFW.commands.IN_STORY,
    TEXT = "vrfw_spirits_converted",  -- {spirits} = the spirits, {points} = the points of each currency
  }

  -- One line of this part's log.
  local log = VRFW.logger.new("VictoryRoadDeluxe spirits converted")

  -- This mod's slot store: bound now to the mod of this file (VRFW.patch.file); it calls the engine only when used.
  local saved = VRFW.save.open()

  -- The values of [config.spirit_conversion] `path` of this mod; nil (logged once) when missing.
  local function config(path)
    return VRFW.host.config_or_warn(saved.id, "spirit_conversion." .. path)
  end

  -- The waiting notice: 1 and its text once every currency is paid and the notice was not shown; 0 otherwise.
  local function pending()
    if VRFW.online_play() or VRFW.host.command(C.IN_STORY) == true then
      return 0
    end
    local key = config("key")
    if type(key) ~= "string" then
      log.warn("[config.spirit_conversion] key is not a string: nothing is paid")
      return 0
    end
    local spirits, points = saved.get(key .. ".spirits", 0), saved.get(key .. ".points", 0)
    if spirits <= 0 or saved.get(key .. ".shown", 0) >= spirits then
      return 0
    end
    -- the notice's text first: nothing is paid that the player is not told about
    local text = VRFW.host.text(C.TEXT)
    if text == "" then
      log.warn("text", C.TEXT, "is missing: the points of", spirits, "spirit(s) are not paid")
      return 0
    end
    -- the currencies the duplicate copies pay ([config.duplicate_points] currencies)
    for _, currency in ipairs({ VRFW.host.config_or_warn(saved.id, "duplicate_points.currencies") }) do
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
    text = VRFW.text_fold.fill_template(text, math.floor(spirits), math.floor(points))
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
