-- Own passive slot: the [[VRFW.GamePassive]] block of each character's own passive ([[VRFW.Character]] of `VRFW.Passive`)
-- puts its game passive in the custom passive slot of every card of that character (Characters/Passives/Features/own_passive_slot.toml).

local Passives = VRFW.passives

local info, warn = VRFW.logger("own_passive_slot")

local OWN_TABLE = "Passive.OwnSignature"
local OPEN_TABLE = "Passive.OwnSignatureOpen"
local UNLOCK_ALWAYS = "always"
local OPEN = 1

-- The GamePassive block of an entry's own passive, or nil when its passive has none.
local function game_passive_block(entry)
  for _, p in ipairs(entry.passives) do
    if p.slot then return p.slot end
  end
  return nil
end

-- Card -> { passive, always, mod } of every mod's own passive declarations; a later mod's card replaces an earlier one's.
local function own_slots()
  local by_card, declared = {}, 0
  for _, entry in ipairs(Passives.data(warn).characters) do
    local block = game_passive_block(entry)
    local passive = block and Passives.id_of(block.v.passive)
    if passive and passive ~= 0 then
      declared = declared + 1
      local cards = Passives.cards_of(entry)
      if #cards == 0 then warn(entry.where .. ": no card of " .. tostring(entry.character) .. " found (left out)") end
      for _, card in ipairs(cards) do
        local before = by_card[card]
        if before and before.mod ~= entry.mod then
          info(string.format("card %s: the own passive of %s replaces the one of %s", Passives.hex(card), entry.mod, before.mod))
        end
        by_card[card] = { passive = passive, always = block.v.unlock == UNLOCK_ALWAYS, mod = entry.mod }
      end
    end
  end
  return by_card, declared
end

-- The two native tables the slot readers answer from: card -> game passive, card -> open from level 1.
local function publish(by_card)
  local own, open = {}, {}
  for card, e in pairs(by_card) do
    own[#own + 1] = { card, e.passive }
    if e.always then open[#open + 1] = { card, OPEN } end
  end
  VRFW.native.table_replace(OWN_TABLE, nil, own)
  VRFW.native.table_replace(OPEN_TABLE, nil, open)
  return #own, #open
end

local PUBLISHED = false

-- Builds and publishes the tables once; a failure is logged and tried again at the next save load.
local function build_and_publish()
  local ok, by_card, declared = pcall(own_slots)
  if not ok then
    warn("own passives not read: " .. tostring(by_card))
    return
  end
  if declared == 0 then
    PUBLISHED = true
    return
  end
  local okp, cards, always = pcall(publish, by_card)
  if not okp then
    warn("own passive tables not written: " .. tostring(cards))
    return
  end
  PUBLISHED = true
  info(string.format("%d own passive declaration(s): %d card(s) with an own passive, %d open from level 1", declared, cards, always))
end

build_and_publish()
-- The tables above are all the hooks read, so the passive data leaves this VM before the first command.
Passives.release_data()
VRFW.on("save:slot_load", function()
  if not PUBLISHED then build_and_publish() end
end)
