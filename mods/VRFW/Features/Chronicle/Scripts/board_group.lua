-- vrfw: order = 30
-- VRFW's scripts of Modes Chronicle: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Board groups, script side (board side: graft route_nodes, VRFW_RN_SetHide; docs/framework/route-board.md §9).

BoardGroup = BoardGroup or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("board_group")

local crc = VRFW.crc32

local PIECES = nil       -- { pieceId, … }
local RULED = {}
local HIDDEN = false     -- the switch: this game session only

local function load_groups()
  if PIECES ~= nil then return PIECES end
  PIECES = {}
  local schema, why = D.schema("VRFW.BoardGroup")
  if not schema then
    warn(why .. ": no board group")
    return PIECES
  end
  local seen = {}
  for _, d in ipairs(D.load(schema, warn)) do
    local v = d.v
    local n = 0
    if v.nodes == nil and not v.every_node then warn(d.key .. ": neither nodes nor every_node: it hides nothing") end
    if v.every_node and v.hidden_in == nil then warn(d.key .. ": every_node needs hidden_in: it hides nothing") end
    if v.hidden ~= nil or v.hidden_in ~= nil then
      local pieces = {}
      for _, node in ipairs(v.nodes or {}) do pieces[#pieces + 1] = crc("vrfw_node_piece_" .. node) end
      RULED[#RULED + 1] = { mod = d.mod, conds = v.hidden, modes = v.hidden_in, every = v.every_node == true, pieces = pieces }
    end
    if v.hideable then
      for _, node in ipairs(v.nodes or {}) do
        local piece = crc("vrfw_node_piece_" .. node)
        if not seen[piece] then
          seen[piece] = true
          PIECES[#PIECES + 1] = piece
          n = n + 1
        end
      end
    end
    info(string.format("%s: %d node(s)%s", d.key, n, v.hideable and ", hideable" or ""))
  end
  return PIECES
end

function BoardGroup.Pieces()
  return load_groups()
end

local function in_mode(modes)
  for _, key in ipairs(modes or {}) do
    if VRFW.mode_is(key) then return true end
  end
  return false
end

function BoardGroup.Hidden()
  load_groups()
  local out, every = {}, false
  for _, g in ipairs(RULED) do
    local by_mode = in_mode(g.modes)
    if by_mode or (g.conds ~= nil and D.holds(g.mod, g.conds)) then
      for _, p in ipairs(g.pieces) do out[#out + 1] = p end
    end
    every = every or (g.every and by_mode)
  end
  return out, every
end

function BoardGroup.Hide(op, value)
  if op == "set" then
    HIDDEN = (tonumber(value) or 0) ~= 0
  end
  return HIDDEN
end

pcall(load_groups)
