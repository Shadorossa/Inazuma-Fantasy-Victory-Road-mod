-- The item card's shared spec: its data commands and the look of its pages; its data: player_page_layout.toml [item_card].
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.PLAYER_PAGE_ITEM_SPEC = @ITEM_CARD_SPEC@
