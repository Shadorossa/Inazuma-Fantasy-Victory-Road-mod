-- «Plantilla de equipo» pays the points of the released duplicate players and tells how many and what they paid (owner
-- 2026-11-29, docs/mods/victoryroaddeluxe-duplicate-points.md). VRFW's duplicate release took the loose duplicate copies at
-- the slot's last read; Scripts/duplicate_points.lua answers what each pays ([config.duplicate_points]). Each currency
-- has its own paid mark (the last released copy it paid), so a full bag waits for the next visit and nothing is paid
-- twice; the OK window counts the copies every currency paid since the last window. The marks are slot data, kept with
-- the game save: the release forgets the paid copies only with the game write that carries them. It runs once per opening
-- of the menu, at its first step without a fade or a general window (VRFW.pending_notice.on_open): no menu poll.
if VRFW.host ~= nil and VRFW.pending_notice ~= nil and VRFW.recruit ~= nil and VRFW.save ~= nil and VRFW.save.open() ~= nil then
  local C = {
    IN_STORY = VRFW.commands.IN_STORY,
    DUE = VRFW.commands.VICTORYROADDELUXE_DUPLICATE_POINTS,       -- (after, upto) -> what a page of the released copies pays
    PAID = VRFW.commands.VICTORYROADDELUXE_DUPLICATE_POINTS_PAID, -- (through) -> the paid number
    ITEM_PARAM = VRFW.commands.GET_ITEM_PARAM,         -- (item, field) -> the item's field
    ITEM_NAME_FIELD = 0,                                -- GET_ITEM_PARAM field: the item's own name
    TEXT = "victoryroaddeluxe_duplicates_converted",       -- {count}, {the points list}
    POINTS = "victoryroaddeluxe_duplicates_points",        -- {points}, {currency name}: one entry of the list
    LIST_COMMA = "victoryroaddeluxe_duplicates_list_comma",  -- between two entries of the list
    LIST_AND = "victoryroaddeluxe_duplicates_list_and",      -- before the last entry of the list
  }

  -- One line of this part's log.
  local log = VRFW.logger.new("VictoryRoadDeluxe duplicates converted")

  -- This mod's slot store: bound now to the mod of this file (VRFW.patch.file); it calls the engine only when used.
  local saved = VRFW.save.open()

  -- The values of [config.duplicate_points] `path` of this mod; nil (logged once) when missing.
  local function config(path)
    return VRFW.host.config_or_warn(saved.id, "duplicate_points." .. path)
  end

  -- Text key `key` with {1}, {2}... filled from the arguments; nil when the text is missing.
  local function filled(key, ...)
    local text = VRFW.host.text(key)
    if text == "" then
      return nil
    end
    return VRFW.text_fold.fill_template(text, ...)
  end

  -- The game's own name of item `currency` (an item key); nil when the game has none.
  local function currency_name(currency)
    local name = VRFW.host.command(C.ITEM_PARAM, VRFW.crc32(currency), C.ITEM_NAME_FIELD)
    if type(name) ~= "string" or name == "" then
      return nil
    end
    return name
  end

  -- `parts` joined as a sentence list: "a", "a and b", "a, b and c" in the game's language; nil when there is no part
  -- or a joiner text is missing.
  local function sentence_list(parts)
    local comma, final = filled(C.LIST_COMMA), filled(C.LIST_AND)
    if #parts == 0 or comma == nil or final == nil then
      return nil
    end
    if #parts == 1 then
      return parts[1]
    end
    return table.concat(parts, comma, 1, #parts - 1) .. final .. parts[#parts]
  end

  -- The OK window's text for the copies of `due`: how many and the points of each currency of the list, no players
  -- (owner 2026-11-29); nil, logged, when a text or a currency name is missing.
  local function notice_text(due, currencies)
    local parts = {}
    for i, currency in ipairs(currencies) do
      local name = currency_name(currency)
      local part = name and filled(C.POINTS, math.floor(due.points[currency] or 0), name)
      if part == nil then
        log("no notice: no name or points text for currency", currency)
        return nil
      end
      parts[i] = part
    end
    local list = sentence_list(parts)
    if list == nil then
      log("no notice: no currency or a list joiner text is missing")
      return nil
    end
    return filled(C.TEXT, due.count, list)
  end

  -- What every released copy numbered after `after` (up to `upto` when above 0) pays: { through, count, points }, its
  -- pages added up; nil when a page is not answered.
  local function due_of(after, upto)
    local sum = { through = after, count = 0, points = {} }
    repeat
      local page = VRFW.host.command(C.DUE, sum.through, upto)
      if type(page) ~= "table" then
        return nil
      end
      sum.through, sum.count = page.through, sum.count + page.count
      for currency, n in pairs(page.points) do
        sum.points[currency] = (sum.points[currency] or 0) + n
      end
    until not page.more
    return sum
  end

  -- Pays each currency the released copies after its own mark; answers the lowest mark (every currency paid up to it),
  -- or nil when a payment must wait.
  local function pay(key, currencies)
    local upto = nil
    for _, currency in ipairs(currencies) do
      local mark = key .. ".paid." .. currency
      local after = saved.get(mark, 0)
      local due = due_of(after, 0)
      if due == nil then return nil end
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
    -- the paid copies leave the release's record with the next game write, which carries the marks
    VRFW.host.command(C.PAID, upto)
    local shown = saved.get(key .. ".shown", 0)
    if upto <= shown then
      return 0
    end
    local due = due_of(shown, upto)
    if due == nil or due.count == 0 then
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
