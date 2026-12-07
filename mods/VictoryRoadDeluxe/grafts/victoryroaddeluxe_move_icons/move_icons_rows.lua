-- Victory Road Deluxe move tags: every badge of a move's tag set, registered in the VRFW move badges (VRFW.move_badges).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.move_icons = VictoryRoadDeluxe.move_icons or {}
VictoryRoadDeluxe.move_icons.cache = VictoryRoadDeluxe.move_icons.cache or {}       -- skill -> mask (per VM)
VictoryRoadDeluxe.move_icons.common_cache = VictoryRoadDeluxe.move_icons.common_cache or {} -- chara -> skill -> common (per VM)

VictoryRoadDeluxe.move_icons.CMD = @crc:CMND_VRFW_MOVE_ICONS@
VictoryRoadDeluxe.move_icons.COMMON = 1875260309
VictoryRoadDeluxe.move_icons.MESH_VIS = @crc:CMND_SET_MESH_VISIBLE@
VictoryRoadDeluxe.move_icons.SUB_PH = 3992937973
VictoryRoadDeluxe.move_icons.SUB_MESH = @crc:_icon_sp_sub_dmy01@
VictoryRoadDeluxe.move_icons.BITS = {1, 2, 4, 8}              -- drawing order
-- Grafts' children may run in any order.
VictoryRoadDeluxe.move_icons.SPRITE = VictoryRoadDeluxe.move_icons.SPRITE or {}
VictoryRoadDeluxe.move_icons.SPRITE[1] = @crc:icon_sp_sub01@           -- icon_sp_sub01
VictoryRoadDeluxe.move_icons.SPRITE[2] = @crc:icon_sp_sub03@           -- icon_sp_sub03
VictoryRoadDeluxe.move_icons.SPRITE[4] = @crc:icon_sp_sub02@           -- icon_sp_sub02
-- the game has no keeper clearing badge: the mod's own, served through icon_common (Features/TechniqueRules/move_badges)
VictoryRoadDeluxe.move_icons.SPRITE[8] = @crc:victoryroaddeluxe_icon_keeper_clear@
-- The badges' place in the row among every mod's: options.toml [config.move_badges] (VRFW.move_badges: lower first).
VictoryRoadDeluxe.move_icons.ORDER_KEY = {[1] = "move_badges.long_shot", [2] = "move_badges.counter_shot",
  [4] = "move_badges.shot_block", [8] = "move_badges.keeper_clear"}

-- Derives the mask from the game's own flags (no technique engine answer).
function VictoryRoadDeluxe.move_icons.derive(skill)
  local B = VRFW.move_badges
  local cat = B.category(skill)
  local m = 0
  if cat == 1 then
    if B.flag(skill, 4) then
      m = m + 1
    end
    if B.flag(skill, 16) then
      m = m + 2
    end
  elseif cat == 3 then
    if B.flag(skill, 16) then
      m = 4
    end
  elseif cat == 4 then
    if B.flag(skill, 2) then
      m = 8
    end
  end
  return m
end

function VictoryRoadDeluxe.move_icons.mask(skill)
  if type(skill) ~= "number" or skill == 0 then
    return 0
  end
  local c = VictoryRoadDeluxe.move_icons.cache[skill]
  if c ~= nil then
    return c
  end
  local known, mask = VRFW.host.command(VictoryRoadDeluxe.move_icons.CMD, skill)
  local m
  if known == true and type(mask) == "number" then
    m = mask
  else
    m = VictoryRoadDeluxe.move_icons.derive(skill)
  end
  for _, b in ipairs(VictoryRoadDeluxe.move_icons.BITS) do
    if m % (b * 2) >= b and VictoryRoadDeluxe.move_icons.SPRITE[b] == nil then
      m = m - b
    end
  end
  VictoryRoadDeluxe.move_icons.cache[skill] = m
  return m
end

-- the bits of a mask in drawing order
function VictoryRoadDeluxe.move_icons.list(mask)
  local out = {}
  for _, b in ipairs(VictoryRoadDeluxe.move_icons.BITS) do
    if mask % (b * 2) >= b then
      out[#out + 1] = b
    end
  end
  return out
end

-- True when move `skill` of player `chara` is common to every player (no badge), asked once per move and player in
-- this VM: every badge of every row pass asked it (owner log 2026-12-05: ~68,000 traced calls).
function VictoryRoadDeluxe.move_icons.common(skill, chara)
  chara = chara or 0
  local by_chara = VictoryRoadDeluxe.move_icons.common_cache[chara]
  if by_chara == nil then
    by_chara = {}
    VictoryRoadDeluxe.move_icons.common_cache[chara] = by_chara
  end
  local common = by_chara[skill]
  if common == nil then
    common = VRFW.host.command(VictoryRoadDeluxe.move_icons.COMMON, skill, chara) == true
    by_chara[skill] = common
  end
  return common
end

-- True when move `skill` of player `chara` shows badge `bit` (a move common to every player shows none).
function VictoryRoadDeluxe.move_icons.has(bit, skill, chara)
  local mask = VictoryRoadDeluxe.move_icons.mask(skill)
  if mask % (bit * 2) < bit then
    return false
  end
  return not VictoryRoadDeluxe.move_icons.common(skill, chara)
end

-- Every badge of the tag set is a VRFW move badge (a provider with a badge in VRFW.move_badge_providers), registered
-- once per VM; the set covers the game's own badge (it draws it itself).
if VictoryRoadDeluxe.move_icons.registered == nil then
  VictoryRoadDeluxe.move_icons.registered = true
  VRFW = VRFW or {}
  VRFW.move_badge_providers = VRFW.move_badge_providers or {}
  for _, b in ipairs(VictoryRoadDeluxe.move_icons.BITS) do
    table.insert(VRFW.move_badge_providers, {
      id = "VictoryRoadDeluxe.move_icons." .. b,
      badge = {
        order_key = {"VictoryRoadDeluxe", VictoryRoadDeluxe.move_icons.ORDER_KEY[b]},
        sprite = VictoryRoadDeluxe.move_icons.SPRITE[b],
        covers_game = true,
        has = function(skill, chara)
          return VictoryRoadDeluxe.move_icons.has(b, skill, chara)
        end,
      },
    })
  end
  -- The badge strip slots 2 and 3 of this mod's move plates: the technique board rows, the Builds screen's plates and
  -- the move panel row (Interface/Menus/SkillBoard/move_badge_slots.toml), the Spirit page row (Interface/Menus/Spirit/
  -- move_badge_slots.toml) and the miximax pair panel's plate (Features/Spirit/Menus/pair_panel.toml).
  table.insert(VRFW.move_badge_providers, {
    id = "VictoryRoadDeluxe.badge_slots",
    badge_slots = {
      [@crc:victoryroaddeluxe_skill_board_row_plate@] = {@crc:victoryroaddeluxe_badge_slot2_board@, @crc:victoryroaddeluxe_badge_slot3_board@},
      [@crc:victoryroaddeluxe_player_sets_build_plate@] = {@crc:victoryroaddeluxe_badge_slot2_build@, @crc:victoryroaddeluxe_badge_slot3_build@},
      [@crc:cr_ph_move_row@] = {@crc:victoryroaddeluxe_badge_slot2_move_row@, @crc:victoryroaddeluxe_badge_slot3_move_row@},
      [@crc:victoryroaddeluxe_skill_board_move_panel_row@] = {@crc:victoryroaddeluxe_badge_slot2_move_row@, @crc:victoryroaddeluxe_badge_slot3_move_row@},
      [@crc:victoryroaddeluxe_pair_plate@] = {@crc:victoryroaddeluxe_badge_slot2_pair_plate@, @crc:victoryroaddeluxe_badge_slot3_pair_plate@},
    },
  })
end

-- Draws the detail card of a move.
VictoryRoadDeluxe.move_icons.CARD_SUB_TEX = 2320109963
VictoryRoadDeluxe.move_icons.CARD_TEX = 3964676290            -- #/menu/102_team/team02/team02_02/<LG>/team02_02.g4tx
VictoryRoadDeluxe.move_icons.TAG_MESH, VictoryRoadDeluxe.move_icons.TAG_PH = @crc:_gtxt_longshoot01@, @crc:gtxt_longshoot01@
VictoryRoadDeluxe.move_icons.TAG = VictoryRoadDeluxe.move_icons.TAG or {}
VictoryRoadDeluxe.move_icons.TAG[1] = @crc:gtxt_longshoot01@              -- gtxt_longshoot01
VictoryRoadDeluxe.move_icons.TAG[2] = @crc:gtxt_counter01@              -- gtxt_counter01
VictoryRoadDeluxe.move_icons.TAG[4] = @crc:gtxt_shootblock01@               -- gtxt_shootblock01
VictoryRoadDeluxe.move_icons.TAG_LONG_COUNTER = @crc:victoryroaddeluxe_gtxt_long_counter01@

function VictoryRoadDeluxe.move_icons.log(skill, mask, L)
  -- This include runs before the menu library that holds VRFW.logger, so the logger is made on first use.
  VictoryRoadDeluxe.move_icons.logger = VictoryRoadDeluxe.move_icons.logger or VRFW.logger.new("move_icons")
  VictoryRoadDeluxe.move_icons.logger.once(skill, "card", VRFW.ids.hex_text(skill), tostring(mask), tostring(L))
end

function VictoryRoadDeluxe.move_icons_detail(L, inst, skill)
  if type(skill) ~= "number" or skill == 0 then
    return 0
  end
  local mask = VictoryRoadDeluxe.move_icons.mask(skill)
  local list = VictoryRoadDeluxe.move_icons.list(mask)
  -- Handles a long shot with a counter shot.
  local both = list[1] == 1 and list[2] == 2
  if #list == 0 or (list[1] == VRFW.move_badges.game_badge(skill) and not both) then
    return mask
  end
  local b = list[1]
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L, VictoryRoadDeluxe.move_icons.CARD_SUB_TEX, VictoryRoadDeluxe.move_icons.SPRITE[b], VictoryRoadDeluxe.move_icons.SUB_PH, 0, inst)
  -- a badge without a game tag text (the keeper clearing one) shows its icon alone
  local tag = both and VictoryRoadDeluxe.move_icons.TAG_LONG_COUNTER or VictoryRoadDeluxe.move_icons.TAG[b]
  if tag ~= nil then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L, VictoryRoadDeluxe.move_icons.CARD_TEX, tag, VictoryRoadDeluxe.move_icons.TAG_PH, 0, inst)
  end
  funcLuaMenuCommand(VictoryRoadDeluxe.move_icons.MESH_VIS, L, VictoryRoadDeluxe.move_icons.SUB_MESH, true, inst)
  funcLuaMenuCommand(VictoryRoadDeluxe.move_icons.MESH_VIS, L, VictoryRoadDeluxe.move_icons.TAG_MESH, tag ~= nil, inst)
  VictoryRoadDeluxe.move_icons.log(skill, mask, L)
  return mask
end
