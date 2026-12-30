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
VRFW.move_badges.SPRITE_CMD = 558735651
VRFW.move_badges.MESH_VIS = @crc:CMND_SET_MESH_VISIBLE@
VRFW.move_badges.ICON_TEX = 502529699             -- #/menu/200_icon/15_icon_common/icon_common.g4tx
VRFW.move_badges.SUB_MESH, VRFW.move_badges.SUB_PH = @crc:_icon_sp_sub_dmy01@, @crc:icon_sp_sub_dmy01@
VRFW.move_badges.OPEN_LAYER = @crc:CMND_OPEN_LAYER@
VRFW.move_badges.CLOSE_LAYER = @crc:CMND_CLOSE_LAYER@
VRFW.move_badges.LAYER_VIS = @crc:CMND_SET_LAYER_VISIBLE@
VRFW.move_badges.GET_PRIORITY = @crc:CMND_GET_DRAW_PRIORITY@
VRFW.move_badges.SET_PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@
VRFW.move_badges.LOCAL_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@
-- row layer -> instance -> badges its name box makes room for (a slot list with `text`), as last sent
VRFW.move_badges.text_badges = VRFW.move_badges.text_badges or {}
-- row layer -> instance -> true when the row fill running now reached the badge pass (VRFW.move_badges.row)
VRFW.move_badges.passed = VRFW.move_badges.passed or {}
VRFW.move_badges.row_shifts = VRFW.move_badges.row_shifts or {}  -- row layer -> instance -> x shift of its slots' strip
-- row layer -> instance -> {node = its root joint, scale} set by VRFW.move_badges.set_list_row_scale
VRFW.move_badges.joint_scales = VRFW.move_badges.joint_scales or {}
VRFW.move_badges.SHIFT_JOINT = @crc:soccer11_09_output@  -- the joint a shiftable slot layout hangs its quad on
-- slot layer -> instance -> true while it rides a row instance opened outside the screen's layer groups (the slot was
-- opened with that row and closes with it: VRFW.move_badges.row_opened / row_closed)
VRFW.move_badges.with_row = VRFW.move_badges.with_row or {}
-- row layer -> the player a list screen shows its moves for (VRFW.move_badges.list_player), for rows the badge pass
-- gets no player from (the retail move list ability_list_menu)
VRFW.move_badges.list_players = VRFW.move_badges.list_players or {}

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
    local value = type(key) == "table" and VRFW.host.config_optional(key[1], key[2], "number") or nil
    badge.priority = value or math.huge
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
-- covering it, or when the row has no quad: `quad` false) and the badges of the slots in order.
function VRFW.move_badges.places(skill, chara, quad)
  local shown = VRFW.move_badges.shown(skill, chara)
  if quad == false then
    return nil, shown, shown, false, 0
  end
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
local slot_lists_of = { providers = nil, n = -1, lists = nil, layers = nil, rows = nil }
function VRFW.move_badges.slot_lists()
  local providers = VRFW.move_badge_providers
  if slot_lists_of.providers == providers and slot_lists_of.n == #providers then
    return slot_lists_of.lists
  end
  local lists = {}
  slot_lists_of.providers, slot_lists_of.n, slot_lists_of.lists, slot_lists_of.layers = providers, #providers, lists, nil
  slot_lists_of.rows = nil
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

-- False when row layer L has no badge quad of its own (its slot list says `quad = false`): every badge goes to a slot.
function VRFW.move_badges.has_quad(L)
  local list = VRFW.move_badges.slot_lists()[L]
  return not (list ~= nil and list.quad == false)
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
-- shows: an unclaimed instance (opened with its screen or its row, its quad sprite-less) stays hidden. Only a set-up
-- instance is touched (VRFW.paint.ready): its setup runs this again.
function VRFW.move_badges.sync_own_slot(slot, inst)
  local layers = VRFW.host.layers      -- kept per frame entry: follow_rows asks every instance at each pass
  if not VRFW.paint.ready(slot, inst) then
    return
  end
  local claim = VRFW.move_badges.get(VRFW.move_badges.slotted, slot, inst)
  local wanted = claim ~= nil and claim.drawn == true and VRFW.paint.ready(slot, inst)
    and VRFW.move_badges.row_visible(claim.row, inst)
  if wanted then
    VRFW.move_badges.over_row(slot, inst, claim)
  end
  -- An instance not open yet reads as not shown whatever the script set (the engine hides a closed instance by its own
  -- bit, nie.exe 0x558230), so that answer cannot skip the send: at its setup, before the screen's layer group opens it,
  -- an unclaimed slot was left unhidden and then showed its sprite-less quad as a white box (owner run 2026-12-04, team
  -- dock: the player plate's move rows). The script's hide stays through the open (nie.exe 0x558340 clears only its own bit).
  if not layers.open(slot, inst) or layers.shown(slot, inst) ~= wanted then
    funcLuaMenuCommand(VRFW.move_badges.LAYER_VIS, slot, inst, wanted)
  end
end

-- The paint of a badge slot instance (VRFW.paint): runs at every setup of a slot instance (the setup puts the layout's
-- sprite-less quad in) and when a row fill changes its claim. The claimed sprite and priority go on it, then its
-- visibility; an unclaimed instance hides.
function VRFW.move_badges.paint_slot(slot, inst)
  local row = VRFW.move_badges.row_of(slot)
  if row == nil then
    return
  end
  local claim = VRFW.move_badges.get(VRFW.move_badges.slotted, slot, inst)
  if claim ~= nil then
    funcLuaMenuCommand(VRFW.move_badges.SPRITE_CMD, slot, VRFW.move_badges.ICON_TEX, claim.sprite, VRFW.move_badges.SUB_PH, 0, inst)
    funcLuaMenuCommand(VRFW.move_badges.MESH_VIS, slot, VRFW.move_badges.SUB_MESH, true, inst)
    claim.drawn, claim.priority = true, nil
    VRFW.move_badges.shift_slot(slot, inst, claim.row)
  end
  VRFW.move_badges.sync_own_slot(slot, inst)
end

-- Claims (sprite) or releases (nil) instance `inst` of slot layer `slot` (a copy of the row's badge quad, hung on row
-- layer `row`) for the row fill running now.
function VRFW.move_badges.show_own_slot(slot, inst, sprite, row)
  -- the same claim drawn on an open instance (or no claim on an unclaimed one): nothing to send. Every row fill of a
  -- player change asked and painted every slot again (owner log 2026-12-03: about 500 commands a player change).
  local held = VRFW.move_badges.get(VRFW.move_badges.slotted, slot, inst)
  if sprite == nil and held == nil then
    return
  end
  -- The sprite is already on it, but its visibility is re-derived by the fill: a slot a visibility pass hid while its
  -- row read hidden (the focus redraw of a list row) stayed hidden with an unchanged claim (owner 2026-12-08, the long
  -- shot badge of a «Habilidades» row gone after the row was focused). Only a slot that reads hidden is synced.
  if sprite ~= nil and held ~= nil and held.sprite == sprite and held.row == row and held.drawn
      and VRFW.paint.ready(slot, inst) then
    if not VRFW.host.layers.shown(slot, inst) then
      VRFW.move_badges.sync_own_slot(slot, inst)
    end
    return
  end
  local claim = nil
  if sprite ~= nil then
    claim = {row = row, sprite = sprite, drawn = false}
  end
  -- The slot opens with its screen (its layer group) or with its row (row_opened), never for a claim: a ready instance
  -- is painted now, one that is not ready yet is painted at its setup.
  VRFW.move_badges.put(VRFW.move_badges.slotted, slot, inst, claim)
  VRFW.paint.again(slot, inst)
end

-- The row layer whose slot list holds badge slot layer `layer` (nil: not a registered slot), from the slot lists'
-- reverse map (made again with them).
function VRFW.move_badges.row_of(layer)
  local lists = VRFW.move_badges.slot_lists()
  if slot_lists_of.rows == nil then
    local rows = {}
    for row, slots in pairs(lists) do
      for _, slot in ipairs(slots) do
        rows[slot] = rows[slot] or row
      end
    end
    slot_lists_of.rows = rows
  end
  return slot_lists_of.rows[layer]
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

-- Gives every claimed slot instance its row's visibility (VRFW.move_badges.sync_own_slot), so a slot never shows before
-- its sprite is painted or after the screen hid its row. Run after the plate's visibility functions and by any screen
-- that shows or hides its rows itself, on the event that did it. An unclaimed instance is hidden by its own events: the
-- paint at every setup and every open without one (VRFW.paint.every), and the paint again when its claim is released
-- (show_own_slot); nothing else shows it. Until 2026-12-03 every open instance of every slot layer was asked at each
-- pass (owner log 2026-12-03 09:43: about 2 k IS_OPEN_LAYER over 360 frames of Player Bank paging).
function VRFW.move_badges.follow_rows()
  for _, slot in ipairs(VRFW.move_badges.own_slot_layers()) do
    for inst, claim in pairs(VRFW.move_badges.slotted[slot] or {}) do
      if claim ~= nil then
        VRFW.move_badges.sync_own_slot(slot, inst)
      end
    end
  end
end

--- Sets the run-time scale of move plate instance (row, inst), a plate its screen places itself (one card, a panel's
--- plate). Its badge slots take it with no command of their own: the attach that hangs a slot on the row's _pos_base01
--- carries the row's whole transform, its local scale included (scaling the slot too drew the badges at the scale
--- squared, owner capture 2026-12-07). A row a list view places at its locators takes its scale through
--- VRFW.move_badges.set_list_row_scale instead.
function VRFW.move_badges.set_row_scale(row, inst, x, y)
  funcLuaMenuCommand(VRFW.move_badges.LOCAL_SCALE, row, x, y, 1, inst)
end

--- Sets the scale of list row instance (row, inst), a row a list view places at its locators (the move list of
--- ability_list_menu), on its root joint `node`. Its badge slots take it with no command of their own: the attach on the
--- row's _pos_base01 carries the root joint's scale like the layer scale (set_row_scale), so the slots ride the row at
--- the row's size and place. Scaling the slots' root joints too (2026-12-07 to 2026-12-09) drew the badges at the scale
--- squared, 0.44 on the 0.66 narrow list, over the names' last letters (owner capture 2026-12-09). Never the row
--- instance's layer scale: with it the list rows' badges stayed where they were drawn instead of riding their rows
--- through the list's scroll and tab changes (owner 2026-12-07). Kept per row instance and sent again at every setup of
--- the row (the setup puts the layout's scale back).
function VRFW.move_badges.set_list_row_scale(row, inst, node, s)
  VRFW.move_badges.put(VRFW.move_badges.joint_scales, row, inst, {node = node, scale = s})
  VRFW.move_badges.paint_row_scale(row, inst)
end

-- Sends the root joint scale of list row instance (row, inst), if set_list_row_scale gave it one.
function VRFW.move_badges.paint_row_scale(row, inst)
  local held = VRFW.move_badges.get(VRFW.move_badges.joint_scales, row, inst)
  if held ~= nil then
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, row, inst, held.node, held.scale, held.scale)
  end
end

-- Gives slot instance (slot, inst) the strip shift of its row instance, if a screen set one with set_row_shift: the slot
-- layout hangs its quad on SHIFT_JOINT, whose x is the shift.
function VRFW.move_badges.shift_slot(slot, inst, row)
  local dx = VRFW.move_badges.get(VRFW.move_badges.row_shifts, row, inst)
  if dx ~= nil and VRFW.paint.ready(slot, inst) then
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, slot, inst, VRFW.move_badges.SHIFT_JOINT, 0, dx)
  end
end

--- Moves the badge strip of row instance (row, inst) `dx` layout units right (0 = its layout place): a row that hides
--- part of itself lets its badges take that room (the Spirit page cut). Only for slot layouts
--- that hang their quad on SHIFT_JOINT (the move list rows of ability_list_menu).
function VRFW.move_badges.set_row_shift(row, inst, dx)
  if VRFW.move_badges.get(VRFW.move_badges.row_shifts, row, inst) == dx then
    return
  end
  VRFW.move_badges.put(VRFW.move_badges.row_shifts, row, inst, dx)
  for _, slot in ipairs(VRFW.move_badges.slots(row)) do
    VRFW.move_badges.shift_slot(slot, inst, row)
  end
end

-- Gives the slot instances of row instance (L, inst) their state after that row instance was shown or hidden.
function VRFW.move_badges.sync_row(L, inst)
  for _, slot in ipairs(VRFW.move_badges.slots(L)) do
    VRFW.move_badges.sync_own_slot(slot, inst)
  end
end

-- Row instance (L, inst) opened: a slot instance its screen did not open (the slot's setup has not run: the row opened
-- outside the screen's layer groups, as the retail shop's move rows do) opens with the row, so it closes with the row
-- too (row_closed). Its setup paints it. A slot layer in a layer group (every other screen, default flags) opens and
-- closes with its screen; a slot opened by hand for a claim stayed outside that close and could hold the closing
-- screen for ever (docs/framework/paint.md §5, 2026-12-04).
function VRFW.move_badges.row_opened(L, inst)
  inst = inst or 0
  for _, slot in ipairs(VRFW.move_badges.slots(L)) do
    if VRFW.move_badges.get(VRFW.move_badges.with_row, slot, inst) == nil and not VRFW.paint.ready(slot, inst)
        and not VRFW.host.layers.open(slot, inst) then
      VRFW.move_badges.put(VRFW.move_badges.with_row, slot, inst, true)
      funcLuaMenuCommand(VRFW.move_badges.OPEN_LAYER, slot, inst)
    end
  end
end

-- Row instance (L, inst) closes: the slot instances that opened with it close with it.
function VRFW.move_badges.row_closed(L, inst)
  inst = inst or 0
  for _, slot in ipairs(VRFW.move_badges.slots(L)) do
    if VRFW.move_badges.get(VRFW.move_badges.with_row, slot, inst) ~= nil then
      VRFW.move_badges.put(VRFW.move_badges.with_row, slot, inst, nil)
      funcLuaMenuCommand(VRFW.move_badges.CLOSE_LAYER, slot, inst)
    end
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

-- The width of row layer L's name box with `n` badges in its slots, and its slot list's `text` (nil: the row's name
-- never shares its room with the badges).
function VRFW.move_badges.text_width(L, n)
  local list = VRFW.move_badges.slot_lists()[L]
  local text = list ~= nil and list.text or nil
  if text == nil then
    return nil, nil
  end
  if n <= 0 then
    return text.size[1], text
  end
  return text.room[math.min(n, #text.room)], text
end

-- Sends the name box width of row instance (L, inst) for `n` badges.
function VRFW.move_badges.size_text(L, inst, n)
  local width, text = VRFW.move_badges.text_width(L, n)
  if width == nil then
    return
  end
  for _, node in ipairs(text.nodes) do
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, L, inst, node, width, text.size[2])
  end
end

-- Row instance (L, inst) shows `n` badges in its slots: a row whose slot list has `text` ends its name box before the
-- leftmost one (the game fits a name into its box), so a long name never runs under the badges. Sent when n changes.
function VRFW.move_badges.set_text_room(L, inst, n)
  if VRFW.move_badges.text_width(L, n) == nil or (VRFW.move_badges.get(VRFW.move_badges.text_badges, L, inst) or 0) == n then
    return
  end
  VRFW.move_badges.put(VRFW.move_badges.text_badges, L, inst, n)
  VRFW.move_badges.size_text(L, inst, n)
end

-- The paint of a row's name box at every setup of the row instance (the setup puts the layout's width back).
function VRFW.move_badges.paint_text(L, inst)
  local n = VRFW.move_badges.get(VRFW.move_badges.text_badges, L, inst)
  if n ~= nil and n > 0 then
    VRFW.move_badges.size_text(L, inst, n)
  end
end

-- Names the player (status handle, nil = none) whose moves the rows of row layer L list: those rows show the badges
-- of that player (his shout). Set by the screen when it opens the list for a player and cleared when it leaves.
function VRFW.move_badges.list_player(L, chara)
  VRFW.move_badges.list_players[L] = chara
end

-- Draws the badge row of a move row; answers the badges shown.
function VRFW.move_badges.row(L, inst, skill, chara, sub_mesh, sub_ph)
  L, inst, skill = L or 0, inst or 0, skill or 0
  sub_mesh, sub_ph = sub_mesh or VRFW.move_badges.SUB_MESH, sub_ph or VRFW.move_badges.SUB_PH
  local quad = VRFW.move_badges.has_quad(L)
  local first, rest, shown, covered, game = VRFW.move_badges.places(skill, chara, quad)
  if first ~= nil then
    funcLuaMenuCommand(VRFW.move_badges.SPRITE_CMD, L, VRFW.move_badges.ICON_TEX, first.sprite, sub_ph, 0, inst)
    funcLuaMenuCommand(VRFW.move_badges.MESH_VIS, L, sub_mesh, true, inst)
  elseif covered and game ~= 0 then
    funcLuaMenuCommand(VRFW.move_badges.MESH_VIS, L, sub_mesh, false, inst)
  end
  local slot_count = VRFW.move_badges.fill_slots(L, inst, rest)
  VRFW.move_badges.put(VRFW.move_badges.passed, L, inst, true)
  VRFW.move_badges.set_text_room(L, inst, math.min(#rest, slot_count))
  if #shown >= 2 then
    VRFW.move_badges.log(skill, shown, L, slot_count)
  end
  if quad then
    local in_quad = (first ~= nil or (not covered and game ~= 0)) and 1 or 0
    VRFW.move_frame.set_badges(L, inst, in_quad + math.min(#rest, slot_count))
  end
  return shown
end

-- VRFW move frame: the focus frame of a move row (the soccer11_09 quad `_sp_list_focus01`) takes the shape of the row's
-- visible parts. The game picks the frame of the row's cap at each fill (SetupSkillItemFocusFrame: round, keshin, keshin
-- armed, plain; plain for an empty row, whose game plate is the blank one); a mod that lays the badge strip over the
-- row's edge gives each cap one frame per badge count, a tab round the badges: a provider with
-- `frame = { "<Mod>", "<config key>" }` in VRFW.move_badge_providers, whose [config.<key>] `frames` lists the game's
-- frame sprites it redraws and [config.<key>.badges] `<frame sprite>` its frames for 0, 1, 2... badges. An empty row
-- that shows the full plate (VRFW.ui_plates.move_plate.row) asks for the round frame of its plate's circle
-- (VRFW.move_frame.set_cap). A row the game fills without a frame pass (the chara edit status screens' UpdateSkillInfo,
-- the formation's move list) keeps its layout's own frame as its cap (VRFW.move_frame.layout_caps): the quad a provider
-- resized would otherwise stretch the game frame over it. Painted at every setup of a row instance (the setup puts the
-- layout's frame back) and at the row's fill (the frame pass and the badge pass), never per frame.
VRFW.move_frame = VRFW.move_frame or {}
VRFW.move_frame.caps = VRFW.move_frame.caps or {}      -- row layer -> instance -> {sprite = the cap's frame, atlas, slot}
VRFW.move_frame.badges = VRFW.move_frame.badges or {}  -- row layer -> instance -> badges drawn over the row
-- Row layer -> the frame its layout gives the quad `_sp_list_focus01` (the cap of a row the game never frames).
VRFW.move_frame.layout_caps = VRFW.move_frame.layout_caps or {
  [@crc:soccer11_09_formation_chara_skill@] = {
    sprite = @crc:sp_list_focus01@,
    atlas = 868271091,  -- #/menu/00_soccer/soccer11/soccer11_09/<LG>/soccer11_09.g4tx (retail SetupSkillItemFocusFrame)
    slot = @crc:sp_list_focus01@,
  },
}

-- The cap of row instance (L, inst): the game's last frame pick, else its layout's own frame; nil = not a framed row.
function VRFW.move_frame.cap(L, inst)
  return VRFW.move_badges.get(VRFW.move_frame.caps, L, inst) or VRFW.move_frame.layout_caps[L]
end

-- The frames of the providers by the crc of the game frame they redraw, read once per provider list (the first
-- provider that names a frame keeps it).
local frame_policy = { providers = nil, n = -1, frames = nil }
function VRFW.move_frame.policy()
  local providers = VRFW.move_badge_providers
  if frame_policy.providers == providers and frame_policy.n == #providers then
    return frame_policy.frames
  end
  local frames = {}
  for _, provider in ipairs(providers) do
    local key = type(provider) == "table" and provider.frame or nil
    if type(key) == "table" then
      local caps = table.pack(VRFW.host.config_optional(key[1], key[2] .. ".frames", "string"))
      for i = 1, caps.n do
        local cap = caps[i]
        if type(cap) == "string" and frames[VRFW.ids.crc32(cap)] == nil then
          local names = table.pack(VRFW.host.config_optional(key[1], key[2] .. ".badges." .. cap, "string"))
          local list = {}
          for k = 1, names.n do
            if type(names[k]) == "string" then
              list[#list + 1] = VRFW.ids.crc32(names[k])
            end
          end
          if #list > 0 then
            frames[VRFW.ids.crc32(cap)] = list
          end
        end
      end
    end
  end
  frame_policy.providers, frame_policy.n, frame_policy.frames = providers, #providers, frames
  return frames
end

-- The frame sprite of row instance (L, inst): its cap's frame for its badge count (the last one a provider gives for
-- more badges), the cap's own frame when no provider redraws it.
function VRFW.move_frame.sprite(L, inst)
  local cap = VRFW.move_frame.cap(L, inst)
  local list = VRFW.move_frame.policy()[cap.sprite]
  if list == nil then
    return cap.sprite
  end
  local n = VRFW.move_badges.get(VRFW.move_frame.badges, L, inst) or 0
  return list[math.min(n, #list - 1) + 1]
end

-- Draws the frame of row instance (L, inst), once it has a cap (the game's frame pass or its layout's frame).
function VRFW.move_frame.paint(L, inst)
  local cap = VRFW.move_frame.cap(L, inst)
  if cap ~= nil then
    funcLuaMenuCommand(VRFW.move_badges.SPRITE_CMD, L, cap.atlas, VRFW.move_frame.sprite(L, inst), cap.slot, 0, inst)
  end
end

--- The game's frame pass of a move row fill (SetupSkillItemFocusFrame) run through: the frame sprite it sets is kept as
--- the row's cap and the frame the row's parts ask for is drawn instead.
function VRFW.move_frame.through(game_frame, ...)
  local overrides = { menu = { [VRFW.move_badges.SPRITE_CMD] = function(nxt, id, L, atlas, sprite, slot, z, inst)
    VRFW.move_badges.put(VRFW.move_frame.caps, L, inst, {sprite = sprite, atlas = atlas, slot = slot})
    return nxt(id, L, atlas, VRFW.move_frame.sprite(L, inst), slot, z, inst)
  end } }
  return VRFW.host.with_commands(overrides, game_frame, ...)
end

--- Row instance (L, inst) shows `n` badges over it (the badge pass): its frame follows when the count changed.
function VRFW.move_frame.set_badges(L, inst, n)
  if VRFW.move_badges.get(VRFW.move_frame.badges, L, inst) == n then
    return
  end
  VRFW.move_badges.put(VRFW.move_frame.badges, L, inst, n)
  VRFW.move_frame.paint(L, inst)
end

--- Row instance (L, inst) shows a plate whose cap is the game frame `sprite` (crc) rather than the one the fill picked:
--- its frame follows.
function VRFW.move_frame.set_cap(L, inst, sprite)
  local cap = VRFW.move_frame.cap(L, inst)
  if cap == nil or cap.sprite == sprite then
    return
  end
  VRFW.move_badges.put(VRFW.move_frame.caps, L, inst, {sprite = sprite, atlas = cap.atlas, slot = cap.slot})
  VRFW.move_frame.paint(L, inst)
end

@EARLY_WRAP@
@PAINT_EVERY@

-- The retail badge pass of every move row runs first, then the row's badges are drawn.
wrap_when_hosted("SetupCommandActionSkillInfoCategoryIcon", function(game_badge_pass)
  return function(a1, a2, a3, a4, a5, a6, a7, ...)
    local r = table.pack(game_badge_pass(a1, a2, a3, a4, a5, a6, a7, ...))
    pcall(VRFW.move_badges.row, a1, a2, a3, a7 or VRFW.move_badges.list_players[a1], a6, a5)
    return table.unpack(r, 1, r.n)
  end
end, { id = "VRFW.move_badges.rows" })

-- The badge slots and the move rows' focus frames are painted at every setup of a layer instance (VRFW.paint.every,
-- registered now or once the host settles, since this chunk can run before the paint library); a second run of the
-- chunk replaces the same id. The setup puts the layout's frame back, so the row's frame is drawn again after it.
paint_every_when_loaded("VRFW.move_badges", function(layer, inst)
  VRFW.move_badges.paint_slot(layer, inst)
  VRFW.move_frame.paint(layer, inst)
  VRFW.move_badges.paint_text(layer, inst)
  VRFW.move_badges.paint_row_scale(layer, inst)
end)

-- A row's slots follow the row's own open and close where the screen does not open them (row_opened, row_closed). A
-- slot that opened before its row hid itself, so the end of the row's open gives its slots their state (inside its
-- OnOpenLayer a row can still read hidden): MENU_SHOW_RESUME opens every layer of a screen again in the engine's order
-- (owner 2026-12-16, the skill board after its level window lost each move's second badge);
-- wired now or once the host settles, like the paint above.
local function follow_row_events()
  VRFW.host.wrap_once("OnOpenLayer", "VRFW.move_badges", function(game_open, layer, inst, ...)
    local r = table.pack(game_open(layer, inst, ...))
    if VRFW.move_badges.slot_lists()[layer] ~= nil then
      pcall(VRFW.move_badges.row_opened, layer, inst)
    end
    return table.unpack(r, 1, r.n)
  end, {create = true})
  VRFW.host.wrap_once("OnOpenEndLayer", "VRFW.move_badges", function(game_open_end, layer, inst, ...)
    local r = table.pack(game_open_end(layer, inst, ...))
    if VRFW.move_badges.slot_lists()[layer] ~= nil then
      pcall(VRFW.move_badges.sync_row, layer, inst or 0)
    end
    return table.unpack(r, 1, r.n)
  end, {create = true})
  VRFW.host.wrap_once("OnCloseLayer", "VRFW.move_badges", function(game_close, layer, inst, ...)
    if VRFW.move_badges.slot_lists()[layer] ~= nil then
      pcall(VRFW.move_badges.row_closed, layer, inst)
    end
    return game_close(layer, inst, ...)
  end, {create = true})
  -- A list view hides the row instances that hold no row itself, with no script call and no layer callback, then
  -- calls OnListLayerAllUpdated (retail item_menu hides its pieces there): the slots of a hidden row hide with it (a
  -- shorter tab, a filter) and show again with it (VRFW.host.layers drops its shown answers at the same call).
  VRFW.host.wrap_once("OnListLayerAllUpdated", "VRFW.move_badges", function(game_update, ...)
    local r = table.pack(game_update(...))
    pcall(VRFW.move_badges.follow_rows)
    return table.unpack(r, 1, r.n)
  end, {create = true})
  -- A list row fill that ends without the badge pass (the retail move list returns before it for a row with no move)
  -- releases the row's slots: the row instance (list rows are a ring) kept the badges of the move it held before.
  -- A handler of the menu's host, so a fill the row memo halts (Skills/Patches/ability_list_menu/125_row_memo.lua) skips
  -- it: over the host's dispatcher it took a halted fill for a row with no move and hid the badges until the next draw.
  VRFW.host.wrap("UpdateListItem", function(game_fill)
    return function(layer, inst, ...)
      local rows = VRFW.move_badges.slot_lists()[layer] ~= nil and type(inst) == "number"
      if rows then
        VRFW.move_badges.put(VRFW.move_badges.passed, layer, inst, nil)
      end
      local r = table.pack(game_fill(layer, inst, ...))
      if rows and VRFW.move_badges.get(VRFW.move_badges.passed, layer, inst) == nil then
        pcall(VRFW.move_badges.row, layer, inst, 0, nil)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.move_badges.list_fill", stem = VRFW.host.script() })
end
if type(VRFW.host) == "table" and type(VRFW.paint) == "table" then
  follow_row_events()
else
  VRFW.host_queue = VRFW.host_queue or {}
  table.insert(VRFW.host_queue, { "call", follow_row_events })
end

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
      -- the move list row's name box (x 151..599) ends 4 px before the leftmost badge it shows: slots 1-3 start at
      -- x 558, 516, 474 (Menus/MoveBadges/move_badge_slots.toml)
      [@crc:team08_02_ability_list_item@] = {@crc:vrfw_badge_slot1_list@, @crc:vrfw_badge_slot2_list@, @crc:vrfw_badge_slot3_list@,
        quad = false, text = {nodes = {@crc:_text_list01_on@, @crc:_text_list01_off@}, size = {448, 54}, room = {403, 361, 319}}},
    },
  }
  table.insert(VRFW.move_badge_providers, VRFW.move_badges.slot_provider)
end
