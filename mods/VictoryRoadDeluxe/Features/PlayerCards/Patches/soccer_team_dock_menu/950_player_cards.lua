-- Player cards in «Plantilla de equipo» (docs/mods/victoryroaddeluxe-player-cards.md §3, §5): the «Espíritu» row stays
-- as «Ficha de jugador» (VRFW.spirit_list_view: it opens the spirit list with the kept cards), and the cards whose
-- player joined the club another way pay their share here, with one OK window per batch. The payment runs once per
-- opening of the menu, at its first step without a fade or a general window (VRFW.pending_notice.on_open): no poll.
if VRFW.spirit_list_view ~= nil then
  VRFW.spirit_list_view.register({
    id = "VictoryRoadDeluxe.player_cards",
    row_name = VRFW.crc32("VictoryRoadDeluxe.PlayerCardRow"),
    row_help = VRFW.crc32("VictoryRoadDeluxe.PlayerCardRowHelp"),
  })
end

if VRFW.host ~= nil and VRFW.pending_notice ~= nil and VRFW.recruit ~= nil and VRFW.save ~= nil and VRFW.save.open() ~= nil then
  local C = {
    IN_STORY = VRFW.commands.IN_STORY,
    CONVERTED = VRFW.commands.VICTORYROADDELUXE_PLAYER_CARDS_CONVERTED,   -- (after) -> { through, count, points, currency }
    TEXT = "VictoryRoadDeluxe.PlayerCardsConverted",                     -- {1} cards, {2} points
    PAID_KEY = "player_cards.converted_paid",                            -- the last converted entry paid (this file's key)
  }
  local log = VRFW.logger.new("VictoryRoadDeluxe player cards")
  local saved = VRFW.save.open()

  -- Pays the converted cards after the paid mark; the waiting notice: 1, its text, the new mark; 0 otherwise.
  local function pending()
    if VRFW.online_play() or VRFW.host.command(C.IN_STORY) == true then
      return 0
    end
    local after = math.floor(tonumber(saved.get(C.PAID_KEY, 0)) or 0)
    local due = VRFW.host.command(C.CONVERTED, after)
    if type(due) ~= "table" or due.count == 0 or due.through <= after then
      return 0
    end
    -- the notice's text first: nothing is paid that the player is not told about
    local text = VRFW.host.text(C.TEXT)
    if text == "" then
      log.warn("text", C.TEXT, "is missing: the", due.count, "converted card(s) up to", due.through, "are not paid")
      return 0
    end
    if due.points > 0 and not VRFW.recruit.give(VRFW.crc32(due.currency), due.points) then
      log("no room now for", due.points, due.currency)
      return 0
    end
    saved.set(C.PAID_KEY, due.through)
    log("paid", due.points, due.currency, "for", due.count, "converted card(s) up to", due.through)
    return 1, VRFW.text_fold.fill_template(text, due.count, due.points)
  end

  VRFW.pending_notice.on_open("VictoryRoadDeluxe.player_cards_converted", {
    pending = pending,
    take = function()
      return true
    end,
    open = function(_, text)
      return function() VRFW.question.notice(text) end
    end,
    log = log,
  })
end
