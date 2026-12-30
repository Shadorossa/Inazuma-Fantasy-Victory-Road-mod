-- The «Diario» card on the main menu (daily_card.toml, a small card of VRFW.title_cards): R1 / E or a click opens the daily
-- board's screen (docs/framework/daily-board.md), which shows the day's points and the time left. The ring in its picture is the missions done today.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.daily_card == nil then
  local ID = "VictoryRoadDeluxe.daily"   -- the board (daily.toml) and the card
  local RING_PARTS = 6                   -- the parts of the ring: the missions of a day (daily.toml `tiers`)
  VictoryRoadDeluxe.daily_card = ID
  VRFW.title_cards.add({
    id = ID,
    layer = "victoryroaddeluxe_daily_card",
    small = true,
    atlas = "#/menu/55_information/info01/victoryroaddeluxe_daily_card/victoryroaddeluxe_daily_card.g4tx",
    picture = function()                 -- one picture per number of missions done
      return "victoryroaddeluxe_daily_card_picture_" .. math.min(VRFW.daily_board.done(ID), RING_PARTS)
    end,
    word = "victoryroaddeluxe_daily_word",
    word_atlas = "#/menu/55_information/info01/victoryroaddeluxe_daily_card/<LG>/victoryroaddeluxe_daily_word.g4tx",
    key = "CMD_FUNCR1",
    key_side = "right",
    press = "victoryroaddeluxe_daily_card_key",
    open = function()
      VRFW.title_row.open_menu(VRFW.daily_board.choose(ID))
    end,
  })
end
