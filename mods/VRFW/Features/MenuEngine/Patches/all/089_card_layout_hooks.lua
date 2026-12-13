-- lua_patch.scope: menus (hooks the card fill commands at load in every menu VM; the card layout library loads at a card's first fill)

-- VRFW.card_layout's fill hook (089_card_layout.lua is the library, loaded on first use): every command that fills a
-- card tells the library which layer it filled (VRFW.card_layout.filled), so a card's first fill settles its size marks.
do
  local C = VRFW.commands
  -- the fill that takes a table { layerName, layerIdx, ... }
  local FILL_TABLE = C.SPECIFY_CONTENT_BAR
  -- the commands that fill a card: (layer, idx, ...), the last one the table fill
  local FILLS = { C.FILL_PLAYER_CARD, C.FILL_PLAYER_CARD_BY_STATUS, C.FILL_LEADER_CARD_BY_SOCCER_HANDLE,
    C.DELETE_RESULT_PHASE_GET --[[leader of the team]], FILL_TABLE }

  VRFW.host.hook_command(FILLS, function(nxt, id, ...)
    local r = table.pack(nxt(id, ...))
    local layer, idx, card = ...
    if id == FILL_TABLE then
      local t = layer
      layer, idx, card = type(t) == "table" and t.layerName or nil, type(t) == "table" and t.layerIdx or nil, nil
    end
    if layer ~= nil then
      VRFW.card_layout.filled(layer, idx, card)
    end
    return table.unpack(r, 1, r.n)
  end, "VRFW.card_layout.fills", { menu = true })
end
