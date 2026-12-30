-- Victory Road Deluxe, Battle Bay part: the Campaign's session fields in the play data block (game, difficulty, player team,
-- the seven rivals, the match index, the clear count), and whether another Battle Bay mode borrows them.
local Grid = require "lib/battle_bay/grid"

local Block = {}

Block.RIVALS = Grid.RIVALS
-- The save documents another Battle Bay mode keeps the Campaign's fields in while it plays its own matches with them.
Block.LENT_DOCUMENTS = { "battle_bay_tournament_campaign.json", "battle_bay_daily_campaign.json", "battle_bay_net_campaign.json" }
-- The lent copies that are staged (written with the game's save of the slot, like the run they belong to; a released
-- copy leaves a staged «no copy» document); the others are written and set aside at once.
Block.STAGED = { ["battle_bay_tournament_campaign.json"] = true }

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
      stage = Block.STAGED[name] == true,
      log = "VictoryRoadDeluxe.BattleBayCampaignBlock",
      default = function() return nil end,
      decode = function(doc)
        if doc.none then return doc end
        if type(doc.rivals) ~= "table" then return nil, "unreadable" end
        return doc
      end,
    })
    stores[name] = store
  end
  return store
end

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayCampaignBlock")

-- The copy kept in save document `name`; nil when none (no document, a «no copy» one, or an unreadable one).
local function held(name)
  local doc, state = store_of(name):load(Block.slot())
  if state ~= "ok" or doc.none then
    return nil
  end
  return doc
end

-- Drops the copy kept in save document `name`: a staged «no copy» document for a staged copy, else the document set
-- aside; true, or false and why.
function Block.release(name)
  if not Block.STAGED[name] then
    return VRFW.save.doc.set_aside(name, Block.slot())
  end
  if held(name) == nil then
    return true
  end
  local done, why = store_of(name):write({ v = 1, none = true }, Block.slot())
  return done == true, why
end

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
  local done, why = store_of(name):write(doc, Block.slot())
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
  return held(name)
end

-- Whether save document `name` holds a kept copy (an unreadable one is none: its restore puts it aside).
function Block.has_snapshot(name)
  return held(name) ~= nil
end

-- Writes the copy kept in save document `name` back and puts the document aside; true when the fields came back. An
-- unreadable copy is put aside and the Campaign ended: its fields hold the match of the mode that borrowed them.
function Block.restore(name)
  local doc, state = store_of(name):load(Block.slot())
  if state == "new" or (state == "ok" and doc.none) then
    return false
  end
  if state ~= "ok" then
    local aside, why = VRFW.save.doc.set_aside(name, Block.slot())
    warn(string.format("%s unreadable (put aside: %s): the Campaign it kept is ended", name, tostring(aside and true or why)))
    Block.clear()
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
  local released, why = Block.release(name)
  if not released then
    warn(name .. " stays on record after the fields came back: " .. tostring(why))
  end
  info(string.format("the Campaign's fields back from %s (player %s, rival 1 %s, match %d)", name,
    VRFW.ids.hex_text(VRFW.ids.unsigned(doc.player)), VRFW.ids.hex_text(VRFW.ids.unsigned(doc.rivals[1])), doc.index))
  return true
end

-- The Campaign's own fields: the block, or the kept copy while another mode borrows it; nil when no Campaign runs.
function Block.campaign()
  for _, name in ipairs(Block.LENT_DOCUMENTS) do
    local doc = held(name)
    if doc then
      local block = { game = doc.game, difficulty = doc.diff, player = VRFW.ids.unsigned(doc.player), index = doc.index,
        clears = doc.clears, rivals = doc.rivals }
      return Block.alive(block) and block or nil
    end
  end
  local block = Block.read()
  return Block.alive(block) and block or nil
end

-- Writes into `document` which Campaign it belongs to (the one in `block`).
function Block.stamp(document, block)
  document.player, document.clears, document.rivals = VRFW.ids.unsigned(block.player or 0), block.clears, {}
  for position = 1, Block.RIVALS do
    document.rivals[position] = VRFW.ids.unsigned(block.rivals[position] or 0)
  end
  return document
end

-- Whether `document` belongs to the Campaign in `block` (one written before 2026-12-23 names its first rival only).
function Block.stamped(document, block)
  if document == nil or document.clears ~= block.clears
    or VRFW.ids.unsigned(document.player or 0) ~= VRFW.ids.unsigned(block.player or 0) then
    return false
  end
  local rivals = type(document.rivals) == "table" and document.rivals or { document.first_rival }
  for position, rival in ipairs(rivals) do
    if VRFW.ids.unsigned(rival) ~= VRFW.ids.unsigned(block.rivals[position] or 0) then
      return false
    end
  end
  return #rivals > 0
end

-- Whether another mode borrows the Campaign's fields (one of Block.LENT_DOCUMENTS is kept in the slot).
function Block.lent()
  for _, name in ipairs(Block.LENT_DOCUMENTS) do
    if Block.has_snapshot(name) then
      return true
    end
  end
  return false
end

return Block
