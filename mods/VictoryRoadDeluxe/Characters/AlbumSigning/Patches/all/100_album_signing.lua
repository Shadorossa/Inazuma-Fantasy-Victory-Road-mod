-- lua_patch.scope: used

-- The album signing: A on a player of the player album signs him for Friendship Points, Start signs the marked ones
-- together. A VRFW.album.recruit_action (docs/framework/album.md) in VRFW.album_actions; its price (Scripts/album_price.lua)
-- is also the album price in VRFW.album_prices that another album action charges.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.album_signing == nil then
  local A = {
    PRICES = VRFW.commands.VICTORYROADDELUXE_ALBUM_PRICES,          -- (level, "rarity:card,...") -> counts, atlas, sprite, item
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,                     -- (mod, path) -> the value of the mod's [config]
    SPIRITS_POLICY = VRFW.commands.VRFW_SPIRITS_POLICY,             -- () -> to_bank, hide_sections, one_card_per_player
  }

  -- The album prices of `rows` at `level` in one command: { count per row }, the currency's icon atlas, its sprite, its
  -- item id (nil = signing is free).
  local function prices(rows, level)
    local keys = {}
    for k, row in ipairs(rows) do
      keys[k] = string.format("%.0f:%.0f", tonumber(row.rarity) or 0, row.param)
    end
    return VRFW.host.command(A.PRICES, level, table.concat(keys, ","))
  end

  A.action = VRFW.album.recruit_action({
    id = "VictoryRoadDeluxe.Recruit",
    texts = {
      guide = "VictoryRoadDeluxe.album_guide",
      marked = "VictoryRoadDeluxe.album_recruit_marked",
      ask = "VictoryRoadDeluxe.album_ask_price",
      poor = "VictoryRoadDeluxe.album_not_enough",
      owned = "VictoryRoadDeluxe.album_owned",
      full = "VictoryRoadDeluxe.album_full",
      failed = "VictoryRoadDeluxe.album_failed",
      ask_many = "VictoryRoadDeluxe.album_ask_many",
      poor_many = "VictoryRoadDeluxe.album_not_enough_many",
      full_many = "VictoryRoadDeluxe.album_full_many",
      failed_many = "VictoryRoadDeluxe.album_failed_many",
      partial = "VictoryRoadDeluxe.album_partial",
    },
    -- Offered in every save but a mode's own slot (VictoryRoadDeluxe.in_mode_slot, the Recruitment folders).
    on = function()
      return not (VictoryRoadDeluxe.in_mode_slot ~= nil and VictoryRoadDeluxe.in_mode_slot())
    end,
    -- [config.album] join_level (the row team_average_level replaces it with the team's level for every signing:
    -- VRFW.recruit.join_level).
    join_level = function()
      return tonumber((VRFW.host.command(A.CONFIG_GET, "VictoryRoadDeluxe", "album.join_level"))) or 1
    end,
    prices = prices,
    one_card_per_player = function()
      local _, _, one_card = VRFW.host.command(A.SPIRITS_POLICY)
      return one_card == true
    end,
    log = "album signing",
  })
  VictoryRoadDeluxe.album_signing = A

  VRFW.album_actions = VRFW.album_actions or {}
  table.insert(VRFW.album_actions, A.action)
  VRFW.album_prices = VRFW.album_prices or {}
  table.insert(VRFW.album_prices, prices)
end
