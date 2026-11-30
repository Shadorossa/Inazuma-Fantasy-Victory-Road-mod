-- The player page host of the skill board: the header row and the white card of the right page; its data:
-- skill_board_layout.toml [player_page], the radar's layers the board's [radar]. The board picks the card for what it
-- shows (Board.page_card, parts/detail.lua) and answers whether a panel of its own draws on the radar.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
local host = @PLAYER_PAGE_HOST@
local radar = @RADAR@
host.graph, host.radar = radar.base, radar.graph
host.card = host.cards.idle
function host.keep_radar()
  local board = VictoryRoadDeluxe.skill_board_screen
  return type(board) == "table" and type(board.radar_shown) == "function" and board.radar_shown() == true
end
VictoryRoadDeluxe.PLAYER_PAGE_HOST = host
