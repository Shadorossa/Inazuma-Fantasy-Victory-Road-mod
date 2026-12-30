-- lua_patch.scope: lazy
-- VRFW › shop locks, menu side: the one answer to «may this shop open now?» for every way a menu opens a shop (a press
-- on its Market bar, BasicQOL's L2 / R2 shop switch). A shop is locked while its VRFW.Shop.MarketBar `[add.lock]`
-- holds (the declaring mod has no folder `needs_folder`, resolved by the item build): it does not open, a press says
-- the lock's text (docs/framework/shop-market-bars.md).
if VRFW.shop_lock == nil then
  local K = {
    SOUND_REFUSE = VRFW.crc32("sy0003"),   -- the retail «not possible» sound
  }
  local locks = nil   -- shop id -> the text key of its lock (this VM, read on first use)
  local market = {}   -- shop id -> true: it has a bar on the Market (read with the locks)
  local log = VRFW.logger.new("VRFW shop lock")

  local function read()
    locks = {}
    local count = VRFW.host.command(VRFW.commands.VRFW_REG_COUNT, "shop")
    if type(count) ~= "number" then return end
    for i = 0, count - 1 do
      local _, id, _, _, _, _, _, _, _, market_art, _, market_lock = VRFW.host.command(VRFW.commands.VRFW_REG_GET, "shop", i)
      local shop = VRFW.ids.unsigned_or(id, nil)
      if shop ~= nil and type(market_art) == "number" and market_art ~= 0 then
        market[shop] = true
        if type(market_lock) == "string" and market_lock ~= "" then
          locks[shop] = market_lock
        end
      end
    end
  end

  --- The text key of shop `shop`'s lock (a shop id), nil when the shop may open.
  function K.locked(shop)
    if locks == nil then read() end
    return locks[VRFW.ids.unsigned_or(shop, nil) or -1]
  end

  --- Whether shop `shop` (a shop id) has an open bar on the Market: the player can enter it at any time.
  function K.on_market(shop)
    if locks == nil then read() end
    shop = VRFW.ids.unsigned_or(shop, nil) or -1
    return market[shop] == true and locks[shop] == nil
  end

  --- When shop `shop` is locked: the refuse sound and the lock's text in an OK window (waits for it), and true; the
  --- caller does not open the shop. False when the shop may open.
  function K.refuse(shop)
    local text_key = K.locked(shop)
    if text_key == nil then return false end
    log("shop", string.format("0x%08X", VRFW.ids.unsigned_or(shop, 0)), "is locked:", text_key)
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, K.SOUND_REFUSE)
    local text = VRFW.host.command(VRFW.commands.TEXT_GET, VRFW.crc32(text_key))
    if type(text) == "string" and text ~= "" then
      VRFW.question.notice(text)
    else
      log("no text row for", text_key)
    end
    return true
  end

  --- Internal: the shop locks of this VM.
  VRFW.shop_lock = K
end
