-- a piece's crest on the board (vs_route_town_menu) and on each row of the team list
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.chronicle_orb_bar = VictoryRoadDeluxe.chronicle_orb_bar or {}
local O = VictoryRoadDeluxe.chronicle_orb_bar
O.CMD = {
  NODE_TRANSLATION = VRFW.commands.NODE_TRANSLATION,  -- (layer, instance, node, x, y, z)
  NODE_SCALE = VRFW.commands.NODE_SIZE,  -- (layer, instance, node, width, height): a quad's size in px
  NODE_VISIBLE = VRFW.commands.NODE_VISIBLE,  -- (layer, locator, visible, instance)
  SET_SPRITE = VRFW.commands.SET_SPRITE,  -- (layer, atlas, sprite, texture slot, 0, instance)
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,  -- (layer, mesh, visible, instance)
  CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,  -- (mod, path) -> a value of the mod's [config]
  NODE_COUNT = @crc:CMND_VRFW_TEAM_ROUTE_NODE_COUNT@,  -- () -> the [[VRFW.RouteNode]] count
  NODE_GET = @crc:CMND_VRFW_TEAM_ROUTE_NODE_GET@,  -- (i) -> piece, save slot, parents, difficulties csv, ...
  GET_CLEAR = @crc:CMND_GET_CHRONICLE_CLEAR_STATUS@,  -- (slot, difficulty) -> won
}
O.MOD = "VictoryRoadDeluxe"
O.ATLAS = "#/menu/30_vsroute/vsroute01/vsroute01_06c/vsroute01_06c.g4tx"
O.SPRITE_PREFIX = "chronicle_deluxe_orb_bar_"
O.SPACING = 18                    -- px between two sockets (retail layout)
-- Layout per eventType of the piece (0 normal, 5 gate).
O.LAYOUT = {
  [0] = {context = "route", base = @crc:_clear_base01@, sprite = "clear_base01_02", width = 124, height = 32,
         base_y = -17, dot_y = -33, slots = 6},
  [5] = {context = "gate", base = @crc:_clear_base02@, sprite = "clear_base02_2", width = 68, height = 32,
         base_y = -40, dot_y = -56, slots = 3},
}
-- The quads under each orb locator of a normal piece (retail vsroute01_06c layout): the orb and its two glow copies
-- (ORB_QUAD px, centred), its ring (RING_QUAD px, centred) and the texture slot of its orb sprite.
O.ORB_QUAD, O.RING_QUAD = 32, 20
O.DOTS = {
  [@crc:_pos_clear01@] = {slot = "clear_icon01", quads = {@crc:_clear_icon01@, @crc:_clear_icon01_add01@, @crc:_clear_icon01_add02@}, ring = @crc:_clear_ring01_01@},
  [@crc:_pos_clear02@] = {slot = "clear_icon02", quads = {@crc:_clear_icon02@, @crc:_clear_icon02_add01@, @crc:_clear_icon02_add02@}, ring = @crc:_clear_ring02_01@},
  [@crc:_pos_clear03@] = {slot = "clear_icon03", quads = {@crc:_clear_icon03@, @crc:_clear_icon03_add01@, @crc:_clear_icon03_add02@}, ring = @crc:_clear_ring03_01@},
  [@crc:_pos_clear04@] = {slot = "clear_icon04", quads = {@crc:_clear_icon04@, @crc:_clear_icon04_add01@, @crc:_clear_icon04_add02@}, ring = @crc:_clear_ring04_01@},
  [@crc:_pos_clear06@] = {slot = "clear_icon06", quads = {@crc:_clear_icon06@, @crc:_clear_icon06_add01@, @crc:_clear_icon06_add02@}, ring = @crc:_clear_ring06_01@},
  [@crc:_pos_clear08_01@] = {slot = "clear_icon08", quads = {@crc:_clear_icon08_01@, @crc:_clear_icon08_01_add01@, @crc:_clear_icon08_01_add02@}, ring = @crc:_clear_ring08_01@},
  -- a gate piece's three orbs (difficulties 2, 10 and 11 of the gate context)
  [@crc:_pos_clear05@] = {slot = "clear_icon05", quads = {@crc:_clear_icon05@, @crc:_clear_icon05_add01@, @crc:_clear_icon05_add02@}, ring = @crc:_clear_ring05_01@},
  [@crc:_pos_clear07@] = {slot = "clear_icon07", quads = {@crc:_clear_icon07@, @crc:_clear_icon07_add01@, @crc:_clear_icon07_add02@}, ring = @crc:_clear_ring07_01@},
  [@crc:_pos_clear08_02@] = {slot = "clear_icon08", quads = {@crc:_clear_icon08_02@, @crc:_clear_icon08_02_add01@, @crc:_clear_icon08_02_add02@}, ring = @crc:_clear_ring08_02@},
}
-- The [config.deluxe_fold] key of the fold's base difficulty per difficulty context (a match piece, a gate piece).
O.FOLD_BASE_KEY = {route = "deluxe_fold.base", gate = "deluxe_fold.gate_base"}
O.folds = {}

function O.log(...)
  O.logger = O.logger or VRFW.logger.new("VictoryRoadDeluxe board")
  O.logger(...)
end

-- A value of the part's [config] at `path`; nil when it is missing or empty.
function O.config_value(path)
  local v = VRFW.host.command(O.CMD.CONFIG_GET, O.MOD, path)
  if v == nil or v == "" then
    return nil
  end
  return v
end

-- The fold badge of the pieces of difficulty context `ctx` (default "route": a match piece; "gate": a gate piece)
-- ([config.board_node_badge] and [config.deluxe_fold] of the Chronicle folders (`<kind>/Chronicle/`) options.toml, the hexagon sets of the two
-- difficulties' RankBadge), read once per context: nil when a key is missing (the orb bar of every shown difficulty).
function O.fold_config(ctx)
  ctx = ctx or "route"
  if O.folds[ctx] ~= nil then
    return O.folds[ctx] or nil
  end
  O.folds[ctx] = false
  if VRFW.match_difficulty == nil or O.FOLD_BASE_KEY[ctx] == nil then
    return nil
  end
  -- Each badge field, the config path it is read from and whether it is a number.
  local fields = {
    {"pill", "board_node_badge.fold_pill", false}, {"pill_width", "board_node_badge.fold_pill_width", true},
    {"first_socket", "board_node_badge.fold_first_socket", true}, {"rank_centre", "board_node_badge.fold_rank_centre", true},
    {"rank_size", "board_node_badge.rank_size", true}, {"orb_scale", "board_node_badge.orb_scale", true},
    {"chain_prefix", "board_node_badge.chain_rank_prefix", false},
    {"chain_rounding", "board_node_badge.chain_rank_rounding", false},
  }
  local c = {}
  for _, f in ipairs(fields) do
    local value = O.config_value(f[2])
    if f[3] then
      value = tonumber(value)
    end
    if value == nil then
      O.log(f[2], "missing: the orb bar of every difficulty")
      return nil
    end
    c[f[1]] = value
  end
  local base = VRFW.match_difficulty.by_id(O.config_value(O.FOLD_BASE_KEY[ctx]) or "", ctx)
  local alternate = VRFW.match_difficulty.by_id(O.config_value("deluxe_fold.alternate") or "", ctx)
  if base == nil or alternate == nil then
    O.log("deluxe_fold base / alternate: not", ctx, "difficulties of the active mods: the orb bar of every difficulty")
    return nil
  end
  c.base, c.alternate = base.difficulty, alternate.difficulty
  c.prefix = {[c.base] = base.rank_badge, [c.alternate] = alternate.rank_badge}
  if VRFW.rank_badge == nil or VRFW.rank_badge.sprite(c.prefix[c.base], nil, false) == nil
      or VRFW.rank_badge.sprite(c.prefix[c.alternate], nil, false) == nil then
    O.log("RankBadge: no hexagon set for", base.id, "or", alternate.id, ": the orb bar of every difficulty")
    return nil
  end
  O.folds[ctx] = c
  return c
end

-- Whether difficulty `d` of context `ctx` (default "route") is folded into another row (the Deluxe battle, shown in the
-- place of the Heroic battle or of the gate battle).
function O.folded(d, ctx)
  local c = O.fold_config(ctx)
  return c ~= nil and d == c.alternate
end

-- The best rank Id of piece save slot `slot` on difficulty `d`; nil = none recorded.
function O.best(slot, d)
  if slot == nil or VRFW.route_rank == nil or VRFW.match_rank == nil then
    return nil
  end
  return VRFW.match_rank.kept(VRFW.route_rank.key(slot, d))
end

-- Whether piece save slot `slot` has won difficulty `d` (the game's clear status, as the retail dots read it).
function O.won(slot, d)
  return slot ~= nil and funcLuaCommand(O.CMD.GET_CLEAR, slot, d) == true
end

-- What the fold shows for piece save slot `slot` whose own rows include the alternate when `has_alternate`: the
-- difficulty on top (the alternate once won, else the base), its best rank Id (nil = none) and whether it is won.
function O.fold_state(c, slot, has_alternate)
  if has_alternate and slot ~= nil then
    local best = O.best(slot, c.alternate)
    if best ~= nil or O.won(slot, c.alternate) then
      return c.alternate, best, true
    end
  end
  local best = O.best(slot, c.base)
  return c.base, best, best ~= nil or O.won(slot, c.base)
end

-- Logs once per VM, piece slot and difficulty, a won row drawn with no rank: its save key and the raw value kept there
-- (empty = never written, else a rank Id no active mod declares), to tell an unrecorded win from a lost or unread rank.
O.unranked_logged = {}
function O.log_unranked(slot, d)
  local key = VRFW.route_rank ~= nil and VRFW.route_rank.key(slot, d) or nil
  if key == nil or O.unranked_logged[key] then
    return
  end
  O.unranked_logged[key] = true
  local _, raw = VRFW.host.try_command(VRFW.commands.VRFW_SAVE_GET, VRFW.save.FRAMEWORK, key, "")
  O.log("won row with no rank: slot", slot, "difficulty", d, "key", key, "saved value", tostring(raw))
end

-- The hexagon sprite of difficulty `d` showing rank Id `best`; with no rank, the hexagon with a tick when `won` (a win
-- from before its rows were ranked), else the empty one.
function O.rank_sprite(c, d, best, won)
  return VRFW.rank_badge.sprite(c.prefix[d], best, won)
end

-- Sets the quad `node` to `size` px centred on its locator.
function O.centre_quad(layer, instance, node, size)
  funcLuaMenuCommand(O.CMD.NODE_SCALE, layer, instance, node, size, size)
  funcLuaMenuCommand(O.CMD.NODE_TRANSLATION, layer, instance, node, -size / 2, size / 2, 0)
end

-- Places an orb locator at `x` with its quads and ring at the badge's orb size, its retail sprite back in place. The
-- orb shows only when its difficulty is `won`, as the retail dot does (an empty socket otherwise): its quads were shown
-- before for every difficulty, so a node not won showed a won orb (owner report 2026-11-24).
function O.place_orb(layer, instance, c, locator, x, y, won)
  local dot = O.DOTS[locator]
  funcLuaMenuCommand(O.CMD.NODE_TRANSLATION, layer, instance, locator, x, y, 0)
  if dot ~= nil then
    funcLuaMenuCommand(O.CMD.SET_SPRITE, layer, CRC32(O.ATLAS), CRC32(dot.slot), CRC32(dot.slot), 0, instance)
    for q = 1, #dot.quads do
      O.centre_quad(layer, instance, dot.quads[q], O.ORB_QUAD * c.orb_scale)
      funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, dot.quads[q], won, instance)
    end
    O.centre_quad(layer, instance, dot.ring, O.RING_QUAD * c.orb_scale)
    funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, dot.ring, won, instance)
  end
  funcLuaMenuCommand(O.CMD.NODE_VISIBLE, layer, locator, won, instance)
end

-- Shows the hexagon `sprite` on orb locator `locator` at `x`: its first quad at the hexagon's size, the glows and the
-- ring hidden.
function O.place_hexagon(layer, instance, c, locator, sprite, x, y)
  local hex = O.DOTS[locator]
  funcLuaMenuCommand(O.CMD.NODE_TRANSLATION, layer, instance, locator, x, y, 0)
  funcLuaMenuCommand(O.CMD.SET_SPRITE, layer, CRC32(O.ATLAS), CRC32(sprite), CRC32(hex.slot), 0, instance)
  O.centre_quad(layer, instance, hex.quads[1], c.rank_size)
  funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, hex.quads[1], true, instance)
  for q = 2, #hex.quads do
    funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, hex.quads[q], false, instance)
  end
  funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, hex.ring, false, instance)
  funcLuaMenuCommand(O.CMD.NODE_VISIBLE, layer, locator, true, instance)
end

-- The fold badge: the pill, under it the orbs of the unranked difficulties and one hexagon on the base difficulty's
-- locator (the alternate's rank once it is won). A win with no rank recorded (a save from before its rows were ranked)
-- shows the hexagon with a tick until it is won again with a rank.
function O.fit_fold(layer, instance, lay, c, orbs, hex_locator, has_alternate, slot)
  local d, best, won = O.fold_state(c, slot, has_alternate)
  if won and best == nil then
    O.log_unranked(slot, d)
  end
  if #orbs == 0 then
    -- no unranked difficulty (a gate piece): the hexagon alone, centred, no pill
    O.place_hexagon(layer, instance, c, hex_locator, O.rank_sprite(c, d, best, won), 0, lay.dot_y)
    funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, lay.base, false, instance)
    return true
  end
  local left = -c.pill_width / 2
  for k = 1, #orbs do
    local orb = orbs[k]
    O.place_orb(layer, instance, c, orb.locator, left + c.first_socket + (k - 1) * O.SPACING, lay.dot_y,
      O.won(slot, orb.difficulty))
  end
  O.place_hexagon(layer, instance, c, hex_locator, O.rank_sprite(c, d, best, won), left + c.rank_centre, lay.dot_y)
  funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, lay.base, true, instance)
  funcLuaMenuCommand(O.CMD.SET_SPRITE, layer, CRC32(O.ATLAS), CRC32(c.pill), CRC32(lay.sprite), 0, instance)
  funcLuaMenuCommand(O.CMD.NODE_SCALE, layer, instance, lay.base, c.pill_width, lay.height)
  funcLuaMenuCommand(O.CMD.NODE_TRANSLATION, layer, instance, lay.base, left, lay.base_y, 0)
  return true
end

-- The chain board of every chain node by save slot (a [[VRFW.RouteNode]] whose piece opens a [[VRFW.Chain]] board or a
-- chain hub), read once from the engine's node table.
function O.chain_boards()
  if O.chains ~= nil then
    return O.chains
  end
  O.chains = {}
  if VRFW.chain == nil or VRFW.chain.of_piece == nil then
    return O.chains
  end
  local n = tonumber((VRFW.host.command(O.CMD.NODE_COUNT))) or 0
  for i = 0, n - 1 do
    local piece, s = VRFW.host.command(O.CMD.NODE_GET, i)
    if type(s) == "number" and s > 0 and piece ~= nil then
      local b = VRFW.chain.of_piece(piece)
      if b ~= nil then
        O.chains[s] = b
      end
    end
  end
  return O.chains
end

-- The average rank Id of the chain of chain node save slot `slot` (its hub's chains for a hub), rounded by the part's
-- rule; nil while one match tile is not won.
function O.chain_rank(c, slot)
  local b = O.chain_boards()[slot]
  local hub = VRFW.chain.hub ~= nil and VRFW.chain.hub(slot) or nil
  if hub ~= nil then
    return VRFW.chain.hub_average(hub, c.chain_rounding)
  end
  return VRFW.chain.average(b, c.chain_rounding)
end

-- A chain node: one hexagon with its chain's average rank under its picture (the empty one until every match tile is
-- won), no pill; every other orb hidden.
function O.fit_chain(layer, instance, lay, c, kept, slot)
  local rank = O.chain_rank(c, slot)
  for k = 2, #kept do
    funcLuaMenuCommand(O.CMD.NODE_VISIBLE, layer, kept[k], false, instance)
  end
  O.place_hexagon(layer, instance, c, kept[1], VRFW.rank_badge.sprite(c.chain_prefix, rank, false), 0, lay.dot_y)
  funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, lay.base, false, instance)
  return true, "chain"
end

-- The difficulties of a [[VRFW.RouteNode]] piece by its save slot (its `Difficulties`, the rows its command menu
-- keeps: a chain node has only the one its chain clears), as a set; nil = a retail piece (every shown difficulty). The
-- board script holds the nodes (VRFW.route_nodes); the team list has no copy, so it reads the engine's node table once.
function O.own_difficulties(slot)
  if slot == nil then
    return nil
  end
  local node = VRFW.route_nodes ~= nil and VRFW.route_nodes.by_slot ~= nil and VRFW.route_nodes.by_slot(slot) or nil
  if node == nil and VRFW.route_nodes == nil then
    if O.node_diffs == nil then
      O.node_diffs = {}
      local n = tonumber((VRFW.host.command(O.CMD.NODE_COUNT))) or 0
      for i = 0, n - 1 do
        local _, s, _, diffs = VRFW.host.command(O.CMD.NODE_GET, i)
        if type(s) == "number" and s > 0 then
          local list = {}
          for x in string.gmatch(type(diffs) == "string" and diffs or "", "[^,]+") do
            list[#list + 1] = tonumber(x)
          end
          O.node_diffs[s] = {diffs = list}
        end
      end
    end
    node = O.node_diffs[slot]
  end
  if node == nil then
    return nil
  end
  local set = {}
  for k = 1, #node.diffs do
    set[node.diffs[k]] = true
  end
  return set
end

-- Fits the crest of a piece and answers whether its badge layer must open, then "chain" when it drew a chain node's
-- rank hexagon: a normal piece with the fold config shows the fold badge (a chain node its chain's rank hexagon), every
-- other piece the orb bar of its shown difficulties. The answer is true whenever a badge or a bar is drawn, won or not,
-- so every piece shows its row (owner 2026-11-24: the mods' route nodes showed none before their first win). `slot` =
-- the piece's save slot (statusFlagIndex).
function O.fit(layer, instance, kind, difficulties, locators, slot)
  local lay = O.LAYOUT[kind]
  if lay == nil or difficulties == nil or locators == nil or VRFW.match_difficulty == nil then
    return false
  end
  local shown = VRFW.match_difficulty.set(lay.context)
  if shown == nil then
    return false -- nothing declared: the retail bar
  end
  local own = O.own_difficulties(slot)
  local c = O.fold_config(lay.context)
  local kept, orbs, hex_locator, has_alternate = {}, {}, nil, false
  for i = 1, #difficulties do
    local d = difficulties[i]
    if locators[i] ~= nil then
      if shown[d] and (own == nil or own[d]) then
        kept[#kept + 1] = locators[i]
        if c ~= nil and d == c.alternate then
          has_alternate = true
          funcLuaMenuCommand(O.CMD.NODE_VISIBLE, layer, locators[i], false, instance)
        elseif c ~= nil and d == c.base and O.DOTS[locators[i]] ~= nil then
          hex_locator = locators[i]
        else
          orbs[#orbs + 1] = {locator = locators[i], difficulty = d}
        end
      else
        funcLuaMenuCommand(O.CMD.NODE_VISIBLE, layer, locators[i], false, instance)
      end
    end
  end
  if c ~= nil and slot ~= nil and O.chain_boards()[slot] ~= nil and O.DOTS[kept[1]] ~= nil then
    return O.fit_chain(layer, instance, lay, c, kept, slot)
  end
  if c ~= nil and hex_locator ~= nil then
    return O.fit_fold(layer, instance, lay, c, orbs, hex_locator, has_alternate, slot)
  end
  local count = #kept
  if count == 0 or count > lay.slots then
    return false
  end
  local first = -(count - 1) * O.SPACING / 2
  for k = 1, count do
    funcLuaMenuCommand(O.CMD.NODE_TRANSLATION, layer, instance, kept[k], first + (k - 1) * O.SPACING, lay.dot_y, 0)
  end
  local sprite = count == lay.slots and lay.sprite or (O.SPRITE_PREFIX .. lay.context .. "_" .. count)
  local width = lay.width - O.SPACING * (lay.slots - count)
  funcLuaMenuCommand(O.CMD.MESH_VISIBLE, layer, lay.base, true, instance)
  funcLuaMenuCommand(O.CMD.SET_SPRITE, layer, CRC32(O.ATLAS), CRC32(sprite), CRC32(lay.sprite), 0, instance)
  funcLuaMenuCommand(O.CMD.NODE_SCALE, layer, instance, lay.base, width, lay.height)
  funcLuaMenuCommand(O.CMD.NODE_TRANSLATION, layer, instance, lay.base, -width / 2, lay.base_y, 0)
  return true
end
