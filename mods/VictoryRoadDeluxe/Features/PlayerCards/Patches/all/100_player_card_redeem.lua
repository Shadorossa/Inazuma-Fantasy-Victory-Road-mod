-- lua_patch.scope: used
-- Player cards: the redemption South Cirrus calls (docs/mods/victoryroaddeluxe-player-cards.md §4). A kept card signs
-- its player as a won pachanga does: at the level the caller gives (the pachanga's), his card's own rarity and default
-- set, source «scouted»; the card's price ([config.player_cards]) is charged first. The card leaves the store before the
-- signing, so the join never converts it; it is kept again when the payment or the signing fails.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.PlayerCards = VictoryRoadDeluxe.PlayerCards or {}
if VictoryRoadDeluxe.PlayerCards.redeem == nil then
  local C = {
    TAKE = VRFW.commands.VICTORYROADDELUXE_PLAYER_CARD_TAKE,   -- (card) -> price, currency; nil, why
    PUT = VRFW.commands.VICTORYROADDELUXE_PLAYER_CARD_PUT,     -- (card) -> true
    SOURCE_SCOUTED = 2,                                         -- CMND_ADD_PARTY argument 17 (docs/framework/recruit.md §1)
  }
  local log = VRFW.logger.new("VictoryRoadDeluxe player cards")

  --- Redeems kept card `card` for its player at `level` (a menu of a loaded save where a signing is safe, VRFW.obtained_menus
  --- .has); answers the new handle, or nil and why: "not_held", "price" (short of the currency), "refused"
  --- (the payment), or the signing's why ("owned", "bank_full", "refused").
  function VictoryRoadDeluxe.PlayerCards.redeem(card, level)
    card = VRFW.ids.unsigned(tonumber(card) or 0)
    local price, currency = VRFW.host.command(C.TAKE, card)
    if type(price) ~= "number" then
      return nil, "not_held"
    end
    local item = VRFW.crc32(tostring(currency))
    if price > 0 then
      local paid, why = VRFW.recruit.charge(item, price)
      if not paid then
        VRFW.host.command(C.PUT, card)
        log("card", card, "not redeemed: payment", tostring(why))
        return nil, why == "short" and "price" or "refused"
      end
    end
    local hdl, why = VRFW.recruit.sign(card, level, nil, C.SOURCE_SCOUTED)
    if hdl == nil then
      VRFW.recruit.give(item, price)
      VRFW.host.command(C.PUT, card)
      log("card", card, "not redeemed: signing", tostring(why), "- price given back")
      return nil, why
    end
    VRFW.host.command(VRFW.commands.SYSTEM_AUTO_SAVE)
    log("card", card, "redeemed at level", level, "for", price, currency, "handle", hdl)
    return hdl
  end
end
