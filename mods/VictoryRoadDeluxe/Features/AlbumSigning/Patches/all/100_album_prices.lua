-- lua_patch.scope: used

-- The album price of a player (Scripts/album_price.lua) in VRFW.album_prices (docs/framework/album.md): the price
-- BasicQOL's album recruiting (BasicQOL.AlbumRecruit) charges while VictoryRoadDeluxe is loaded. VictoryRoadDeluxe has
-- no album action of its own (owner 2026-12-04: one album recruit, BasicQOL's).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.album_prices == nil then
  local PRICES = VRFW.commands.VICTORYROADDELUXE_ALBUM_PRICES  -- (level, "rarity:card,...") -> counts

  -- The album prices of `rows` at `level` in one command: { count per row } in the album action's currency; false and
  -- the reason when the script cannot price them (the signing is refused).
  function VictoryRoadDeluxe.album_prices(rows, level)
    local keys = {}
    for k, row in ipairs(rows) do
      keys[k] = string.format("%.0f:%.0f", tonumber(row.rarity) or 0, row.param)
    end
    return VRFW.host.command(PRICES, level, table.concat(keys, ","))
  end

  VRFW.album_prices = VRFW.album_prices or {}
  table.insert(VRFW.album_prices, VictoryRoadDeluxe.album_prices)
end
