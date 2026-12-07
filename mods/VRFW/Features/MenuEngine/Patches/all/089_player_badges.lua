-- lua_patch.scope: lazy

-- VRFW.player_badges: the per-player badge registry. A mod adds a provider with a badge to VRFW.player_badge_providers;
-- every player card the game draws (lists, team dock, line-up, bank) then shows the first badge that holds for its
-- player in the card's top-right corner (docs/framework/player-badges.md). Safe at load: no engine call.
-- A library: 089_player_badges_attach.lua makes the provider list and attaches the badges (B.attach) at the first menu
-- command of a VM that has a provider, so the other menus never load it.
if VRFW.player_badges == nil then
  local Cmd = VRFW.commands
  local Crc = VRFW.crc32
  -- The names the corner is drawn with; their hashes are taken at the first draw (B.ids), never at load.
  local NAMES = {
    CARD_TEXTURE = VRFW.atlases.CARD_BASES,   -- the card atlas: badge sprites join it
    CORNER_SLOT = "icon_lock01",          -- the sprite slot of the card's corner icon (the game's lock)
    CORNER_LARGE = "_icon_lock01",        -- the corner icon of the large card
    CORNER_SMALL = "_icon_lock02",        -- the corner icon of the small card
    SMALL_BASE = "_icon_chr_base_s01",    -- shown on the small card only
  }
  local B = {
    ids = nil,                             -- NAMES hashed, at the first draw
    badged = {},                           -- "layer:idx" -> true while a badge sprite sits in that card's corner
    sprite_ids = {},
  }
  --- Advanced: Namespace of the per-player badge registry (the providers live in VRFW.player_badge_providers).
  VRFW.player_badges = B

  local HOOK_OWNER = "VRFW.player_badges"
  local CARD_BY_STATUS, CARD_BY_PARAM = Cmd.FILL_PLAYER_CARD_BY_STATUS, Cmd.FILL_PLAYER_CARD
  local CARD_BY_TABLE = Cmd.FILL_PLAYER_CARD_BY_TABLE

  local function Pack(...)
    return {n = select("#", ...), ...}
  end

  local function IsId(v)
    return type(v) == "number" and v ~= 0
  end

  local function SpriteId(name)
    local id = B.sprite_ids[name]
    if id == nil then
      id = Crc(name)
      B.sprite_ids[name] = id
    end
    return id
  end

  --- Advanced: The registered badges (providers with a badge whose `has` is a function and `sprite` a name), drawing order.
  function B.registered()
    local list = {}
    for _, provider in ipairs(VRFW.player_badge_providers) do
      local badge = type(provider) == "table" and provider.badge or nil
      if type(badge) == "table" and type(badge.has) == "function" and type(badge.sprite) == "string" then
        badge.id = provider.id
        list[#list + 1] = badge
      end
    end
    table.sort(list, function(x, y)
      local ox, oy = tonumber(x.order) or 0, tonumber(y.order) or 0
      if ox ~= oy then
        return ox < oy
      end
      return tostring(x.id) < tostring(y.id)
    end)
    return list
  end

  --- Advanced: The first badge that holds for card `card` (chara param id) of status handle `handle` (nil for a card
  --- nobody owns); nil when none does.
  function B.badge_of(card, handle)
    if not IsId(card) then
      return nil
    end
    for _, badge in ipairs(B.registered()) do
      local ok, has = pcall(badge.has, card, handle)
      if ok and has == true then
        return badge
      end
    end
    return nil
  end

  -- The hashes of NAMES, taken once.
  local function Ids()
    if B.ids == nil then
      local ids = {}
      for key, name in pairs(NAMES) do
        ids[key] = Crc(name)
      end
      B.ids = ids
    end
    return B.ids
  end

  --- Advanced: The card (chara param id) of status handle `handle`; nil for none.
  function B.card_of(handle)
    if not IsId(handle) then
      return nil
    end
    local card = VRFW.host.command(Cmd.CHARA_STATUS, handle, VRFW.chara_status.CARD)
    return IsId(card) and card or nil
  end
  local CardOf = B.card_of

  -- Puts the badge of the card just drawn in its corner, or the game's corner icon back on a card that showed one.
  local function DrawCorner(layer, idx, card, handle)
    if not IsId(layer) then
      return
    end
    idx = idx or 0
    local key = tostring(layer) .. ":" .. tostring(idx)
    local badge = B.badge_of(card, handle)
    local Real = VRFW.host.real_menu_command
    local ids = Ids()
    if badge ~= nil then
      local small = Real(Cmd.IS_MESH_VISIBLE, layer, ids.SMALL_BASE, idx) == true
      Real(Cmd.SET_SPRITE, layer, ids.CARD_TEXTURE, SpriteId(badge.sprite), ids.CORNER_SLOT, 0, idx)
      Real(Cmd.SET_MESH_VISIBLE, layer, ids.CORNER_LARGE, not small, idx)
      Real(Cmd.SET_MESH_VISIBLE, layer, ids.CORNER_SMALL, small, idx)
      B.badged[key] = true
    elseif B.badged[key] then
      -- the game's own corner sprite back; its fill has just set the corner's visibility for this player
      Real(Cmd.SET_SPRITE, layer, ids.CARD_TEXTURE, ids.CORNER_SLOT, ids.CORNER_SLOT, 0, idx)
      B.badged[key] = nil
    end
  end

  -- The card commands: (layer, idx, status handle or chara param id, ...) or one table; the corner is drawn after them.
  local function CardFill(nxt, id, ...)
    local result = Pack(nxt(id, ...))
    local first, second, third = ...
    if id == CARD_BY_TABLE then
      if type(first) == "table" then
        local handle = first.charaStHdl
        local card = IsId(first.charaParamId) and first.charaParamId or CardOf(handle)
        pcall(DrawCorner, first.layerName, first.layerIdx, card, IsId(handle) and handle or nil)
      end
    elseif id == CARD_BY_STATUS then
      pcall(DrawCorner, first, second, CardOf(third), third)
    else
      pcall(DrawCorner, first, second, third, nil)
    end
    return table.unpack(result, 1, result.n)
  end

  --- Internal: At the VM's first menu command (089_player_badges_attach.lua): with a registered badge the card commands
  --- are hooked; else nothing is hooked.
  function B.attach()
    if #B.registered() > 0 then
      VRFW.host.hook_command({CARD_BY_STATUS, CARD_BY_PARAM, CARD_BY_TABLE}, CardFill, HOOK_OWNER, {menu = true})
    end
  end
end
