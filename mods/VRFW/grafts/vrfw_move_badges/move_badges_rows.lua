-- VRFW move badges: the badges a move row shows right of the move's name, from every mod that registers one.
-- A mod registers a badge by adding a provider with a badge to the framework's provider list:
-- table.insert(VRFW.move_badge_providers, { id = "<Mod>.<name>", badge = { order_key = { "<Mod>", "<config key>" },
-- sprite, has, covers_game } }); its priority is the number at that key of its mod's [config].
-- A mod that hangs badge slot layers on a row layer registers them in drawing order:
-- table.insert(VRFW.move_badge_providers, { id = "<Mod>.<name>", badge_slots = { [row layer] = { slot 2, slot 3 } } }).
-- The retail badge pass (SetupCommandActionSkillInfoCategoryIcon) runs first; then the row's badges sit in one strip from
-- right to left in priority order: the first in the row's badge quad, the next ones in the row's slots 2, 3... to its
-- left (each slot layout keeps the retail quad's size and baseline and moves it one step left per slot), never on top of
-- each other. Every move plate layer has its slots (VRFW registers the retail rows and its own cards, each mod its own
-- plates); a badge beyond a row's slots is not drawn. The list is read at draw time, so this chunk and the mods' run at
-- load in any order.

VRFW = VRFW or {}
VRFW.move_badges = VRFW.move_badges or {}
VRFW.move_badge_providers = VRFW.move_badge_providers or {}
VRFW.move_badges.slotted = VRFW.move_badges.slotted or {}  -- slot layer -> instance -> claim of the row fill, while shown

VRFW.move_badges.SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@          -- (skill, 9) -> ok, category
VRFW.move_badges.SKILL_FLAG = 3029125066          -- (skill, bit) -> ok, has (skillEffectBitFlag)
VRFW.move_badges.CONFIG_GET = @crc:CMND_VRFW_CONFIG_GET@
VRFW.move_badges.SPRITE_CMD = 558735651
VRFW.move_badges.MESH_VIS = @crc:CMND_SET_MESH_VISIBLE@
VRFW.move_badges.ICON_TEX = 502529699             -- #/menu/200_icon/15_icon_common/icon_common.g4tx
VRFW.move_badges.SUB_MESH, VRFW.move_badges.SUB_PH = 559600405, 3992937973
VRFW.move_badges.IS_OPEN_LAYER = @crc:CMND_IS_OPEN_LAYER@
VRFW.move_badges.OPEN_LAYER = @crc:CMND_OPEN_LAYER@
VRFW.move_badges.LAYER_VIS = @crc:CMND_SET_LAYER_VISIBLE@
VRFW.move_badges.IS_LAYER_VIS = @crc:CMND_IS_LAYER_VISIBLE@
VRFW.move_badges.LAYER_COUNT = @crc:CMND_GET_CREATE_LAYER_NUM@
VRFW.move_badges.GET_PRIORITY = @crc:CMND_GET_DRAW_PRIORITY@
VRFW.move_badges.SET_PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@
VRFW.move_badges.LOCAL_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@
VRFW.move_badges.row_scales = VRFW.move_badges.row_scales or {}  -- row layer -> instance -> {x, y} set at run time

function VRFW.move_badges.flag(skill, bit)
  local r, has = VRFW.host.command(VRFW.move_badges.SKILL_FLAG, skill, bit)
  return r == true and has == true
end

function VRFW.move_badges.category(skill)
  local r, cat = VRFW.host.command(VRFW.move_badges.SKILL_INFO, skill, 9)
  if r then
    return cat
  end
  return nil
end

-- The badge the retail pass draws for this move: 1 long shot, 2 counter shot, 4 shot block, 0 none.
function VRFW.move_badges.game_badge(skill)
  local cat = VRFW.move_badges.category(skill)
  if cat == 1 then
    if VRFW.move_badges.flag(skill, 8) then
      return 0
    elseif VRFW.move_badges.flag(skill, 4) then
      return 1
    elseif VRFW.move_badges.flag(skill, 16) then
      return 2
    end
  elseif cat == 3 and VRFW.move_badges.flag(skill, 16) then
    return 4
  end
  return 0
end

-- The registered badges (the providers that carry one).
function VRFW.move_badges.registered()
  local list = {}
  for _, provider in ipairs(VRFW.move_badge_providers) do
    local badge = type(provider) == "table" and provider.badge or nil
    if type(badge) == "table" and type(badge.has) == "function" then
      badge.id = provider.id
      list[#list + 1] = badge
    end
  end
  return list
end

-- The priority of a badge: the number at its order_key in its mod's [config], read once per VM; none sorts last.
function VRFW.move_badges.priority(badge)
  if badge.priority == nil then
    local key = badge.order_key
    local value = type(key) == "table" and VRFW.host.command(VRFW.move_badges.CONFIG_GET, key[1], key[2]) or nil
    badge.priority = tonumber(value) or math.huge
  end
  return badge.priority
end

-- The registered badges in drawing order (their priority, then their id).
function VRFW.move_badges.sorted()
  local list = VRFW.move_badges.registered()
  table.sort(list, function(x, y)
    local px, py = VRFW.move_badges.priority(x), VRFW.move_badges.priority(y)
    if px ~= py then
      return px < py
    end
    return tostring(x.id) < tostring(y.id)
  end)
  return list
end

-- True when a registered badge set redraws the game's own badge (the game's badge then never stays by itself).
function VRFW.move_badges.game_covered()
  for _, badge in ipairs(VRFW.move_badges.registered()) do
    if badge.covers_game == true then
      return true
    end
  end
  return false
end

-- The badges move `skill` of player `chara` shows, in drawing order.
function VRFW.move_badges.shown(skill, chara)
  local out = {}
  if type(skill) ~= "number" or skill == 0 then
    return out
  end
  for _, badge in ipairs(VRFW.move_badges.sorted()) do
    local ok, has = pcall(badge.has, skill, chara)
    if ok and has == true and badge.sprite ~= nil then
      out[#out + 1] = badge
    end
  end
  return out
end

-- The badge row of a move: the badge of the row's own quad (nil while the game's own badge keeps it, no badge set
-- covering it) and the badges of slots 2, 3... in order.
function VRFW.move_badges.places(skill, chara)
  local shown = VRFW.move_badges.shown(skill, chara)
  local covered = VRFW.move_badges.game_covered()
  local game = (type(skill) == "number" and skill ~= 0) and VRFW.move_badges.game_badge(skill) or 0
  local rest = {}
  local first = nil
  if covered or game == 0 then
    first = shown[1]
  end
  for i = (first ~= nil and 2 or 1), #shown do
    rest[#rest + 1] = shown[i]
  end
  return first, rest, shown, covered, game
end

function VRFW.move_badges.get(t, L, inst)
  local r = t[L]
  return r ~= nil and r[inst] or nil
end

function VRFW.move_badges.put(t, L, inst, v)
  local r = t[L]
  if r == nil then
    r = {}
    t[L] = r
  end
  r[inst] = v
end

-- Every slot list the mods register: row layer -> slot layers in drawing order (slot 2 first). Built again only when a
-- provider registers (follow_rows asked it at every plate visibility pass, a new table each time).
local slot_lists_of = { providers = nil, n = -1, lists = nil, layers = nil }
function VRFW.move_badges.slot_lists()
  local providers = VRFW.move_badge_providers
  if slot_lists_of.providers == providers and slot_lists_of.n == #providers then
    return slot_lists_of.lists
  end
  local lists = {}
  slot_lists_of.providers, slot_lists_of.n, slot_lists_of.lists, slot_lists_of.layers = providers, #providers, lists, nil
  for _, provider in ipairs(providers) do
    local rows = type(provider) == "table" and provider.badge_slots or nil
    if type(rows) == "table" then
      for row, slots in pairs(rows) do
        if lists[row] == nil and type(slots) == "table" then
          lists[row] = slots
        end
      end
    end
  end
  return lists
end

-- The badge slot layers of row layer L that this menu has, slot 2 first.
function VRFW.move_badges.slots(L)
  local out = {}
  for _, slot in ipairs(VRFW.move_badges.slot_lists()[L] or {}) do
    if VRFW.host.layer_exists(slot) then
      out[#out + 1] = slot
    end
  end
  return out
end

-- Keeps a shown slot instance drawn just over its row instance: a screen that raises its rows' draw priority (the
-- technique board's plates, its move panel) would otherwise draw the plate over the slot.
function VRFW.move_badges.over_row(slot, inst, claim)
  local row_priority = funcLuaMenuCommand(VRFW.move_badges.GET_PRIORITY, claim.row, inst)
  if type(row_priority) == "number" and claim.priority ~= row_priority + 1 then
    funcLuaMenuCommand(VRFW.move_badges.SET_PRIORITY, slot, inst, row_priority + 1, true)
    claim.priority = row_priority + 1
  end
end

-- Shows instance `inst` of slot layer `slot` only while a row fill claims it, its sprite is painted on it and that row
-- shows: an unclaimed instance (opened with its row, its quad sprite-less) stays hidden.
function VRFW.move_badges.sync_own_slot(slot, inst)
  local layers = VRFW.host.layers      -- kept per frame entry: follow_rows asks every instance at each pass
  if not layers.open(slot, inst) then
    return
  end
  local claim = VRFW.move_badges.get(VRFW.move_badges.slotted, slot, inst)
  local wanted = claim ~= nil and claim.drawn == true and VRFW.paint.ready(slot, inst)
    and VRFW.move_badges.row_visible(claim.row, inst)
  if wanted then
    VRFW.move_badges.over_row(slot, inst, claim)
  end
  if layers.shown(slot, inst) ~= wanted then
    funcLuaMenuCommand(VRFW.move_badges.LAYER_VIS, slot, inst, wanted)
  end
end

-- The paint of a badge slot instance (VRFW.paint): runs at every setup of a slot instance (the setup puts the layout's
-- sprite-less quad in) and when a row fill changes its claim. The claimed sprite, scale and priority go on it, then its
-- visibility; an unclaimed instance hides.
function VRFW.move_badges.paint_slot(slot, inst)
  if not VRFW.move_badges.is_slot(slot) then
    return
  end
  local claim = VRFW.move_badges.get(VRFW.move_badges.slotted, slot, inst)
  if claim ~= nil then
    funcLuaMenuCommand(VRFW.move_badges.SPRITE_CMD, slot, VRFW.move_badges.ICON_TEX, claim.sprite, VRFW.move_badges.SUB_PH, 0, inst)
    funcLuaMenuCommand(VRFW.move_badges.MESH_VIS, slot, VRFW.move_badges.SUB_MESH, true, inst)
    claim.drawn, claim.priority = true, nil
    VRFW.move_badges.scale_slot(slot, inst, claim.row)
  end
  VRFW.move_badges.sync_own_slot(slot, inst)
end

-- Claims (sprite) or releases (nil) instance `inst` of slot layer `slot` (a copy of the row's badge quad, hung on row
-- layer `row`) for the row fill running now.
function VRFW.move_badges.show_own_slot(slot, inst, sprite, row)
  local claim = nil
  if sprite ~= nil then
    claim = {row = row, sprite = sprite, drawn = false}
  end
  -- The claim is in before the instance opens, so its setup paints it.
  VRFW.move_badges.put(VRFW.move_badges.slotted, slot, inst, claim)
  if claim ~= nil and funcLuaMenuCommand(VRFW.move_badges.IS_OPEN_LAYER, slot, inst) ~= true then
    funcLuaMenuCommand(VRFW.move_badges.OPEN_LAYER, slot, inst)
  end
  -- A ready instance is painted now; one that is not ready yet is painted at its setup.
  VRFW.paint.again(slot, inst)
end

-- True when `layer` is a registered badge slot layer.
function VRFW.move_badges.is_slot(layer)
  for _, slots in pairs(VRFW.move_badges.slot_lists()) do
    for _, slot in ipairs(slots) do
      if slot == layer then
        return true
      end
    end
  end
  return false
end

-- True while instance `inst` of row layer `row` is open and visible.
function VRFW.move_badges.row_visible(row, inst)
  return VRFW.host.layers.open(row, inst) and VRFW.host.layers.shown(row, inst)
end

-- Every registered slot layer that this menu has. Kept once every registered slot is found (a menu's layers stay while
-- its VM lives); while one is missing (its layout loading, or a slot of another menu) the list is made again.
function VRFW.move_badges.own_slot_layers()
  local lists = VRFW.move_badges.slot_lists()
  if slot_lists_of.layers ~= nil then
    return slot_lists_of.layers
  end
  local layers, seen, all = {}, {}, true
  for _, slots in pairs(lists) do
    if type(slots) == "table" then
      for _, slot in ipairs(slots) do
        if not seen[slot] then
          seen[slot] = true
          if VRFW.host.layer_exists(slot) then
            layers[#layers + 1] = slot
          else
            all = false
          end
        end
      end
    end
  end
  if all then
    slot_lists_of.layers = layers
  end
  return layers
end

-- Gives every open slot instance its visibility (VRFW.move_badges.sync_own_slot), so a slot never shows unclaimed,
-- before its sprite is painted, or after the screen hid its row. Run after the plate's visibility functions and by any
-- screen that shows or hides its rows itself, on the event that did it.
function VRFW.move_badges.follow_rows()
  for _, slot in ipairs(VRFW.move_badges.own_slot_layers()) do
    local count = VRFW.host.layers.count(slot)
    for inst = 0, count - 1 do
      VRFW.move_badges.sync_own_slot(slot, inst)
    end
  end
end

-- Gives slot instance (slot, inst) the run-time scale of its row instance, if a screen set one with set_row_scale: a
-- slot hangs on its row's _pos_base01 for its place only and is sized like its row (the same layer scale).
function VRFW.move_badges.scale_slot(slot, inst, row)
  local scale = VRFW.move_badges.get(VRFW.move_badges.row_scales, row, inst)
  if scale ~= nil and funcLuaMenuCommand(VRFW.move_badges.IS_OPEN_LAYER, slot, inst) == true then
    funcLuaMenuCommand(VRFW.move_badges.LOCAL_SCALE, slot, scale[1], scale[2], 1, inst)
  end
end

--- Sets the run-time scale of move plate instance (row, inst) and of its badge slots (the one way a screen scales a
--- plate at run time, so its badges keep the plate's size).
function VRFW.move_badges.set_row_scale(row, inst, x, y)
  funcLuaMenuCommand(VRFW.move_badges.LOCAL_SCALE, row, x, y, 1, inst)
  VRFW.move_badges.put(VRFW.move_badges.row_scales, row, inst, {x, y})
  for _, slot in ipairs(VRFW.move_badges.slots(row)) do
    VRFW.move_badges.scale_slot(slot, inst, row)
  end
end

-- Gives the slot instances of row instance (L, inst) their state after that row instance was shown or hidden.
function VRFW.move_badges.sync_row(L, inst)
  for _, slot in ipairs(VRFW.move_badges.slots(L)) do
    VRFW.move_badges.sync_own_slot(slot, inst)
  end
end

-- Fills slots 2, 3... of row instance (L, inst) with `rest` in order and releases the slots left over; answers the
-- number of slots the row has.
function VRFW.move_badges.fill_slots(L, inst, rest)
  local slots = VRFW.move_badges.slots(L)
  for k, slot in ipairs(slots) do
    local badge = rest[k]
    VRFW.move_badges.show_own_slot(slot, inst, badge ~= nil and badge.sprite or nil, L)
  end
  return #slots
end

function VRFW.move_badges.log(skill, shown, L, slot_count)
  -- This include runs before the menu library that holds VRFW.logger, so the logger is made on first use.
  VRFW.move_badges.logger = VRFW.move_badges.logger or VRFW.logger.new("move_badges")
  local ids = {}
  for _, badge in ipairs(shown) do
    ids[#ids + 1] = tostring(badge.id)
  end
  VRFW.move_badges.logger.once(skill, "row", VRFW.ids.hex_text(skill), table.concat(ids, "+"), tostring(L),
    "slots", tostring(slot_count))
end

-- Draws the badge row of a move row; answers the badges shown.
function VRFW.move_badges.row(L, inst, skill, chara, sub_mesh, sub_ph)
  L, inst, skill = L or 0, inst or 0, skill or 0
  sub_mesh, sub_ph = sub_mesh or VRFW.move_badges.SUB_MESH, sub_ph or VRFW.move_badges.SUB_PH
  local first, rest, shown, covered, game = VRFW.move_badges.places(skill, chara)
  if first ~= nil then
    funcLuaMenuCommand(VRFW.move_badges.SPRITE_CMD, L, VRFW.move_badges.ICON_TEX, first.sprite, sub_ph, 0, inst)
    funcLuaMenuCommand(VRFW.move_badges.MESH_VIS, L, sub_mesh, true, inst)
  elseif covered and game ~= 0 then
    funcLuaMenuCommand(VRFW.move_badges.MESH_VIS, L, sub_mesh, false, inst)
  end
  local slot_count = VRFW.move_badges.fill_slots(L, inst, rest)
  if #shown >= 2 then
    VRFW.move_badges.log(skill, shown, L, slot_count)
  end
  return shown
end

@EARLY_WRAP@
@PAINT_EVERY@

-- The retail badge pass of every move row runs first, then the row's badges are drawn.
wrap_when_hosted("SetupCommandActionSkillInfoCategoryIcon", function(game_badge_pass)
  return function(a1, a2, a3, a4, a5, a6, a7, ...)
    local r = table.pack(game_badge_pass(a1, a2, a3, a4, a5, a6, a7, ...))
    pcall(VRFW.move_badges.row, a1, a2, a3, a7, a6, a5)
    return table.unpack(r, 1, r.n)
  end
end, { id = "VRFW.move_badges.rows" })

-- The badge slots are painted at every setup of a layer instance (VRFW.paint.every, registered now or once the host
-- settles, since this chunk can run before the paint library); a second run of the chunk replaces the same id.
paint_every_when_loaded("VRFW.move_badges", function(layer, inst)
  VRFW.move_badges.paint_slot(layer, inst)
end)

-- The badge provider of the VRFW move plate (VRFW.ui_plates.move_plate), registered once per VM.
if VRFW.move_badges.plate_provider == nil then
  VRFW.move_badges.plate_provider = {
    id = "VRFW.move_badges",
    has_badge = function(move, chara)
      -- the row's own quad shows a registered badge, or the game's own one when no badge set covers it
      local ok, first, _, _, covered, game = pcall(VRFW.move_badges.places, move, chara)
      return ok and (first ~= nil or (not covered and game ~= 0))
    end,
  }
  VRFW.move_badge_providers = VRFW.move_badge_providers or {}
  table.insert(VRFW.move_badge_providers, VRFW.move_badges.plate_provider)
end

-- The badge strip slots 2 and 3 of the retail move rows and of the pick window's card (VRFW Interface/Menus/MoveBadges/
-- move_badge_slots.toml, Interface/Menus/pick_overlay.toml), for every mod's badges; registered once per VM.
if VRFW.move_badges.slot_provider == nil then
  VRFW.move_badges.slot_provider = {
    id = "VRFW.badge_slots",
    badge_slots = {
      [@crc:soccer08_10_cmd_act_skill_cmd@] = {@crc:vrfw_badge_slot2_cmd@, @crc:vrfw_badge_slot3_cmd@},
      [@crc:soccer08_10_cmd_act_skill_cmd_override@] = {@crc:vrfw_badge_slot2_cmd_override@, @crc:vrfw_badge_slot3_cmd_override@},
      [@crc:soccer11_09_formation_chara_skill@] = {@crc:vrfw_badge_slot2_skill@, @crc:vrfw_badge_slot3_skill@},
      [@crc:vrfw_pick_card@] = {@crc:vrfw_badge_slot2_pick_card@, @crc:vrfw_badge_slot3_pick_card@},
    },
  }
  table.insert(VRFW.move_badge_providers, VRFW.move_badges.slot_provider)
end
