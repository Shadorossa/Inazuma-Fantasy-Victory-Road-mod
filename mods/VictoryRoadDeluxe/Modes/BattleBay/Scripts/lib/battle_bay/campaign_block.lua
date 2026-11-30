-- Victory Road Deluxe, Battle Bay part: the Campaign's session fields in the play data block (game, difficulty, player team,
-- the seven rivals, the match index, the clear count), and whether another Battle Bay mode borrows them.
local Grid = require "lib/battle_bay/grid"

local Block = {}

Block.RIVALS = Grid.RIVALS
-- The save documents another Battle Bay mode keeps the Campaign's fields in while it plays its own matches with them.
Block.LENT_DOCUMENTS = { "battle_bay_tournament_campaign.json", "battle_bay_daily_campaign.json", "battle_bay_net_campaign.json" }

-- The active save slot.
Block.slot = VRFW.save.doc.slot

-- The Campaign's fields: { game, difficulty, player, index, clears, rivals = { 7 teams } }; nil when not readable.
function Block.read()
  local session = Grid.session()
  local view = session and VRFW.memory.struct("BattleBaySession", session)
  if not view then
    return nil
  end
  local block = { game = view.Game, difficulty = view.Difficulty, player = view.Player, index = view.Match, clears = view.Clears,
    rivals = {} }
  for position = 1, Block.RIVALS do
    block.rivals[position] = VRFW.memory.read("u32", Grid.rival_address(session, position)) or 0
  end
  return block
end

-- Whether `block` holds a Campaign (its first rival is set).
function Block.alive(block)
  return block ~= nil and (block.rivals[1] or 0) ~= 0
end

-- Ends the saved Campaign: its game, difficulty, player team, rivals and match index back to 0; true when written.
function Block.clear()
  local session = Grid.session()
  local view = session and VRFW.memory.struct("BattleBaySession", session)
  if not view then
    return false
  end
  local written = pcall(function()
    view.Game = 0
    view.Difficulty = 0
    view.Player = 0
    view.Match = 0
  end)
  for position = 1, Block.RIVALS do
    written = VRFW.memory.write("u32", Grid.rival_address(session, position), 0) and written
  end
  return written
end

-- The play data block's address (nil while the game has none).
function Block.session()
  return Grid.session()
end

-- Writes the Campaign's fields: game, difficulty, player team, rivals (up to seven, the rest 0) and the match index; true
-- when every field was written.
function Block.write(game, difficulty, player, rivals, index)
  local session = Grid.session()
  local view = session and VRFW.memory.struct("BattleBaySession", session)
  if not view then
    return false
  end
  local written = pcall(function()
    view.Game = VRFW.ids.unsigned(game)
    view.Difficulty = difficulty
    view.Player = VRFW.ids.unsigned(player)
    view.Match = index
  end)
  for position = 1, Block.RIVALS do
    written = VRFW.memory.write("u32", Grid.rival_address(session, position), VRFW.ids.unsigned(rivals[position] or 0)) and written
  end
  return written
end

-- The save store of a lent copy of the Campaign's fields, one per document name.
local stores = {}
local function store_of(name)
  local store = stores[name]
  if not store then
    store = VRFW.save.doc.new(name, {
      aside = false,
      log = "VictoryRoadDeluxe.BattleBayCampaignBlock",
      default = function() return nil end,
      decode = function(doc)
        if type(doc.rivals) ~= "table" then return nil, "unreadable" end
        return doc
      end,
    })
    stores[name] = store
  end
  return store
end

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayCampaignBlock")

-- Keeps a copy of the Campaign's fields in save document `name` before another mode borrows them; true when written.
function Block.snapshot(name)
  local block = Block.read()
  if not block then
    return false
  end
  local doc = { v = 1, game = block.game or 0, diff = block.difficulty or 0, player = block.player or 0, index = block.index or 0,
    clears = block.clears or 0, rivals = {} }
  for position = 1, Block.RIVALS do
    doc.rivals[position] = block.rivals[position] or 0
  end
  local done, why = store_of(name):write(doc, Block.slot(), true)
  if not done then
    warn(name .. " not written (" .. tostring(why) .. "): the Campaign's fields are not lent")
    return false
  end
  info(string.format("the Campaign's fields kept in %s (player %s, rival 1 %s, match %d)", name, VRFW.ids.hex_text(doc.player),
    VRFW.ids.hex_text(doc.rivals[1]), doc.index))
  return true
end

-- The copy kept in save document `name`, nil when none.
function Block.kept(name)
  return (store_of(name):load(Block.slot()))
end

-- Whether save document `name` holds a kept copy.
function Block.has_snapshot(name)
  return type(VRFW.save.doc.read_text(name, Block.slot())) == "string"
end

-- Writes the copy kept in save document `name` back and puts the document aside; true when the fields came back.
function Block.restore(name)
  local doc, state = store_of(name):load(Block.slot())
  if state == "new" then
    return false
  end
  if state ~= "ok" then
    warn(name .. " unreadable: the Campaign's fields stay as they are")
    return false
  end
  local before = Block.read()
  if not Block.write(doc.game, doc.diff, doc.player, doc.rivals, doc.index) then
    warn("the Campaign's fields were not written back (kept in " .. name .. ")")
    return false
  end
  if before and doc.clears and before.clears ~= doc.clears then
    warn(string.format("the Campaign's clear count changed while its fields were lent (%d -> %d)", doc.clears, before.clears))
  end
  local aside, why = VRFW.save.doc.set_aside(name, Block.slot())
  if not aside then
    warn(name .. " stays on record after the fields came back: " .. tostring(why))
  end
  info(string.format("the Campaign's fields back from %s (player %s, rival 1 %s, match %d)", name,
    VRFW.ids.hex_text(VRFW.ids.unsigned(doc.player)), VRFW.ids.hex_text(VRFW.ids.unsigned(doc.rivals[1])), doc.index))
  return true
end

-- Whether another mode borrows the Campaign's fields (one of Block.LENT_DOCUMENTS is kept in the slot).
function Block.lent()
  for _, name in ipairs(Block.LENT_DOCUMENTS) do
    if type(VRFW.save.doc.read_text(name, Block.slot())) == "string" then
      return true
    end
  end
  return false
end

return Block
