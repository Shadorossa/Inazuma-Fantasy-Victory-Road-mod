-- The item card host of a screen that shows an item without a player (inventory, shops, received item lists); its
-- data: player_page_layout.toml [item_detail] and the card's place on this screen ([item_detail_places]).
@ITEMSPEC@
VictoryRoadDeluxe.PLAYER_PAGE_HOST = @ITEM_DETAIL_HOST@
VictoryRoadDeluxe.PLAYER_PAGE_HOST.menu = @MENU@
for key, value in pairs(@CARD_PLACE@) do
  VictoryRoadDeluxe.PLAYER_PAGE_HOST.item_card[key] = value
end
