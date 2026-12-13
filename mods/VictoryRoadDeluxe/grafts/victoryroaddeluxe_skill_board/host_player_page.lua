-- The player page host of the skill board: the header row and the white card of the right page; its data:
-- skill_board_layout.toml [player_page], the radar's layers the board's [radar]. The board picks the card for what it
-- shows (Board.page_card, parts/detail.lua).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
local host = @PLAYER_PAGE_HOST@
local radar = @RADAR@
host.graph, host.radar = radar.base, radar.graph
host.card = host.cards.idle
VictoryRoadDeluxe.PLAYER_PAGE_HOST = host
