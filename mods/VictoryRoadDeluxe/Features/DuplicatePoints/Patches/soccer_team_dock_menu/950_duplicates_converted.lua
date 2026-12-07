-- «Plantilla de equipo» pays the points of the released duplicate players and tells how many and what they paid (owner
-- 2026-11-29, docs/mods/victoryroaddeluxe-duplicate-points.md). VRFW's card box released the loose duplicate copies at
-- the slot's last read; Scripts/duplicate_points.lua answers what each pays ([config.duplicate_points]). Each currency
-- has its own paid mark (the last released copy it paid), so a full bag waits for the next visit and nothing is paid
-- twice; the OK window counts the copies every currency paid since the last window. The marks are slot data, kept with
-- the game save: the box forgets the paid copies only with the game write that carries them. It runs once per opening
-- of the menu, at its first step without a fade or a general window (VRFW.pending_notice.on_open): no menu poll.
if VRFW.host ~= nil and VRFW.pending_notice ~= nil and VRFW.recruit ~= nil and VRFW.save ~= nil and VRFW.save.open() ~= nil then
  local C = {
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,        -- (mod, path) -> the values of a config key (one per array item)
    IN_STORY = VRFW.commands.IN_STORY,
    DUE = VRFW.commands.VICTORYROADDELUXE_DUPLICATE_POINTS,       -- (after, upto) -> what the released copies pay
    PAID = VRFW.commands.VICTORYROADDELUXE_DUPLICATE_POINTS_PAID, -- (through) -> the paid number
    TEXT = "victoryroaddeluxe_duplicates_converted",       -- {count}, {points1}, {points2}, …
  }

  -- One line of this part's log.
  local log = VRFW.logger.new("VictoryRoadDeluxe duplicates converted")

  -- This mod's slot store: bound now to the mod of this file (VRFW.patch.file); it calls the engine only when used.
  local saved = VRFW.save.open()

  -- The values of [config.duplicate_points] `path` of this mod.
  local function config(path)
    return VRFW.host.command(C.CONFIG_GET, saved.id, "duplicate_points." .. path)
  end

  -- Text key `key` with {1}, {2}... filled from the arguments; nil when the text is missing.
  local function filled(key, ...)
    local text = VRFW.host.text(key)
    if text == "" then
      return nil
    end
    return VRFW.text_fold.fill_template(text, ...)
  end

  -- The OK window's text for the copies of `due`: how many and the points, no list (owner 2026-11-29).
  local function notice_text(due, currencies)
    local totals = {}
    for i, currency in ipairs(currencies) do totals[i] = math.floor(due.points[currency] or 0) end
    return filled(C.TEXT, due.count, table.unpack(totals))
  end

  -- Pays each currency the released copies after its own mark; answers the lowest mark (every currency paid up to it),
  -- or nil when a payment must wait.
  local function pay(key, currencies)
    local upto = nil
    for _, currency in ipairs(currencies) do
      local mark = key .. ".paid." .. currency
      local after = saved.get(mark, 0)
      local due = VRFW.host.command(C.DUE, after, 0)
      if type(due) ~= "table" then return nil end
      if due.through > after then
        local n = due.points[currency] or 0
        if n > 0 and not VRFW.recruit.give(VRFW.crc32(currency), n) then
          log("no room now for", n, currency)
          return nil
        end
        saved.set(mark, due.through)
        log("paid", n, currency, "for the released copies up to", due.through)
      end
      local paid = saved.get(mark, 0)
      upto = upto == nil and paid or math.min(upto, paid)
    end
    return upto
  end

  -- The waiting notice: 1, its text, the store key and the last copy it names; 0 otherwise.
  local function pending()
    if VRFW.online_play() or VRFW.host.command(C.IN_STORY) == true then
      return 0
    end
    local key = config("key")
    if type(key) ~= "string" then
      return 0
    end
    local currencies = { config("currencies") }
    local upto = pay(key, currencies)
    if upto == nil or upto <= 0 then
      return 0
    end
    -- the paid copies leave the box's record with the next game write, which carries the marks
    VRFW.host.command(C.PAID, upto)
    local shown = saved.get(key .. ".shown", 0)
    if upto <= shown then
      return 0
    end
    local due = VRFW.host.command(C.DUE, shown, upto)
    if type(due) ~= "table" or due.count == 0 then
      return 0
    end
    local text = notice_text(due, currencies)
    if text == nil then
      return 0
    end
    return 1, text, key, upto
  end

  local source = {
    pending = pending,
    take = function()
      return true
    end,
    open = function(_, text, key, upto)
      saved.set(key .. ".shown", upto)
      log("notice shown: released copies up to", upto)
      return function() VRFW.question.notice(text) end
    end,
    log = log,
  }

  VRFW.pending_notice.on_open("VictoryRoadDeluxe.duplicates_converted", source)
end
