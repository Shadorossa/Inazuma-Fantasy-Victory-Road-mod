-- VRFW bb_pages random tiles: the team panel of a random tile before its draw (docs/framework/bb-pages.md §2.7).
--@lib vrfw_block_helpers.lua#Wrap
--@lib vrfw_menu_kit.lua#MysteryCard
-- The run time answers which team a panel side shows as an undrawn random tile; the panel then draws that tile's own team
-- (name, crest, formation) with every line-up card as a «?» card and the tactics hidden. The 3D leader is cleared in the
-- tile's record by the run time. Globals only; nothing runs at chunk load but the wraps.
VRFW.battle_bay_pages.random = {
  OWNER = "VRFW.battle_bay_pages.random",
  PREVIEW = @crc:CMND_VRFW_BB_RANDOM_PREVIEW@,
  CARDS = {[true] = 3003299608 --[[team00_01_chara_card_left]], [false] = 3825623416 --[[team00_01_chara_card_right]]},
  TACTICS = {[true] = 2312417854 --[[soccer08_12_tactics_cmd_left]], [false] = 909193856 --[[soccer08_12_tactics_cmd_right]]},
  -- the pitch places of the panel and the card size the retail UpdateFormation fills them with (small)
  PITCH = 11, SIZE = 2,
  -- frames a late face texture load is looked after once the cards turned to «?» cards
  REHIDE_FRAMES = 30,
  masked = {},   -- panel side (true = left) -> the look its cards show
  rehide = {},   -- panel side -> frames left of the late face check
}

-- The tile and the look of the «?» cards when the panel side `left` shows `team` as an undrawn random tile, else nil.
function VRFW.battle_bay_pages.random.look(team, left)
  local R = VRFW.battle_bay_pages.random
  if type(team) ~= "number" or team == 0 then
    return nil
  end
  local ok, on, tile, mark, w, h, base = VRFW.host.try_command(R.PREVIEW, team, left == true and 1 or 0)
  if not ok or on ~= true or type(tile) ~= "number" then
    return nil
  end
  return tile, {mark = mark or "", w = w, h = h, base = base or ""}
end

-- The line-up cards of a panel side as «?» cards, or hidden when the tiles give no glyph.
function VRFW.battle_bay_pages.random.cover(side, look)
  local R = VRFW.battle_bay_pages.random
  local layer = R.CARDS[side]
  for i = 0, R.PITCH - 1 do
    if look.mark == "" or not VRFW.mystery_card.show(layer, i, look, R.SIZE) then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, i, false)
    end
  end
end

-- The player parts of a panel side's cards back before the game fills them again.
function VRFW.battle_bay_pages.random.uncover(side)
  local R = VRFW.battle_bay_pages.random
  if R.masked[side] == nil then
    return
  end
  for i = 0, R.PITCH - 1 do
    VRFW.mystery_card.restore(R.CARDS[side], i, R.SIZE)
  end
  R.masked[side], R.rehide[side] = nil, nil
end

do
  local R = VRFW.battle_bay_pages.random

  Wrap(R.OWNER, "UpdateFormation", {around = function(previous, team, left, ...)
    local side = left == true
    local tile, look = R.look(team, side)
    pcall(R.uncover, side)
    if tile == nil then
      return previous(team, left, ...)
    end
    local r = table.pack(previous(tile, left, ...))
    R.masked[side] = look
    local ok, err = pcall(R.cover, side, look)
    if not ok then
      VRFW.battle_bay_pages.log("random tile cards error", tostring(err))
    end
    R.rehide[side] = look.mark ~= "" and R.REHIDE_FRAMES or nil
    return table.unpack(r, 1, r.n)
  end})

  Wrap(R.OWNER, "UpdateTacticsLayer", {around = function(previous, team, left, ...)
    local tile = R.look(team, left == true)
    if tile == nil then
      return previous(team, left, ...)
    end
    local r = table.pack(previous(tile, left, ...))
    local layer = R.TACTICS[left == true]
    local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, layer) or 0
    for i = 0, n - 1 do
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, i, false)
    end
    return table.unpack(r, 1, r.n)
  end})

  -- The team's name and crest of a drawn but not yet played pick stay the tile's own.
  for _, name in ipairs({"UpdateTeamNameText", "UpdateBackgroundIcon"}) do
    Wrap(R.OWNER, name, {around = function(previous, team, left, ...)
      local tile = R.look(team, left == true)
      return previous(tile or team, left, ...)
    end})
  end

  Wrap(R.OWNER, "Step", {after = function()
    for side, left in pairs(R.rehide) do
      if left > 0 then
        for i = 0, R.PITCH - 1 do
          VRFW.mystery_card.rehide(R.CARDS[side], i, R.SIZE)
        end
        R.rehide[side] = left - 1
      else
        R.rehide[side] = nil
      end
    end
  end})
end
