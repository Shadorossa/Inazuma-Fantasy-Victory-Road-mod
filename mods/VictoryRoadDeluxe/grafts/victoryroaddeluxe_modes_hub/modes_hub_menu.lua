-- victoryroaddeluxe_modes_hub_menu (plain Lua 5.2 source): VictoryRoadDeluxe's «Game modes» scene (docs/framework/modes-hub.md).
-- A root menu: the main menu's «Game modes» button resets straight into it. The modes that are on on mode host
-- `modes_hub` are its groups; a group's cards are its entries (the modes on the host named after its key), or the
-- group's own card when it has none. Every group starts a page of up to three places, each a card or a column of the
-- cards that declare one column key ([mode.card] column: wide and short cards top to bottom, together as tall as one
-- card), and the centre of the header bar shows one icon per group, no plate, the shown one bright and full size and the
-- others dimmed and smaller, between the L1 and R1 prompts that switch them, with the shown group's name under the bar. The cards are the slot screen's (VRFW.slot_card), paged by VRFW.card_pages: each card
-- is the mode's picture with its crest in the middle and the mode's name under it. The focused card is the full-size
-- bright one with the game's green cursor at its left edge; the others are smaller and dimmed. Left / right move the
-- focus among the shown group's places only, up / down inside a column of cards; L1 / R1 alone switch the group tab.
-- Accept starts the focused card's mode
-- through the mode engine. A card whose game row asks a question of its own (a saved Battle Bay campaign: Continue or
-- New game) asks it here first, as a column of option bands over the card; the option chosen answers the game's own
-- question, which is never seen. The mouse pointer works as on the framework's other card screens (VRFW.pointer
-- through the screen kit): resting on a card, an option or a group tab lights it, a click enters a card or chooses an option, and a
-- click on a tab, an L1 / R1 prompt or an arrow does what its key does, a click on a footer guide sends its key. The tab row sits in the centre of the shortcut
-- bar of the header (docs/framework/modes-hub.md section 24): the scene shows no centred actions of its own there.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

--- Internal: The loader finds this screen's VM by this global function (the `require` of graft.toml's [[hooks]]).
function VictoryRoadDeluxe_modes_hub_menu_screen()
end

local HOST = "modes_hub"                        -- the mode host of the groups
local SCREEN = "victoryroaddeluxe_modes_hub_menu"  -- this menu: a root_menu mode comes back to it
local MENU = @crc:victoryroaddeluxe_modes_hub_menu@
local L_ROW = @crc:save01_02_list_item@         -- the cards' top bands, the arrows, the group tabs, their prompts and title
local L_WINDOW_BASE = @crc:save01_03_detail_window_attach_base@
local L_WINDOW = @crc:save01_04_savedata_detail_window@
local L_HEADER = @crc:mainmenu90_01_header@
local L_HEADER_TEXT = @crc:_text_sub_title02@
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@
local L_GUIDE_TEXT = @crc:_text_guide01@
local L_CURSOR = @crc:cmn05_01_cursor@
-- the retail «next match» badge of the Estadio BB menu (its orange text style and its rival's crest), drawn over the focused card
local L_BANNER = @crc:vs11_01_next_stage_guide@
local BANNER_TEXT = @crc:_text_btn_next01@
local BANNER_EMBLEM = @crc:_emblem_s_dmy01@
local BANNER_EMBLEM_TEXTURE = @crc:emblem_s_dmy01@
local BANNER_CREST = 6                          -- the team info column of a team's crest
local L_BUTTON_GUIDE = @crc:mainmenu01_06_base_button_guide@
local L_KEY_GUIDES = {[@crc:mainmenu01_07_button_guide@] = true, [@crc:mainmenu01_10_return_arrow_button_guide@] = true}
local CURSOR_LOCATOR = @crc:cursor@
local WINDOW_ARROW = @crc:_save_arrow_01@       -- the retail arrow of the window base, not used here
-- the attach labels of the first three windows (names of the slot screen's window base, VRFW's Features/MenuEngine/Menus/save_slots.toml)
local WINDOW_LABELS = {@crc:vrfw_slot_win01@, @crc:evt_slot_win02@, @crc:evt_slot_win03@, @crc:evt_slot_win04@,
  @crc:vrfw_slot_win05@, @crc:vrfw_slot_win06@}
-- the menu sounds ([config.modes_hub] sound_<kind>), read in OnInit: kind -> the sound's id
local SOUND_KINDS = {"move", "pick", "back", "refused"}
-- the OnFunction ids of the row's keys (Features/ModesHub/Menus/menu.toml)
local FN_PREVIOUS, FN_NEXT, FN_ACCEPT = @crc:victoryroaddeluxe_modes_previous@, @crc:victoryroaddeluxe_modes_next@, @crc:victoryroaddeluxe_modes_accept@
local FN_TAB_PREVIOUS, FN_TAB_NEXT = @crc:victoryroaddeluxe_modes_tab_previous@, @crc:victoryroaddeluxe_modes_tab_next@
local FN_WHEEL_UP, FN_WHEEL_DOWN = @crc:victoryroaddeluxe_modes_wheel_up@, @crc:victoryroaddeluxe_modes_wheel_down@
local FN_UP, FN_DOWN = @crc:victoryroaddeluxe_modes_key_up@, @crc:victoryroaddeluxe_modes_key_down@
local KEY_PAGE_NEXT, KEY_ENTER = @crc:CMD_FUNCR1@, @crc:CMD_ENTER@
local T_TITLE = "VictoryRoadDeluxe.GameModes"
local T_LOCKED = "VictoryRoadDeluxe.ModesHub.Locked"
local T_PAGE = "VictoryRoadDeluxe.ModesHub.Page"
-- the version tag of a lock reason text and the clause the mode engine reports for a mode locked until an update
local VERSION_TAG = "{version}"
local UPDATE_CLAUSE = "^update (.+)$"

-- A page: up to three places side by side, each a full card or a column of wide and short cards ([config.modes_hub]
-- stack_*), at most CARD_LIMIT cards in all (the screen's window instances: Features/ModesHub/Menus/menu.toml; band instances
-- 0 .. CARD_LIMIT - 1 are the cards' bands). The full cards draw on instances 0 .. STACK_FIRST - 1, the cards of a
-- column on STACK_FIRST .. CARD_LIMIT - 1, laid out wide and short once when the scene opens, so a page holds at most
-- that many cards in columns (VRFW.card_pages stack_limit). Distances in px from the cards' attach point (y up), as on
-- the slot screen; each part's origin from the card's centre comes from the card's geometry (VRFW.slot_card.geometry),
-- read in OnInit.
local PAGE_SIZE = 3
local CARD_LIMIT = 6
local STACK_FIRST = PAGE_SIZE
local PAGE = {                                               -- (one card's centre to the next: [config.modes_hub] page_pitch)
  slide = 240, frames = 8,                                   -- a new page comes in from this far, in this many frames
  moment = "VictoryRoadDeluxe.modes_hub:",                   -- and its group's key: the page is on screen (VRFW.guide.moment)
}
-- Band instances past the cards (the screen has BAND_INSTANCES: Features/ModesHub/Menus/menu.toml): the two arrows (at the pictures'
-- middle, their place and size [config.modes_hub] arrow_*), the L1 and R1 prompts at the ends of the tab row (their
-- glyph texts), the shown group's name, then the group tabs ([config.modes_hub] tab_limit of them, from TAB_FIRST).
-- Under each arrow, on band instances icon_first and icon_first + 1, the icon of the group the arrow leads to.
local ARROWS = {first = 6, icon_first = 22, sprites = {"vrfw_plain_arrow_l", "vrfw_plain_arrow_r"}, shown = {}, widths = {},
  pulsing = {},                                 -- pulsing[k] = the press factor the loader pulses arrow k at
  icon_widths = {},                             -- icon_widths[k] = the width of the group icon under arrow k, nil while hidden
  hover = nil}                                  -- the arrow (1 or 2) under the mouse pointer, drawn at its pressed size
-- The prompts' glyphs come from VRFW.menu_keys in OnInit: the patch files that build VRFW run after this chunk.
local PROMPTS = {first = 8, glyphs = {}}
-- the last band instances: the options of a card's own question, top to bottom (the group tabs end before the arrows'
-- icons, which come before them); `veil` is the band of the dark veil drawn over the cards while the question stands
local CHOICE = {first = 24, limit = 3, veil = 33}
-- the page dots above the cards (owner 2026-12-09: a section of 2 or more pages shows one dot per page): band instance
-- `ring` is the current dot's light outline, drawn under it; the dots are band instances first .. first + limit - 1
-- (their row, sizes and colours: VRFW.page_dots.plan, VRFW's [config.page_dots])
local DOTS = {ring = 34, first = 35, limit = 8, warned = false}
local TAB_FIRST = 12
-- the lock row of a locked card («padlock | Update X»: the [config.modes_hub] lock_icon sprite, then lock_separator and
-- its mode's lock reason), one band per card instance: a band of its own drawn over the card's picture, since a text
-- node keeps its layout box and the card's own band text cannot move. The full cards' rows are band instances
-- LOCK_LINE_FIRST .. + STACK_FIRST - 1, the column cards' rows LOCK_STACK_FIRST .. + (CARD_LIMIT - STACK_FIRST) - 1.
local LOCK_LINE_FIRST = 27
local LOCK_STACK_FIRST = 30
-- the tab row is moved onto the header bar's centre line by reading where its first tab is drawn: up to FIT_TRIES times,
-- FIT_WAIT frames after each move, until it is within FIT_TOLERANCE px of the bar's line
local FIT_TRIES, FIT_WAIT, FIT_TOLERANCE = 8, 2, 1
local BAND_INSTANCES = 43
-- The band's joints a tab and a prompt lay out again (VRFW's Features/MenuEngine/Menus/save_slots.toml lays them out for a card's band): the
-- plates, the icon dummies, the title texts and the touch area.
local BAND_JOINTS = {
  plates = {"_list_base_s01_on", "_list_base_s01_off", "_list_base_s01_ol", "_list_base_s01_ok"},
  icons = {"_list_icon_dmy_s01_on", "_list_icon_dmy_s01_off", "_list_icon_dmy_s01_ok"},
  texts = {"_text_list01_on", "_text_list01_off"},
  touch = "_touch_list01",
  cursor = "_pos_atc_cur",
}
-- the window's joints a card lays out again: the picture (VRFW's Features/MenuEngine/Menus/save_slots.toml `_save_info_base01`) and
-- the focus frame, drawn on the window's story picture (`_savedata_story_img01_dmy`, a plain quad drawn over the
-- picture), so it takes the picture's own place, size and scale (docs/framework/modes-hub.md §51)
local WINDOW_JOINTS = {body = "_save_info_base01", frame = "_savedata_story_img01_dmy"}
-- the colour preset of the frame quad's material (VRFW's vrfw_save01_04_card, Menus/save_slots.toml): MATERIAL_COLOR
-- tints the white frame sprite with the contrast colour (§59)
local FRAME_TINT = @crc:vrfw_slot_card_story_tint@
-- The name bar behind each card's name (Menus/card_name_bar.toml, §60): bar instance i rides window instance i on the
-- window's origin (the attach row's trace `<layer>:<joint>`), its text is the card's name and the game's text plate
-- refit sizes the three-slice bar to it; its material preset takes the contrast colour. The layer opens with no group
-- (Menus/menu.toml flags [0, 0, 0, 0, 1, 0], as the windows): the script opens bar i after window i, and the scene waits
-- for the last bar's setup (`ready`) before it lays the bars out.
local L_NAME = @crc:victoryroaddeluxe_modes_hub_card_name@
local NAME = {text = @crc:_text_mode01@, bar = @crc:title_base01@, tint = @crc:victoryroaddeluxe_modes_hub_name_tint@,
  trace = "victoryroaddeluxe_modes_hub_card_name:_pos_base01", ready = false}
-- the sprite targets of the band's plates: a card's band, a prompt and the group's name draw no plate
local PLATE_TARGETS = {"list_base_s01_on", "list_base_s01_off", "list_base_s01_ol", "list_base_s01_ok"}
local BLANK_PLATE = "vrfw_plain_blank"          -- the blank sprite of VRFW.screen_art.PLAIN that stands for no plate
-- The materials a card's look tints (MATERIAL_COLOR): the band's icon dummies (the mode's white icon in the theme's
-- colour, greyed with the card; an arrow in the same colour).
local MATERIALS = {icons = {@crc:list_icon_dmy_s01_on_mat_01@, @crc:list_icon_dmy_s01_ok_mat_01@, @crc:list_icon_dmy_s01_off_mat_01@}}
-- The framework's own card bodies (sprites of VRFW.slot_card.ATLAS): a mode without a picture, and a locked mode.
local OWN_CARD = {plain = {on = "vrfw_slot_card_on", off = "vrfw_slot_card_off"},
  locked = {on = "vrfw_slot_card_locked_on", off = "vrfw_slot_card_locked_off"}}
local PICTURES_PAINT = "VictoryRoadDeluxe.modes_hub.pictures"   -- the id of the pictures' waits (VRFW.paint.texture)
local OPEN_WAIT_FRAMES = 3                      -- frames between the layers' open and the first page, as on the slot screen
local OPEN_LATE_FRAMES = 300                    -- a scene still not open after this many frames is logged as a warning

local Log, Kit, Card
local groups = {}           -- the modes on the host, in its order
local cards = {}            -- every card in page order: {mode, host (the host that lists it)}
local sizes = {}            -- how many cards each group has, in group order
local stacks = {}           -- the column key of every card, in page order ("" = a place of its own)
local pages = nil           -- VRFW.card_pages over `cards`, one group per page run
local placer = nil          -- VRFW.layer_carousel: puts the card instances
local layout = nil          -- [config.modes_hub]: the tab row's, the group name's and the cards' layout; nil = no tab row
local windows_ready, rows_open, opened, open_wait = false, false, false, OPEN_WAIT_FRAMES
local open_frames = 0       -- frames since OnInit while the scene is not open
local shown = {size = 0, focus = nil, tab = nil, tabs = 0, instances = {}, cards_at = {}}
local slide = {frame = 0, direction = 1}
local waiting = {}          -- pictures the page drew while they were still loading: path -> true
local PictureIn             -- runs when a picture comes in: the page is drawn again once none it drew is loading
local co = nil              -- the scene's coroutine: a mode start, or the way out
local picker = nil          -- the question asked over the focused card: {card, options (text keys), focus (0-based), fade (frames shown)}
local tab_row = {y = 0, fitted = false, tries = 0, wait = 0, xs = {}, widths = {}}   -- the tab row in the header bar
local band_scales = {}      -- band instance -> the size the tab row last drew it at (its pointer zone follows it)
local zone_map = nil        -- the names of the pointer's zones last logged, so the map is logged when it changes
-- the pointer's zones as last laid: `zones` (the tracker), `news` (the input news they were laid at), `moving` (the cards
-- or the tabs moved in that frame, so the next frame lays them again at their final place), `picker` (the question they
-- were laid for)
local pointer_zones = {zones = nil, news = nil, moving = false, picker = nil}
-- the cards' and the arrows' animated look: `tween` (VRFW.tween: a card's focus 0..1 by its place, an arrow's press by
-- "arrow1" / "arrow2"), `rgb` (the icons' and the arrows' theme colour, 0..1), `aspects` (icon sprite -> width / height),
-- `keep` (icon sprite -> whether it keeps its own colours), `tints` (card band instance -> its icon's colour)
local look = {tween = nil, rgb = {1, 1, 1}, aspects = {}, keep = {}, tints = {}, framed = nil,  -- framed: the window instance showing the frame
  named = {}, bars = {}, frame_rgb = nil}  -- named[i]: window i shows a name (its bar is wanted); bars[i]: the bar's shown look {visible, alpha}; frame_rgb: the focus frame's colour

local sounds = {}           -- sound kind -> its id ([config.modes_hub] sound_<kind>)

-- a text key in the game's language ("" when no mod declares it)
local function Text(key)
  return Kit.text(VRFW.ids.crc32(key))
end

-- the scene's menu sounds of [config.modes_hub]; a kind with no sound named there is logged and stays silent
local function ReadSounds()
  sounds = {}
  for _, kind in ipairs(SOUND_KINDS) do
    local name = VRFW.host.config_or_warn("VictoryRoadDeluxe", "modes_hub.sound_" .. kind, "string")
    if name ~= nil and name ~= "" then
      sounds[kind] = VRFW.ids.crc32(name)
    else
      Log.warn("VictoryRoadDeluxe options.toml [config.modes_hub] has no sound_" .. kind, ": that sound stays silent")
    end
  end
end

-- plays the menu sound of `kind` ("move", "pick", "back" or "refused"), once, for the interaction that asked it
local function Sound(kind)
  if sounds[kind] ~= nil then
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, sounds[kind])
  end
end

-- the atlas and the sprite of an `<atlas>:<sprite>` reference (split at the last colon); nil when it names none
local function SpriteReference(reference)
  return tostring(reference or ""):match("^(.+):([^:]+)$")
end

-- the width over the height of icon sprite `sprite` ([config.modes_hub_icon_aspect], by sprite name), read once; a
-- sprite with no aspect there is drawn square and logged once
local function IconAspect(sprite)
  local key = sprite or ""
  if look.aspects[key] == nil then
    local aspect = sprite ~= nil and VRFW.host.config_optional("VictoryRoadDeluxe", "modes_hub_icon_aspect." .. sprite, "number") or nil
    if aspect == nil or aspect <= 0 then
      Log.warn("VictoryRoadDeluxe options.toml [config.modes_hub_icon_aspect] has no", tostring(sprite), ": drawn square")
      aspect = 1
    end
    look.aspects[key] = aspect
  end
  return look.aspects[key]
end

-- the colour icon sprite `sprite` is drawn in: its own colours (white tint) when [config.modes_hub_icon_keep_colours]
-- names it, else the theme's colour of the icons; read once per sprite
local function IconTint(sprite)
  local key = sprite or ""
  if look.keep[key] == nil then
    look.keep[key] = sprite ~= nil and VRFW.host.config_optional("VictoryRoadDeluxe", "modes_hub_icon_keep_colours." .. sprite, "boolean") == true
  end
  return look.keep[key] and {1, 1, 1} or look.rgb
end

-- the `<atlas>:<sprite>` reference of the icon on mode `m`'s card: its [config.modes_hub_card_icon] entry (by the mode's
-- id), else the mode's own icon
local function CardIcon(m)
  local id = tostring(m.key):match("([^.]+)$")
  local reference = VRFW.host.config_optional("VictoryRoadDeluxe", "modes_hub_card_icon." .. id, "string")
  if reference ~= nil and reference ~= "" then
    return reference
  end
  return m.icon
end

-- the landscape picture of mode `m`'s full card (its [add.card] wide_image), nil when the mode has none (its own
-- picture is drawn then, fitted to the card's shape)
local function WideArt(m)
  if (m.card_wide_image or "") ~= "" then
    return m.card_wide_image
  end
  return nil
end

-- the tab row's, the group name's and the cards' layout: [config.modes_hub] of VictoryRoadDeluxe's options.toml, with
-- the band's height of [config.slot_card] (nil when a key is missing: no tab row, no group name)
local function SceneLayout()
  local read = {}
  local keys = {"tab_gap", "tab_scale", "tab_limit", "tab_icon_height", "tab_priority",
    "prompt_style", "prompt_scale", "prompt_width", "text_shift", "row_y", "card_off_scale",
    "choice_y", "choice_pitch", "choice_width", "choice_scale", "choice_style", "choice_fade_frames", "choice_veil_sprite",
    "choice_veil_alpha", "choice_veil_width", "choice_veil_height", "card_width", "tab_off_alpha", "tab_off_size",
    "stack_width", "stack_gap", "stack_title_gap", "banner_dx", "banner_lift",
    "locked_label_y", "locked_label_style", "focus_frames", "focus_easing", "card_off_shade", "card_icon_height",
    "card_icon_top", "stack_icon_height", "stack_icon_top", "card_icon_colour", "arrow_x", "arrow_height",
    "arrow_pulse", "arrow_pulse_frames", "arrow_press", "arrow_hover", "arrow_icon_height", "arrow_icon_dy",
    "shape_width", "shape_height", "shape_title_gap", "card_columns", "page_pitch", "frame_sprite", "frame_width",
    "frame_height", "frame_colour_key", "frame_colour_row", "name_bar_sprite", "name_bar_lift", "name_bar_scale",
    "stack_name_bar_scale", "lock_line", "stack_frame_sprite", "stack_frame_height",
    "card_icon_dx", "stack_icon_dx", "cursor_gap", "lock_icon", "lock_icon_height", "lock_icon_gap", "lock_separator",
    "stack_locked_label_y", "stack_lock_scale", "stack_height", "dot_lift"}
  for _, key in ipairs(keys) do
    read[key] = VRFW.host.config_or_warn("VictoryRoadDeluxe", "modes_hub." .. key)
    if read[key] == nil then
      return nil
    end
  end
  read.band_height = VRFW.host.config_or_warn("VRFW", "slot_card.band_height", "number")
  read.card_height = VRFW.host.config_or_warn("VRFW", "slot_card.height", "number")
  if read.band_height == nil or read.card_height == nil then
    return nil
  end
  read.tab_limit = math.min(read.tab_limit, ARROWS.icon_first - TAB_FIRST)
  -- the slot screen's full picture (every card's picture is centred where it was) and a full card's own picture: the
  -- slanted landscape card of [config.modes_hub] shape_width x shape_height (docs/plans/modes-hub-team-photo.md §2)
  read.full_height = read.card_height - read.band_height
  read.picture_height = read.shape_height
  return read
end

-- the picture's centre from the card band's origin (the band itself draws nothing), with the row moved by row_y
local function PictureCentreY()
  return Card.geometry().centre_y - layout.band_height / 2 + layout.row_y
end

-- the groups and their cards: a group's entries, or the group's own card when it has none; a group without entries
-- and without a card picture of its own (a group that only gathers other modes' cards, as Experience and Minigames) is left out
-- puts the entries whose run is in progress (their row asks Continue / New game) first within their own column, so the
-- cursor lands on them; the other entries keep their places and their order
local function FrontInProgress(entries)
  local slots_of, running = {}, {}
  for slot, entry in ipairs(entries) do
    local column = entry.card_column or ""
    if column ~= "" then
      slots_of[column] = slots_of[column] or {}
      table.insert(slots_of[column], slot)
    end
    running[entry] = entry.action == "direct" and VRFW.mode.direct_row_asks(entry)
  end
  local ordered = {table.unpack(entries)}
  for _, slots in pairs(slots_of) do
    local members = {}
    for _, slot in ipairs(slots) do
      members[#members + 1] = entries[slot]
    end
    local front, rest = {}, {}
    for _, entry in ipairs(members) do
      table.insert(running[entry] and front or rest, entry)
    end
    for k, slot in ipairs(slots) do
      ordered[slot] = k <= #front and front[k] or rest[k - #front]
    end
  end
  return ordered
end

local function ReadCards()
  groups, cards, sizes, stacks = {}, {}, {}, {}
  for _, group in ipairs(VRFW.mode.entries(HOST)) do
    local entries = FrontInProgress(VRFW.mode.entries(group.key))
    if #entries > 0 or WideArt(group) ~= nil then
      groups[#groups + 1] = group
      if #entries == 0 then
        cards[#cards + 1] = {mode = group, host = HOST}
        stacks[#cards] = ""
      end
      for _, entry in ipairs(entries) do
        cards[#cards + 1] = {mode = entry, host = group.key}
        stacks[#cards] = layout ~= nil and layout.card_columns and entry.card_column or ""
      end
      sizes[#groups] = math.max(1, #entries)
    end
  end
end

-- the body of mode `m`'s card: its atlas path and its sprites with and without the focus: its landscape picture
-- ([mode.card] wide_image), in a column (`stacked`) its wide and short picture (column_image) or else the landscape one
-- stretched to that shape. A locked mode shows the grey twins of its pictures (made at build by the image type, the
-- VRFW image style locked_mode_card); one without a picture gets the framework's body
local function CardArt(m, stacked)
  local image, image_off = WideArt(m), WideArt(m)
  if not m.unlocked and image ~= nil then
    image, image_off = m.card_wide_image_locked, m.card_wide_image_locked
  end
  if stacked and (m.card_column_image or "") ~= "" then
    image, image_off = m.card_column_image, m.card_column_image_off
    if not m.unlocked then
      image, image_off = m.card_column_image_locked, m.card_column_image_off_locked
    end
  end
  local atlas, on = SpriteReference(image)
  local _, off = SpriteReference(image_off)
  if atlas == nil then
    local own = m.unlocked and OWN_CARD.plain or OWN_CARD.locked
    return VRFW.slot_card.ATLAS, own.on, own.off
  end
  return atlas, on, off or on
end

-- Returns the text that says why locked mode `m` is locked, with the update version of its [add.unlock] locked_until filled in.
local function LockText(m)
  local reason = m.lock_reason ~= "" and Text(m.lock_reason) or ""
  if reason == "" then
    return Text(T_LOCKED)
  end
  local _, _, _, missing = VRFW.host.command(VRFW.commands.VRFW_MODE_UNLOCKED, m.key)
  for clause in tostring(missing or ""):gmatch("[^,]+") do
    local version = clause:match(UPDATE_CLAUSE)
    if version ~= nil then
      return (reason:gsub(VERSION_TAG, function() return version end))
    end
  end
  return reason
end

-- the line under the cards for mode `m`: its description, or why it is locked
local function GuideText(m)
  if m.unlocked then
    return VRFW.mode.text(m.key, "description")
  end
  return LockText(m)
end

-- loads every atlas the cards and the tabs draw from (the menu's own resource loader)
local function LoadTextures()
  local asked = {}
  local function Load(path)
    if path ~= nil and not asked[path] then
      asked[path] = true
      VRFW.paint.texture(path, PICTURES_PAINT, PictureIn)
    end
  end
  Load(VRFW.slot_card.ATLAS)
  Load(VRFW.screen_art.PLAIN)
  for _, card in ipairs(cards) do
    Load((CardArt(card.mode)))
    Load((CardArt(card.mode, true)))
    Load((SpriteReference(card.mode.icon)))
    Load((SpriteReference(CardIcon(card.mode))))
  end
  for _, group in ipairs(groups) do
    Load((SpriteReference(group.icon)))
  end
  if layout ~= nil then
    Load((SpriteReference(layout.lock_icon)))
  end
end

-- Answers the hash of atlas `path` and notes a texture that is still loading, so the page is drawn again once it has loaded.
local function Texture(path)
  if not VRFW.paint.texture(path, PICTURES_PAINT, PictureIn) then
    waiting[path] = true
  end
  return VRFW.ids.crc32(path)
end

-- draws mode `m`'s icon on group tab `i`, alone on the tab
local function TabIcon(i, m)
  local icon_atlas, icon = SpriteReference(m.icon)
  Card.band_icons_visible(i, icon_atlas ~= nil)
  if icon_atlas ~= nil then
    Card.band_icon(i, Texture(icon_atlas), VRFW.ids.crc32(icon), VRFW.ids.crc32(icon))
  end
end

-- the band and window instance of card `k` (0-based) of the shown page (MapInstances)
local function Instance(k)
  return shown.instances[k] or k
end

-- the shown page's card (0-based) drawn on instance `i`, or nil when it draws none
local function CardAt(i)
  return shown.cards_at[i]
end

-- gives every card of the shown page its instance: a full card the next of 0 .. STACK_FIRST - 1, a card of a column
-- the next of STACK_FIRST .. CARD_LIMIT - 1 (the pager keeps a page within both)
local function MapInstances()
  local first, size = pages:cards_of(pages:page())
  shown.instances, shown.cards_at = {}, {}
  local full, stacked = 0, STACK_FIRST
  for k = 0, size - 1 do
    local _, _, _, in_column = pages:spot(first + k)
    local i = in_column and stacked or full
    if in_column then
      stacked = stacked + 1
    else
      full = full + 1
    end
    shown.instances[k], shown.cards_at[i] = i, k
  end
end

-- writes the band texts of instance `i` in text style `style` (its name)
local function TextStyle(i, style)
  for _, joint in ipairs(BAND_JOINTS.texts) do
    funcLuaMenuCommand(VRFW.commands.TEXT_STYLE, L_ROW, i, VRFW.ids.crc32(joint), VRFW.ids.crc32(style))
  end
end

-- the lock row band of card instance `i`, or nil when the scene draws no lock rows ([config.modes_hub] lock_line)
local function LockLine(i)
  if layout == nil or not layout.lock_line then
    return nil
  end
  if i < STACK_FIRST then
    return LOCK_LINE_FIRST + i
  end
  return LOCK_STACK_FIRST + i - STACK_FIRST
end

-- the padlock of a lock row: its width and height in band px ([config.modes_hub] lock_icon_height, as wide as the
-- sprite's aspect makes it)
local function LockIconSize()
  local _, sprite = SpriteReference(layout.lock_icon)
  return layout.lock_icon_height * IconAspect(sprite), layout.lock_icon_height
end

-- writes the lock row of card instance `i` for mode `m`: lock_separator and the mode's lock reason as the band's text,
-- the padlock lock_icon_gap px left of the text, the two centred together on the band's text centre (the band is moved
-- by half the padlock and its gap in PlaceLockLine, so the whole row is centred on the card); a blank row when `m` is
-- not locked
local function FillLockLine(i, m)
  local line = LockLine(i)
  if line == nil then
    return
  end
  local text = m.unlocked and "" or (layout.lock_separator .. LockText(m))
  Card.band_text(line, text)
  if text == "" then
    return
  end
  local width = VRFW.text_fold.measure(L_ROW, line, VRFW.ids.crc32(BAND_JOINTS.texts[1]), text)
  if width == nil then
    if not look.lock_unmeasured then
      look.lock_unmeasured = true
      Log.warn("lock row: its text could not be measured: the padlock is drawn at the text's centre")
    end
    width = 0
  end
  local icon_width, icon_height = LockIconSize()
  local left = layout.text_shift - width / 2 - layout.lock_icon_gap - icon_width
  for _, joint in ipairs(BAND_JOINTS.icons) do
    local node = VRFW.ids.crc32(joint)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, line, node, 0, left)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, line, node, 1, icon_height / 2)
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, L_ROW, line, node, icon_width, icon_height)
  end
end

-- draws the white icon of mode `m` on card band `i`, centred near the top of its picture ([config.modes_hub]
-- card_icon_* on a full card, stack_icon_* on a card of a column): the band's icon dummies laid out around it, as wide
-- as the sprite's aspect makes it at that height (the band's origin is its centre; a column card's picture is centred
-- where a full card's is, LayOutCardWindow)
local function FillCardIcon(i, m)
  local atlas, sprite = SpriteReference(CardIcon(m))
  Card.band_icons_visible(i, atlas ~= nil and layout ~= nil)
  if atlas == nil or layout == nil then
    return
  end
  Card.band_icon(i, Texture(atlas), VRFW.ids.crc32(sprite), VRFW.ids.crc32(sprite))
  look.tints[i] = IconTint(sprite)
  local stacked = i >= STACK_FIRST
  local height = stacked and layout.stack_icon_height or layout.card_icon_height
  local width = height * IconAspect(sprite)
  local picture = stacked and layout.stack_height or layout.picture_height
  local top = PictureCentreY() - layout.row_y + picture / 2 - (stacked and layout.stack_icon_top or layout.card_icon_top)
  local dx = stacked and layout.stack_icon_dx or layout.card_icon_dx
  for _, joint in ipairs(BAND_JOINTS.icons) do
    local node = VRFW.ids.crc32(joint)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, i, node, 0, dx - width / 2)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, i, node, 1, top)
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, L_ROW, i, node, width, height)
  end
end

-- writes `text` (nil: none) as the name on the name bar of window instance `i`: the game's text plate refit sizes the
-- bar to the text once, here; the bar shows with its card (PlaceNameBar)
local function FillNameBar(i, text)
  look.named[i] = text ~= nil and text ~= ""
  if look.named[i] then
    funcLuaMenuCommand(VRFW.commands.SET_MENU_TEXT_STRING, L_NAME, NAME.text, text, i)
    funcLuaMenuCommand(VRFW.commands.UPDATE_TEXT_PLATE, L_NAME, i, NAME.text)
  end
end

-- shows the name bar of window instance `i` with `alpha` while its card is shown and named, else hides it; a command
-- only when its look changes (the attach carries the bar with the window's place and size, not its visibility or alpha)
local function PlaceNameBar(i, shown_card, alpha)
  local visible = shown_card and look.named[i] == true
  local bar = look.bars[i] or {}
  look.bars[i] = bar
  if bar.visible ~= visible then
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_NAME, i, visible)
    bar.visible = visible
  end
  if visible and bar.alpha ~= alpha then
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, L_NAME, i, 0, alpha)
    bar.alpha = alpha
  end
end

-- draws mode `m` as card `k` (0-based) of the shown page: its picture as the body (the crest or a locked mode's padlock
-- in its middle), its white icon near the top and its name under it, a locked mode's reason on its lock line; the band
-- on top draws no plate (BlankPlates). Every card draws its focused picture: the grey of a card without the focus is
-- its picture's colour (CardLook), so it eases with the focus.
local function FillCard(k, m)
  local i = Instance(k)
  Card.bare_band(i)
  FillCardIcon(i, m)
  FillLockLine(i, m)
  local atlas, on = CardArt(m, i >= STACK_FIRST)
  Card.window_body(i, Texture(atlas), VRFW.ids.crc32(on))
  -- a locked card's portrait picture has the mode's name baked in, so the title box stays empty there; its landscape
  -- picture does not
  local named = m.unlocked or (i < STACK_FIRST and WideArt(m) ~= nil)
  local name = named and VRFW.mode.text(m.key, "name") or ""
  if layout == nil then
    Card.window_title(i, name)   -- no scene layout: no name bars laid out, the window's own title box
    return
  end
  -- the name is drawn on the card's name bar (§60), the window's own title box stays empty
  Card.window_title(i, "")
  FillNameBar(i, name)
end

-- lays window instance `i` out as a card of a column, once when the scene opens (before the carousel reads the
-- instances' places): the picture [config.modes_hub] stack_width wide and a third of a full card's picture tall. A
-- text node keeps the box of its layout (the menu commands that move a quad do not move it), so the name stays in the
-- card's title box (VRFW [config.slot_card] title_bottom) and the picture is laid out around it: its bottom
-- stack_title_gap px under the box. The whole window then moves up so the picture's centre is where a full card's
-- picture's centre is (the column moves each card to its row; the band, its pointer box and its cursor stay there).
local function LayOutCardWindow(i, width, height, title_gap)
  local geometry = Card.geometry()
  local full_centre = geometry.body_top - layout.full_height / 2
  local centre = geometry.title_bottom - title_gap + height / 2
  local body = VRFW.ids.crc32(WINDOW_JOINTS.body)
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_WINDOW, i, body, 0, -width / 2)
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_WINDOW, i, body, 1, centre + height / 2)
  funcLuaMenuCommand(VRFW.commands.NODE_SIZE, L_WINDOW, i, body, width, height)
  local x, y, z = funcLuaMenuCommand(VRFW.commands.GET_LAYER_LOCAL_POS, L_WINDOW, i)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_WINDOW, tonumber(x) or 0,
    (tonumber(y) or 0) + full_centre - centre, tonumber(z) or 0, i)
  return centre
end

-- r, g, b (0..1) of the menus' contrast colour: the served theme's palette key [config.modes_hub] frame_colour_key, else
-- the stored colour of the row frame_colour_row ("#RRGGBB" kept as its 24-bit number); nil when neither answers
local function ContrastColour()
  local r, g, b = VRFW.host.command(VRFW.commands.VRFW_THEME_COLOR, layout.frame_colour_key)
  if type(r) == "number" and type(g) == "number" and type(b) == "number" then
    return r / 255, g / 255, b / 255
  end
  -- the row's colour also while its parent row (the theme) is off: a view argument, the stored value comes second
  local v, stored = VRFW.host.command(VRFW.commands.VRFW_OPTION_GET, layout.frame_colour_row, 0)
  v = type(v) == "number" and v or stored
  if type(v) ~= "number" then
    return nil
  end
  return math.floor(v / 65536) % 256 / 255, math.floor(v / 256) % 256 / 255, v % 256 / 255
end

-- lays the focus frame of window instance `i` out once when the scene opens, hidden (ShowFrame shows it): the frame
-- sprite of the card's shape ([config.modes_hub] frame_sprite on a full card, stack_frame_sprite on a card of a column)
-- on the window's frame quad, frame_width x the frame's height, centred on the picture whose centre is `centre`. The
-- quad is a plain sprite target of the card's own window, so the frame keeps the picture's slant and size exactly. The
-- sprite is white: ShowFrame tints it with the contrast colour when it shows it.
local function LayOutFrame(i, centre)
  local stacked = i >= STACK_FIRST
  local atlas, sprite = SpriteReference(stacked and layout.stack_frame_sprite or layout.frame_sprite)
  funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, L_WINDOW, Card.NODES.STORY_IMG, false, i)
  if atlas == nil then
    Log.warn("[config.modes_hub]", stacked and "stack_frame_sprite" or "frame_sprite", "is no sprite: no focus frame")
    return
  end
  local width, height = layout.frame_width, stacked and layout.stack_frame_height or layout.frame_height
  local node = VRFW.ids.crc32(WINDOW_JOINTS.frame)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_WINDOW, Texture(atlas), VRFW.ids.crc32(sprite), Card.NODES.STORY_IMG_NODE, 0, i)
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_WINDOW, i, node, 0, -width / 2)
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_WINDOW, i, node, 1, centre + height / 2)
  funcLuaMenuCommand(VRFW.commands.NODE_SIZE, L_WINDOW, i, node, width, height)
end

-- lays the name bar of window instance `i` out once when the scene opens, hidden until its card is filled and shown:
-- hung on the window's origin, its middle name_bar_lift px over the bottom of the window's title box (where the
-- card's name was), name_bar_scale (stack_name_bar_scale on a card of a column) of the retail label's size, the white
-- bar sprite ([config.modes_hub] name_bar_sprite) tinted `rgb` (nil: drawn white), drawn at `priority`
local function LayOutNameBar(i, rgb, priority)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, L_WINDOW, i, VRFW.ids.crc32(NAME.trace), true)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_NAME, 0, Card.geometry().title_bottom + layout.name_bar_lift, 0, i)
  local scale = i >= STACK_FIRST and layout.stack_name_bar_scale or layout.name_bar_scale
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L_NAME, scale, scale, 1, i)
  funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L_NAME, i, priority, true)
  local atlas, sprite = SpriteReference(layout.name_bar_sprite)
  if atlas == nil then
    Log.warn("[config.modes_hub] name_bar_sprite is no sprite: the retail bar")
  else
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_NAME, Texture(atlas), VRFW.ids.crc32(sprite), NAME.bar, 0, i)
    if rgb ~= nil then
      funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, L_NAME, i, NAME.tint, rgb[1], rgb[2], rgb[3])
    end
  end
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_NAME, i, false)
  look.bars[i] = {visible = false}
  look.named[i] = false
end

-- draws no plate on band instance `i`: every plate of it is the blank sprite, whatever focus look it plays
local function BlankPlates(i)
  for _, target in ipairs(PLATE_TARGETS) do
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_ROW, Texture(VRFW.screen_art.PLAIN), VRFW.ids.crc32(BLANK_PLATE),
      VRFW.ids.crc32(target), 0, i)
  end
end

-- lays band instance `i` out as a tab or prompt of the tab row: `width` wide with an icon `icon_width` x `icon_height`
-- (px in band units, before the tab's scale): the plates and the touch area that wide, the icon centred on them, the
-- texts filling them in a centred style; the touch area as tall as the icon and moved `touch_shift` px right (a
-- prompt's: onto its glyph, which stays where the layout puts the text box), so it covers the pointer's zone (PointerZones)
local function LayOutTabBand(i, width, icon_width, icon_height, touch_shift)
  local height = layout.band_height
  local function Box(joint, w, h, shift)
    local node = VRFW.ids.crc32(joint)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, i, node, 0, (shift or 0) - w / 2)
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, i, node, 1, h / 2)
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, L_ROW, i, node, w, h)
  end
  for _, joint in ipairs(BAND_JOINTS.plates) do
    Box(joint, width, height)
  end
  for _, joint in ipairs(BAND_JOINTS.icons) do
    Box(joint, icon_width, icon_height)
  end
  for _, joint in ipairs(BAND_JOINTS.texts) do
    Box(joint, width, height)
  end
  Box(BAND_JOINTS.touch, width, icon_height, touch_shift)
end

-- where card `k` (0-based) of the shown page sits: its x and y from the cards' attach point (the page centred
-- whatever its number of places; a column's cards one card's height and [config.modes_hub] stack_gap apart, centred
-- on the row) and its size before the focus (1: a column's cards are drawn wide and short, never shrunk)
local function CardPlace(k)
  local first = pages:cards_of(pages:page())
  local place, row, rows = pages:spot(first + k)
  local x = VRFW.card_pages.centred(place, math.max(1, pages:places()), layout ~= nil and layout.page_pitch or 0)
  local y = layout ~= nil and layout.row_y or 0
  if layout == nil or rows <= 1 then
    return x, y, 1
  end
  return x, y - VRFW.card_pages.centred(row, rows, layout.stack_height + layout.stack_gap), 1
end

-- how far the card at `place` is in its focused look, 0..1, as eased now: 1 for the focused card, 0 for the others
local function FocusWeight(place)
  local target = place == shown.focus and 1 or 0
  return look.tween ~= nil and look.tween:value(place, target) or target
end

-- the focus's part of the size of the card at `place`: 1 for the focused card, card_off_scale for the others, eased
local function FocusScale(place)
  if layout == nil then
    return 1
  end
  return layout.card_off_scale + (1 - layout.card_off_scale) * FocusWeight(place)
end

-- shows the focus frame on card `k` (0-based) of the shown page and on no other card (k nil: on none): the window
-- instance's own frame quad (LayOutFrame), so it moves, scales and fades with the card; the shown quad takes the
-- contrast colour read when the scene opened (look.frame_rgb; nil: drawn white), as retail tints a quad it shows
local function ShowFrame(k)
  local i = k ~= nil and Instance(k) or nil
  if i == look.framed then
    return
  end
  if look.framed ~= nil then
    funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, L_WINDOW, Card.NODES.STORY_IMG, false, look.framed)
  end
  if i ~= nil then
    funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, L_WINDOW, Card.NODES.STORY_IMG, true, i)
    local rgb = look.frame_rgb
    if rgb ~= nil then
      funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, L_WINDOW, i, FRAME_TINT, rgb[1], rgb[2], rgb[3])
    end
  end
  look.framed = i
end

-- tints card instance `i` (card `place` of the shown page): its icon in the theme's colour with the focus and
-- card_off_shade of it without, eased. The window's picture takes no tint: the window object's only colour preset is the
-- focus frame's (§59, §63). A locked mode's picture is its grey twin (CardArt); its icon has VRFW's disabled card look (VRFW.disabled_rows.paint_card) with or without the focus, its
-- texts (name, padlock and lock line) as drawn.
local function CardLook(i, place)
  if layout == nil then
    return
  end
  local c = look.tints[i] or look.rgb
  local shade = layout.card_off_shade + (1 - layout.card_off_shade) * FocusWeight(place)
  if not cards[pages:cards_of(pages:page()) + place + 1].mode.unlocked then
    for _, material in ipairs(MATERIALS.icons) do
      VRFW.disabled_rows.paint_card(L_ROW, i, material, c)
    end
    return
  end
  for _, material in ipairs(MATERIALS.icons) do
    funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, L_ROW, i, material, c[1] * shade, c[2] * shade, c[3] * shade)
  end
end

-- the size of the card at `place` (a card of the shown page, 0-based): its place's size, times its focus's part
local function CardScale(place)
  local _, _, size = CardPlace(place)
  return size * FocusScale(place)
end

-- lays the lock row bands out once the scene opens: no plate, the padlock ([config.modes_hub] lock_icon) in its own
-- colours as the icon, the locked_label_style text, drawn over the cards' pictures
local function SetupLockLines()
  if layout == nil or LockLine(0) == nil then
    return
  end
  local atlas, sprite = SpriteReference(layout.lock_icon)
  local priority = math.max(funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, L_ROW, 0) or 0,
    funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, L_WINDOW, 0) or 0)
  for i = 0, CARD_LIMIT - 1 do
    local line = LockLine(i)
    Card.bare_band(line)
    BlankPlates(line)
    TextStyle(line, layout.locked_label_style)
    Card.band_icons_visible(line, atlas ~= nil)
    if atlas ~= nil then
      Card.band_icon(line, Texture(atlas), VRFW.ids.crc32(sprite), VRFW.ids.crc32(sprite))
    end
    funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L_ROW, line, priority + 1, true)
  end
end

-- lays the question's bands out once the scene opens, in front of the cards, hidden: the veil at `priority` (its plates
-- the [config.modes_hub] choice_veil_sprite tinted black, choice_veil_width x choice_veil_height px about the pictures'
-- centre, no touch area) and the options one above it
local function SetupChoice(priority)
  local atlas, sprite = SpriteReference(layout.choice_veil_sprite)
  CHOICE.veil_ready = atlas ~= nil
  if atlas == nil then
    Log.warn("[config.modes_hub] choice_veil_sprite", layout.choice_veil_sprite, "is no sprite: the question has no veil")
  end
  Card.bare_band(CHOICE.veil)
  for _, target in ipairs(PLATE_TARGETS) do
    if atlas ~= nil then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_ROW, Texture(atlas), VRFW.ids.crc32(sprite), VRFW.ids.crc32(target), 0, CHOICE.veil)
    end
    funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, L_ROW, CHOICE.veil, VRFW.ids.crc32(target .. "_mat_01"), 0, 0, 0)
  end
  local touch = VRFW.ids.crc32(BAND_JOINTS.touch)
  funcLuaMenuCommand(VRFW.commands.NODE_SIZE, L_ROW, CHOICE.veil, touch, 0, 0)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_ROW, 0, PictureCentreY(), 0, CHOICE.veil)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L_ROW, layout.choice_veil_width / layout.card_width,
    layout.choice_veil_height / layout.band_height, 1, CHOICE.veil)
  funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L_ROW, CHOICE.veil, priority, true)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, CHOICE.veil, false)
  for k = 0, CHOICE.limit - 1 do
    funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L_ROW, CHOICE.first + k, priority + 1, true)
  end
end

-- puts the lock row of card instance `i` (card `k` of the shown page, nil when it draws none) on the card placed `shift`
-- px aside with `alpha`: its centre [config.modes_hub] locked_label_y px under the picture's top on a full card,
-- stack_locked_label_y on a card of a column (drawn stack_lock_scale times smaller there), the row (padlock, gap and
-- text) centred on the card (the band's text box sits text_shift px right of its origin), scaled about the picture's
-- centre as the carousel scales the card; shown only on a locked mode's card
local function PlaceLockLine(i, k, shift, alpha)
  local line = LockLine(i)
  if line == nil then
    return
  end
  local visible = k ~= nil and not cards[pages:cards_of(pages:page()) + k + 1].mode.unlocked
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, line, visible)
  if not visible then
    return
  end
  local stacked = i >= STACK_FIRST
  local x, y = CardPlace(k)
  local scale = CardScale(k) * (stacked and layout.stack_lock_scale or 1)
  local picture = stacked and layout.stack_height or layout.picture_height
  local label_y = stacked and layout.stack_locked_label_y or layout.locked_label_y
  local centre_y = y - layout.row_y + PictureCentreY()   -- the picture's centre, which the carousel scales about
  local icon_width = LockIconSize()
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_ROW,
    x + shift + scale * ((icon_width + layout.lock_icon_gap) / 2 - layout.text_shift),
    centre_y + CardScale(k) * (picture / 2 - label_y), 0, line)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L_ROW, scale, scale, 1, line)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, L_ROW, line, 0, alpha)
end

-- puts the cards of the shown page `shift` px aside with `alpha`, with their lock lines; an instance that draws no card
-- is hidden
local function PlaceCards(shift, alpha)
  for i = 0, CARD_LIMIT - 1 do
    local k = CardAt(i)
    if k ~= nil then
      local x, y = CardPlace(k)
      placer:put(i, x + shift, y, CardScale(k), alpha, true)
      CardLook(i, k)
    else
      placer:put(i, 0, 0, 1, 0, false)
    end
    PlaceNameBar(i, k ~= nil and layout ~= nil, alpha)
    PlaceLockLine(i, k, shift, alpha)
  end
  ShowFrame(shown.focus)
end

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.modes_hub = VictoryRoadDeluxe.modes_hub or {}

--- Advanced: Where the shown page's cards stand on screen: left, top, width, height round their pictures (px of the
--- 1920x1080 screen, y down), read from each card's band where the carousel put it; nothing while no card is placed.
--- A guide stop's `find` (docs/framework/guide.md).
function VictoryRoadDeluxe.modes_hub.cards_place()
  if layout == nil then
    return nil
  end
  local off = PictureCentreY() - layout.row_y   -- the picture's centre from its band's origin (y up)
  local l, t, r, b
  for i = 0, CARD_LIMIT - 1 do
    local k = CardAt(i)
    local gx, gy = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_ROW, i)
    if k ~= nil and type(gx) == "number" and type(gy) == "number" then
      local s = CardScale(k)
      local hw = layout.shape_width * s / 2
      local hh = (i >= STACK_FIRST and layout.stack_height or layout.picture_height) * s / 2
      local cx, cy = gx, -(gy + off * s)
      l, r = math.min(l or cx - hw, cx - hw), math.max(r or cx + hw, cx + hw)
      t, b = math.min(t or cy - hh, cy - hh), math.max(b or cy + hh, cy + hh)
    end
  end
  if l == nil then
    return nil
  end
  return l, t, r - l, b - t
end

--- Advanced: Where the group tab row stands on screen: left, top, width, height from the L1 prompt to the R1 prompt
--- (px of the 1920x1080 screen, y down), the row's plan (PlanTabRow) put where its first tab is drawn; nothing without
--- a tab row. A guide stop's `find` (docs/framework/guide.md).
function VictoryRoadDeluxe.modes_hub.tabs_place()
  if layout == nil or shown.tabs == 0 or tab_row.xs[1] == nil then
    return nil
  end
  local gx, gy = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_ROW, TAB_FIRST)
  if type(gx) ~= "number" or type(gy) ~= "number" then
    return nil
  end
  local centre = gx - tab_row.xs[1]
  local left = centre + tab_row.prompt_xs[1] - layout.prompt_width / 2
  local right = centre + tab_row.prompt_xs[2] + layout.prompt_width / 2
  local h = layout.tab_icon_height * layout.tab_scale
  return left, -gy - h / 2, right - left, h
end

local function FocusedCard()
  return cards[pages:item() + 1]
end

-- the status line of card `card` ({text, rival}): the answer of the command its mode declares ([add.card] status), nil when
-- the mode declares none, is locked or has nothing to show
local function CardStatus(card)
  local mode = card.mode
  if (mode.card_status or "") == "" or not mode.unlocked then
    return nil
  end
  local ok, line = pcall(VRFW.host.command, VRFW.ids.crc32(mode.card_status), table.unpack(mode.card_status_args))
  return ok and type(line) == "table" and line or nil
end

-- shows the status line of the focused card over its bottom edge, in front of the cards, or hides the badge
local function ShowBanner()
  local card, line = FocusedCard(), nil
  if card ~= nil and layout ~= nil and shown.focus ~= nil then
    line = CardStatus(card)
  end
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_BANNER, 0, line ~= nil)
  if line == nil then
    return
  end
  funcLuaMenuCommand(VRFW.commands.SET_MENU_TEXT_STRING, L_BANNER, BANNER_TEXT, line.text, 0, 0, true)
  funcLuaMenuCommand(VRFW.commands.UPDATE_TEXT_PLATE, L_BANNER, 0, BANNER_TEXT)
  local _, crest = VRFW.host.command(VRFW.commands.TEAM_INFO, line.rival or 0, BANNER_CREST, 0)
  if (line.rival or 0) ~= 0 and crest ~= nil then
    funcLuaMenuCommand(VRFW.commands.SET_ICON_TEXTURE, L_BANNER, 0, BANNER_EMBLEM, BANNER_EMBLEM_TEXTURE, crest, 0, true, true)
  end
  local x, y = CardPlace(shown.focus)
  local height = Instance(shown.focus) >= STACK_FIRST and layout.stack_height or layout.picture_height
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_BANNER, x + layout.shape_width / 2 + layout.banner_dx,
    y + PictureCentreY() - height / 2 + layout.banner_lift, 0, 0)
  local priority = math.max(funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, L_ROW, 0) or 0,
    funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, L_WINDOW, 0) or 0)
  funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L_BANNER, 0, priority + 1, true)
end

local function SetGuideText()
  local card = FocusedCard()
  funcLuaMenuCommand(VRFW.commands.SET_MENU_TEXT_STRING, L_GUIDE_LINE, L_GUIDE_TEXT, card ~= nil and GuideText(card.mode) or "", 0)
end

-- the button guide: Accept, and the page key while there is more than one page but no tab row (the tab row shows
-- L1 / R1 at its ends)
local function SetButtonGuide()
  local entries = {{text = VRFW.menu_keys.TEXT_ACCEPT, icon = VRFW.menu_keys.GLYPH_ENTER, command = KEY_ENTER}}
  if pages:pages() > 1 and shown.tabs == 0 then
    entries[#entries + 1] = {text = VRFW.ids.crc32(T_PAGE), icon = VRFW.menu_keys.GLYPH_FUNCR1, command = KEY_PAGE_NEXT}
  end
  VRFW.footer_prompts.set(SCREEN, MENU, entries, {guide = L_BUTTON_GUIDE})
end

-- shows or hides the game's green cursor, which marks the focused card
local function CursorShown(visible)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_CURSOR, 0, visible)
end

-- puts the cursor attach of card band `i` halfway down its picture, at the card's left edge where the slot screen's
-- layout puts it (VRFW's Features/MenuEngine/Menus/save_slots.toml `_pos_atc_cur`), so the cursor follows the card as it slides and scales
local function CardCursor(i)
  local node = VRFW.ids.crc32(BAND_JOINTS.cursor)
  -- outside the slanted picture's left edge: half the card's width and cursor_gap px further left
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, i, node, 0, -layout.shape_width / 2 - layout.cursor_gap)
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, L_ROW, i, node, 1, Card.geometry().centre_y - layout.band_height / 2)
end

-- band instance `i`, an icon without a plate at `scale`, bright (`on`) or dimmed and [config.modes_hub] tab_off_size
-- times smaller: the shown group's tab is full size and bright
local function IconLook(i, on, scale)
  scale = scale * (on and 1 or layout.tab_off_size)
  band_scales[i] = scale
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L_ROW, scale, scale, 1, i)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, L_ROW, i, 0, on and 1 or layout.tab_off_alpha)
end

-- shows tab `k` (0-based) as the shown group's or not: no plate, only the group's icon, bright and full size or dimmed.
-- The tab under the mouse pointer is drawn bright and full size too.
local function TabLook(k, on)
  if k ~= nil and k < shown.tabs then
    IconLook(TAB_FIRST + k, on or k == shown.hover_tab, layout.tab_scale)
  end
end

-- Tab `k` (0-based, nil for none) is the one under the mouse pointer: it lights as the shown group's tab does and the
-- move sound plays once; the tab it leaves goes back to its own look.
local function HoverTab(k)
  if k == shown.hover_tab then
    return
  end
  local before = shown.hover_tab
  shown.hover_tab = k
  TabLook(before, before == shown.tab)
  if k ~= nil then
    TabLook(k, k == shown.tab)
    if k ~= shown.tab then
      Sound("move")
    end
  end
end

-- the tab row's plan, for the shown groups: each icon as wide as its sprite's aspect makes it at tab_icon_height (scaled
-- uniformly, never stretched; the aspects are [config.modes_hub_icon_aspect], by sprite), then the L1 prompt, the icons
-- and the R1 prompt side by side with tab_gap between, the whole row centred. Fills tab_row: `widths` and `xs` (the
-- centre of each tab) and `prompt_xs` (L1, R1), px from the row's centre
local function PlanTabRow()
  local gap, height = layout.tab_gap, layout.tab_icon_height
  local total = 2 * layout.prompt_width + (shown.tabs + 1) * gap
  tab_row.widths, tab_row.xs, tab_row.prompt_xs = {}, {}, {}
  for k = 1, shown.tabs do
    local _, sprite = SpriteReference(groups[k].icon)
    tab_row.widths[k] = height * IconAspect(sprite)
    total = total + tab_row.widths[k]
  end
  local x = -total / 2
  tab_row.prompt_xs[1] = x + layout.prompt_width / 2
  x = x + layout.prompt_width + gap
  for k = 1, shown.tabs do
    tab_row.xs[k] = x + tab_row.widths[k] / 2
    x = x + tab_row.widths[k] + gap
  end
  tab_row.prompt_xs[2] = x + layout.prompt_width / 2
end

-- band instance `i` of the tab row on the header bar's line, `x` px from the row's centre
local function MoveTabBand(i, x)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_ROW, x, tab_row.y, 0, i)
end

-- puts band instance `i` of the tab row at `x` px from the row's centre at size `scale`, drawn above the header bar
local function PlaceTabBand(i, x, scale)
  MoveTabBand(i, x)
  band_scales[i] = scale
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L_ROW, scale, scale, 1, i)
  funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L_ROW, i, layout.tab_priority, true)
end

-- the L1 prompt's band place (k = 1) or the R1's (k = 2): the band's text sits text_shift px (scaled) right of its origin
local function PromptX(k)
  return tab_row.prompt_xs[k] - layout.text_shift * layout.prompt_scale
end

-- moves every shown band of the tab row to the row's line (after the fit)
local function MoveTabRow()
  for k = 1, shown.tabs do
    MoveTabBand(TAB_FIRST + k - 1, tab_row.xs[k])
  end
  for k = 1, #PROMPTS.glyphs do
    MoveTabBand(PROMPTS.first + k - 1, PromptX(k))
  end
end

-- puts the tab row on the header bar's centre line (VRFW.top_bar.Y): the row's bands are in the scene's own space, so
-- the first tab's drawn place is read back and the row moved by the difference until it is on the line
local function FitTabRow()
  if shown.tabs == 0 or tab_row.fitted or tab_row.tries >= FIT_TRIES then
    return
  end
  local line = VRFW.top_bar ~= nil and VRFW.top_bar.Y or nil
  if type(line) ~= "number" then
    Log.warn("no top bar line to put the tab row on")
    tab_row.fitted = true
    return
  end
  if tab_row.wait > 0 then
    tab_row.wait = tab_row.wait - 1
    return
  end
  tab_row.tries, tab_row.wait = tab_row.tries + 1, FIT_WAIT
  local _, y = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_ROW, TAB_FIRST)
  if type(y) ~= "number" then
    return
  end
  local off = -y - line
  if math.abs(off) <= FIT_TOLERANCE then
    tab_row.fitted = true
    Log("tab row on the bar line", line, "after", tab_row.tries, "read(s)")
    return
  end
  tab_row.y = tab_row.y + off
  MoveTabRow()
end

-- the L1 and R1 prompts one tab place beyond the row's ends, shown with the tabs: their glyph at prompt_scale, centred
-- on the place (text_shift); a click on one switches the group tab as the key does
local function SetupPrompts()
  for k, glyph in ipairs(PROMPTS.glyphs) do
    local i = PROMPTS.first + k - 1
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, i, shown.tabs > 0)
    if shown.tabs > 0 then
      Card.bare_band(i)
      BlankPlates(i)
      LayOutTabBand(i, layout.prompt_width + layout.tab_gap, layout.prompt_width, layout.tab_icon_height, layout.text_shift)
      TextStyle(i, layout.prompt_style)
      Card.band_text(i, Kit.text(glyph))
      PlaceTabBand(i, PromptX(k), layout.prompt_scale)
    end
  end
end

-- one icon tab per group in the centre of the header bar, between the L1 and R1 prompts; none with a single group
local function SetupTabs()
  local limit = layout ~= nil and layout.tab_limit or 0
  shown.tabs = #groups > 1 and math.min(#groups, limit) or 0
  shown.tab, shown.hover_tab = nil, nil
  if shown.tabs > 0 then
    PlanTabRow()
  end
  for k = 0, limit - 1 do
    local i = TAB_FIRST + k
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, i, k < shown.tabs)
    if k < shown.tabs then
      Card.bare_band(i)
      BlankPlates(i)
      TabIcon(i, groups[k + 1])
      LayOutTabBand(i, tab_row.widths[k + 1] + layout.tab_gap, tab_row.widths[k + 1], layout.tab_icon_height)
      PlaceTabBand(i, tab_row.xs[k + 1], layout.tab_scale)
      TabLook(k, false)
    end
  end
  SetupPrompts()
  -- the band instances between the prompts and the tabs are not used: never shown
  for i = PROMPTS.first + 2, TAB_FIRST - 1 do
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, i, false)
  end
  if #groups > shown.tabs and shown.tabs > 0 then
    Log("WARN", #groups, "groups, tabs for the first", shown.tabs)
  end
end

-- The section on the side of `direction` (-1 left, 1 right), with no wrap: with the group tabs the group there (0-based),
-- with no tab row the page there; nil at an end or with no layout.
local function SectionNear(direction)
  if layout == nil then
    return nil
  end
  if shown.tabs >= 2 then
    local group = pages:group() + direction
    return (group >= 0 and group < shown.tabs) and group or nil
  end
  local page = pages:page() + direction
  return (page >= 0 and page < pages:pages()) and page or nil
end

-- draws under arrow `k` the icon of group `group` (0-based; [config.modes_hub_card_icon], as on a group's card)
-- arrow_icon_height px tall, centred arrow_icon_dy px under the arrow's centre, in its colour (IconTint); nil hides it
local function ShowArrowIcon(k, group)
  local i = ARROWS.icon_first + k - 1
  local m = group ~= nil and groups[group + 1] or nil
  local atlas, sprite = SpriteReference(m ~= nil and CardIcon(m) or nil)
  local visible = layout ~= nil and atlas ~= nil
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, i, visible)
  ARROWS.icon_widths[k] = nil
  if not visible then
    return
  end
  local height = layout.arrow_icon_height
  local width = height * IconAspect(sprite)
  ARROWS.icon_widths[k] = width
  Card.bare_band(i)
  BlankPlates(i)
  LayOutTabBand(i, width, width, height)
  Card.band_icons_visible(i, true)
  Card.band_icon(i, Texture(atlas), VRFW.ids.crc32(sprite), VRFW.ids.crc32(sprite))
  local c = IconTint(sprite)
  for _, material in ipairs(MATERIALS.icons) do
    funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, L_ROW, i, material, c[1], c[2], c[3])
  end
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_ROW, (k == 1 and -1 or 1) * layout.arrow_x,
    PictureCentreY() - layout.arrow_icon_dy, 0, i)
end

-- The two arrows at the sides of the cards, each shown only while a section lies on its side (SectionNear), with the
-- icon of the group it leads to under it (with the group tabs). With no layout there are no arrows.
local function ShowArrows()
  for k = 1, #ARROWS.sprites do
    local target = SectionNear(k == 1 and -1 or 1)
    local visible = target ~= nil
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, ARROWS.first + k - 1, visible)
    ARROWS.shown[k] = visible
    ShowArrowIcon(k, (visible and shown.tabs >= 2) and target or nil)
  end
end

-- The page dots' bands: the plain circle on the band's icon dummies (as the arrows), the ring under the dots; all hidden
-- until a page shows them (DOTS.show).
function DOTS.setup()
  if layout == nil then
    return
  end
  local priority = funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, L_ROW, 0) or 0
  for i = DOTS.ring, DOTS.first + DOTS.limit - 1 do
    Card.bare_band(i)
    BlankPlates(i)
    Card.band_icons_visible(i, true)
    Card.band_icon(i, Texture(VRFW.screen_art.PLAIN), VRFW.ids.crc32("vrfw_plain_circle"), VRFW.ids.crc32("vrfw_plain_circle"))
    funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L_ROW, i, priority + (i == DOTS.ring and 1 or 2), true)
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L_ROW, 1, 1, 1, i)
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, i, false)
  end
end

-- dot band `i`: a circle `size` px wide in colour `rgb` at (x, y)
function DOTS.paint(i, size, rgb, x, y)
  LayOutTabBand(i, size, size, size)
  for _, material in ipairs(MATERIALS.icons) do
    funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, L_ROW, i, material, rgb[1], rgb[2], rgb[3])
  end
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_ROW, x, y, 0, i)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, i, true)
end

-- The dots of the shown section: one per page of the shown page's group (VRFW.page_dots.plan), in a row centred
-- dot_lift px above the pictures' top. A section of one page shows none. Called when a page is shown (a page turn, a
-- section switch, the opening).
function DOTS.show()
  local count, current = 0, 0
  if layout ~= nil then
    local group = pages:group()
    for page = 0, pages:pages() - 1 do
      if pages:group(page) == group then
        if page == pages:page() then
          current = count
        end
        count = count + 1
      end
    end
  end
  if count > DOTS.limit and not DOTS.warned then
    DOTS.warned = true
    Log.warn("a section has", count, "pages, dots for the first", DOTS.limit)
  end
  local y = PictureCentreY() + (layout ~= nil and layout.picture_height / 2 + layout.dot_lift or 0)
  local drawn = {}
  for _, d in ipairs(VRFW.page_dots.plan(count, current, DOTS.limit)) do
    local i = d.dot == "ring" and DOTS.ring or DOTS.first + d.dot
    drawn[i] = true
    DOTS.paint(i, d.size, d.colour, d.x, y)
  end
  for i = DOTS.ring, DOTS.first + DOTS.limit - 1 do
    if not drawn[i] then
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, i, false)
    end
  end
end

-- the arrows' look and place: arrow_x px from the cards' centre at the pictures' middle, arrow_height px tall and as
-- wide as the sprite's aspect makes it, in the theme's colour of the icons. An arrow is drawn on the band's icon dummies
-- (plain sprite targets), never on its plates: the plates are three-slice and squeeze a sprite's ends (§51)
local function SetupArrows()
  if layout == nil then
    return
  end
  local c = look.rgb
  local height = layout.arrow_height
  ARROWS.pulsing = {}                          -- laid out again: the pulses are declared again
  for k, sprite in ipairs(ARROWS.sprites) do
    local i = ARROWS.first + k - 1
    local width = height * IconAspect(sprite)
    ARROWS.widths[k] = width
    Card.bare_band(i)
    BlankPlates(i)
    LayOutTabBand(i, width, width, height)
    Card.band_icons_visible(i, true)
    Card.band_icon(i, Texture(VRFW.screen_art.PLAIN), VRFW.ids.crc32(sprite), VRFW.ids.crc32(sprite))
    for _, material in ipairs(MATERIALS.icons) do
      funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, L_ROW, i, material, c[1], c[2], c[3])
    end
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_ROW, (k == 1 and -1 or 1) * layout.arrow_x, PictureCentreY(), 0, i)
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L_ROW, 1, 1, 1, i)
  end
end

-- the shown arrows' size: the idle pulse (arrow_pulse every arrow_pulse_frames frames) times the press of a page turn
-- easing back to 1. The loader writes the pulse (VRFW.layer_pulse); it is declared again only when the press factor
-- moves (the few frames of a press), and stopped when an arrow hides.
local function StepArrows()
  if layout == nil or look.tween == nil or VRFW.layer_pulse == nil then
    return
  end
  for k = 1, #ARROWS.sprites do
    local id = "modes_hub.arrow" .. k
    if ARROWS.shown[k] then
      local press = look.tween:value("arrow" .. k, 1)
      if ARROWS.pulsing[k] ~= press then
        ARROWS.pulsing[k] = press
        VRFW.layer_pulse.start(id, L_ROW, ARROWS.first + k - 1, {base = press, amplitude = layout.arrow_pulse * press,
          period = math.max(1, layout.arrow_pulse_frames), curve = "sine"})
      end
    elseif ARROWS.pulsing[k] ~= nil then
      ARROWS.pulsing[k] = nil
      VRFW.layer_pulse.stop(id)
    end
  end
end

-- the size arrow `k` (1 left, 2 right) rests at: arrow_hover times its size under the mouse pointer, else its own
-- (fields of ARROWS, not locals: the chunk is near the 200 locals of a Lua function)
function ARROWS.rest(k)
  return ARROWS.hover == k and layout.arrow_hover or 1
end

-- the arrow on the side of `direction` (-1 left, 1 right) pops to arrow_press times its size and eases back to its rest
local function PressArrow(direction)
  if look.tween ~= nil and layout ~= nil then
    local k = direction < 0 and 1 or 2
    look.tween:snap("arrow" .. k, layout.arrow_press)
    look.tween:to("arrow" .. k, ARROWS.rest(k))
  end
end

-- Arrow `k` (1 or 2, nil for none) is the one under the mouse pointer: it eases to arrow_hover times its size (StepArrows
-- pulses it there), the arrow it leaves eases back to its own size. Called from the pointer's frame only.
function ARROWS.hover_on(k)
  if k == ARROWS.hover or look.tween == nil then
    return
  end
  local before = ARROWS.hover
  ARROWS.hover = k
  if before ~= nil then
    look.tween:to("arrow" .. before, ARROWS.rest(before))
  end
  if k ~= nil then
    look.tween:to("arrow" .. k, ARROWS.rest(k))
  end
end

-- the focus goes to the card at the pager's place: its size and colour (eased), the green cursor, the lit tab, the
-- group's name and the line under the cards
local function FocusChanged()
  local place = pages:place()
  local i = Instance(place)
  funcLuaMenuCommand(VRFW.commands.FOCUS_MOVE, L_ROW, i)
  funcLuaMenuCommand(VRFW.commands.FOCUS_SET, L_ROW, i, true)
  funcLuaMenuCommand(VRFW.commands.SET_CURSOR_LOCATOR, L_ROW, CURSOR_LOCATOR, i, CARD_LIMIT)
  CursorShown(true)
  shown.focus = place
  -- the card it reaches grows and takes its colour while the others shrink and grey (Step draws the easing)
  if look.tween ~= nil then
    for k = 0, shown.size - 1 do
      look.tween:to(k, k == place and 1 or 0)
    end
  end
  if slide.frame <= 0 then
    PlaceCards(0, 1)
  end
  local tab = pages:group()
  if tab ~= shown.tab then
    if shown.tab ~= nil then
      TabLook(shown.tab, false)
    end
    TabLook(tab, true)
    shown.tab = tab
  end
  SetGuideText()
  ShowBanner()
end

-- shows the pager's page; `direction` (1 / -1) slides it in from that side, nil shows it at once
local function ShowPage(direction)
  local first, size = pages:cards_of(pages:page())
  shown.size = size
  shown.focus = nil
  MapInstances()
  for place = 0, size - 1 do
    FillCard(place, cards[first + place + 1].mode)
  end
  -- a new page comes in with its looks already set: no card eases from the page before
  if look.tween ~= nil then
    for place = 0, size - 1 do
      look.tween:snap(place, place == pages:place() and 1 or 0)
    end
  end
  slide.frame = direction ~= nil and PAGE.frames or 0
  slide.direction = direction or 1
  FocusChanged()
  PlaceCards(slide.frame > 0 and slide.direction * PAGE.slide or 0, slide.frame > 0 and 0 or 1)
  ShowArrows()
  DOTS.show()
  VRFW.guide.moment(PAGE.moment .. tostring(groups[pages:group() + 1].key))
end

-- one frame of a page's slide: the cards ease out to their places, as the slot screen's carousel does
local function StepSlide()
  if slide.frame <= 0 then
    return
  end
  slide.frame = slide.frame - 1
  local t = 1 - slide.frame / PAGE.frames
  local eased = VRFW.tween.ease("out_quad", t)
  PlaceCards(slide.direction * PAGE.slide * (1 - eased), eased)
end

-- sets the arrows' and the group tabs' icon sprites again (a picture that came in is drawn); their layout does not
-- depend on the pictures ([config.modes_hub_icon_aspect]), so it is not laid out again
local function RepaintBandIcons()
  if layout == nil then
    return
  end
  for k, sprite in ipairs(ARROWS.sprites) do
    Card.band_icon(ARROWS.first + k - 1, Texture(VRFW.screen_art.PLAIN), VRFW.ids.crc32(sprite), VRFW.ids.crc32(sprite))
  end
  for k = 0, shown.tabs - 1 do
    TabIcon(TAB_FIRST + k, groups[k + 1])
  end
end

-- lays the scene over the cards, the focus on card `item` (0-based)
-- lists the cards on item `item`'s page; `direction` (1 / -1) slides them in from that side, nil shows them at once
local function ShowCards(item, direction)
  pages:open(#cards, item, sizes, stacks)
  shown.focus = nil
  SetupArrows()
  DOTS.setup()
  SetupTabs()
  SetupLockLines()
  SetButtonGuide()
  ShowPage(direction)
  Log("groups", #groups, "cards", #cards, "pages", pages:pages(), "page", pages:page() + 1, "focus", pages:item() + 1)
end

-- back to the main menu (the title focuses the «Game modes» button again)
local function Leave()
  VRFW.reset.fade(true)
  VRFW.reset.wait_fade()
  -- the saves the game's menus asked for under the cards and the modes' staged documents are owed to this way out
  -- (docs/framework/modes-hub.md §29)
  local owed, mod_data = VRFW.reset.session_save_owed()
  Log("back to the main menu", owed and ("with the owed save first" .. (mod_data and (" (unsaved mod data: " .. mod_data .. ")") or "")) or "with no save owed")
  VRFW.reset.to_title()
end

-- opens the scene once the bands and the windows exist and their open animations started (called from Step)
local function StepOpen()
  if opened then
    return
  end
  if not (windows_ready and NAME.ready and rows_open) then
    open_frames = open_frames + 1
    if open_frames == OPEN_LATE_FRAMES then
      Log.warn("the scene is not open after", OPEN_LATE_FRAMES, "frames: windows ready", windows_ready, "name bars ready",
        NAME.ready, "rows open", rows_open)
      VRFW.reset.fade(false)   -- nobody is left on a black screen
    end
    return
  end
  if open_wait > 0 then
    open_wait = open_wait - 1
    return
  end
  opened = true
  -- opened over a menu scene's kept map (VRFW.menu_scene: the title's «Game modes» with the clubhouse up, no reset):
  if #cards == 0 then
    Log.warn("no mode is on on", HOST)
    co = coroutine.create(Leave)
    return
  end
  layout = SceneLayout()
  local frame_rgb = nil
  if layout ~= nil then
    look.tween = VRFW.tween.new({frames = layout.focus_frames, easing = layout.focus_easing})
    local r, g, b = VRFW.host.command(VRFW.commands.VRFW_THEME_COLOR, layout.card_icon_colour)
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
      look.rgb = {r / 255, g / 255, b / 255}
    end
    -- the focus frame's colour, read once per opening (a theme or colour change shows the next time the scene opens)
    r, g, b = ContrastColour()
    frame_rgb = r ~= nil and {r, g, b} or nil
  end
  look.frame_rgb = frame_rgb
  -- the cards' bands draw over their pictures (each band carries its card's icon)
  local priority = math.max(funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, L_ROW, 0) or 0,
    funcLuaMenuCommand(VRFW.commands.GET_DRAW_PRIORITY, L_WINDOW, 0) or 0)
  for i = 0, CARD_LIMIT - 1 do
    BlankPlates(i)
    if layout ~= nil then
      funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L_ROW, i, priority + 1, true)
      CardCursor(i)
      -- every card scales about its own picture's centre (the carousel's pivots: each part's origin from that centre)
      local centre
      if i >= STACK_FIRST then
        centre = LayOutCardWindow(i, layout.stack_width, layout.stack_height, layout.stack_title_gap)
      else
        centre = LayOutCardWindow(i, layout.shape_width, layout.shape_height, layout.shape_title_gap)
      end
      LayOutFrame(i, centre)
      LayOutNameBar(i, frame_rgb, priority + 1)
      placer:set_pivot(1, i, {x = 0, y = layout.row_y - PictureCentreY()})
      placer:set_pivot(2, i, {x = 0, y = -centre})
    end
  end
  look.framed = nil
  if layout ~= nil then
    SetupChoice(priority + 2)
  end
  placer:measure(CARD_LIMIT)
  ShowCards(VRFW.mode.take_return_focus() or 0)
  Kit.pointer().reset()
  -- the root menu of a straight reset fades itself in, and only now: its first visible frame is the finished page,
  -- never the layers being built (the windows' retail body, the bands before they are placed)
  VRFW.reset.fade(false)
end

-- Draws the page again once every picture it drew while loading has come in (VRFW.paint.texture).
PictureIn = function(path)
  if not waiting[path] then
    return
  end
  waiting[path] = nil
  if not opened or next(waiting) ~= nil then
    return
  end
  Log("pictures in")
  RepaintBandIcons()
  ShowPage(nil)
end

local SetupHeader

-- Starts mode `m` of mode host `host` and runs it until it ends here. The scene comes back to card `focus` (0-based).
-- `option` (0-based, optional) answers the game row's own question.
local function Start(m, host, focus, option)
  if m.action == "direct" then
    -- one of the game's own modes: this scene hands over to its menu with no game reset (VRFW.reset.hand_over, which
    -- fades to black), no mode is entered
    -- the card's target: the game's menu that opens and the screen it opens straight or the row pressed there (VRFW
    -- direct_row logs the menu reached)
    Log("card", m.key, "goes to", (m.arg or "") ~= "" and m.arg or VRFW.reset.VS_ROOT_MENU,
      m.direct_screen ~= nil and ("screen " .. m.direct_screen) or ("row " .. (m.direct_row ~= nil and m.direct_row.item or "none")),
      option ~= nil and ("option " .. option) or "")
    -- the game's menu is passed through: when the menu its row opens closes, the game comes back here, on this card
    local how = VRFW.mode.open_direct(m, function(text) Log("mode", m.key, text) end, {menu = SCREEN, focus = focus, root = true},
      option)
    Log("mode", m.key, "direct:", m.arg, how)
    while how == "handed" or how == "straight" do
      coroutine.yield()   -- this scene closes (or the reset replaces this script VM)
    end
    VRFW.reset.fade(false)
    Sound("refused")
    return
  end
  local root = m.action == "root_menu"
  if root then
    VRFW.reset.fade(true)
    VRFW.reset.wait_fade()
  end
  local ok, code = VRFW.mode.start(m.key, host, focus, { return_menu = SCREEN })
  if not ok then
    Log.warn("mode", m.key, "refused, code", code)
    if root then
      VRFW.reset.fade(false)
    end
    Sound("refused")
    return
  end
  Log("mode", m.key, "started:", m.action, m.arg)
  while VRFW.mode.busy() do
    VRFW.mode.step()
    coroutine.yield()
  end
  if root then
    VRFW.reset.fade(false)   -- the reset fell back or was refused: the scene again
  end
end

-- the header as the scene sets it up: its title, the framework screens' mode plate
function SetupHeader()
  VRFW.top_header.setup(L_HEADER, "mode_base07", VRFW.top_header.SAVE_SCREEN_TITLE)
  funcLuaMenuCommand(VRFW.commands.SET_MENU_TEXT_STRING, L_HEADER, L_HEADER_TEXT, Text(T_TITLE), 0)
end

-- runs the focused card's mode (its row's question answered with `option`, if any); when it ends here the scene lists
-- the cards again (one may have been switched off), sliding in as a page does (owner 2026-12-13: no cards popping back
-- after a mode over the scene)
local function Enter(card, option)
  local item = pages:item()
  Start(card.mode, card.host, item, option)
  ReadCards()
  if #cards == 0 then
    Log.warn("no mode is on on", HOST)
    return Leave()
  end
  ShowCards(item, 1)
end

-- The shortcut bar's gate on this scene (Features/ModesHub/Menus/top_bar.toml): shown once the scene is open, while no mode
-- starts and no question stands over a card.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.modes_hub_screen = {bar_shown = function()
  return opened and co == nil and picker == nil
end}

-- lights option `k` (0-based) of the question or puts it out, as a tab is lit
local function ChoiceLook(k, on)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_ROW, Card.RETAIL_ICONS.row_tex, on and Card.BAND.plate_on or Card.BAND.plate_off,
    Card.BAND.plate_off, 0, CHOICE.first + k)
end

-- the question's look `t` of the way in (0 = unseen, 1 = shown): the veil's alpha choice_veil_alpha x t, the options' t
local function ChoiceAlpha(t)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, L_ROW, CHOICE.veil, 0, layout.choice_veil_alpha * t)
  for k = 0, CHOICE.limit - 1 do
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_MODEL_ALPHA, L_ROW, CHOICE.first + k, 0, t)
  end
end

-- hides the question's option bands and its veil
local function ClosePicker()
  picker = nil
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, CHOICE.veil, false)
  for k = 0, CHOICE.limit - 1 do
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, CHOICE.first + k, false)
  end
end

-- the question's way in, one frame of it: the veil and the options fade in over choice_fade_frames frames
local function StepPicker()
  if picker == nil or picker.fade >= layout.choice_fade_frames then
    return
  end
  picker.fade = picker.fade + 1
  ChoiceAlpha(picker.fade / layout.choice_fade_frames)
end

-- asks the question of `card`'s game row in front of everything: one band per option asked now (`options`, from
-- VRFW.mode.direct_row_options; [config.modes_hub] choice_*), the first one lit, over the dark veil that covers the
-- cards; over a full card the first option is choice_y above its picture's centre, over a card of a column the options
-- are centred on the column (the whole list of the column's cards)
local function OpenPicker(card, options)
  picker = {card = card, options = options, focus = 0, fade = 0}
  local place = pages:place()
  local x, y = CardPlace(place)
  local _, _, rows = pages:spot()
  local top = layout.choice_y
  if rows > 1 then
    top = (#options - 1) / 2 * layout.choice_pitch
    y = layout.row_y
  end
  ChoiceAlpha(layout.choice_fade_frames > 0 and 0 or 1)
  funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, CHOICE.veil, CHOICE.veil_ready == true)
  for k = 0, CHOICE.limit - 1 do
    local i = CHOICE.first + k
    local key = options[k + 1] and options[k + 1].key
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L_ROW, i, key ~= nil)
    if key ~= nil then
      local text = Text(key)
      if text == "" then
        Log.warn("mode", card.mode.key, "option text", key, "is declared by no mod")
      end
      Card.bare_band(i)
      -- no icon: a zero-wide icon box; the touch area the band's full height
      LayOutTabBand(i, layout.choice_width, 0, layout.band_height)
      TextStyle(i, layout.choice_style)
      Card.band_text(i, text)
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L_ROW, x, y - layout.row_y + PictureCentreY() + top - k * layout.choice_pitch, 0, i)
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L_ROW, layout.choice_scale, layout.choice_scale, 1, i)
      ChoiceLook(k, k == 0)
    end
  end
  Log("mode", card.mode.key, "asks its row's question here:", #options, "options")
end

-- moves the question's lit option `direction` options down (up when negative), past the ends to the other end
local function MovePicker(direction)
  local before = picker.focus
  picker.focus = (picker.focus + direction) % #picker.options
  ChoiceLook(before, false)
  ChoiceLook(picker.focus, true)
  Sound("move")
end

-- band `k` (0-based) of the question is chosen: the card's mode starts with its option as the answer of the game's own
-- question
local function Choose(k)
  local card, option = picker.card, picker.options[k + 1].index
  ClosePicker()
  Sound("pick")
  Log("mode", card.mode.key, "option", option, "chosen")
  co = coroutine.create(function() Enter(card, option) end)
end

-- Accept on the focused card: a locked mode answers with the refusal sound, its reason stays under the cards; an open
-- one with the pick sound, and a card whose game row asks a question of its own now asks it here first.
local function Accept()
  local card = FocusedCard()
  if card == nil then
    return
  end
  if not card.mode.unlocked then
    Sound("refused")
    Log("mode", card.mode.key, "is locked")
    return
  end
  Sound("pick")
  local options = layout ~= nil and card.mode.action == "direct" and VRFW.mode.direct_row_options(card.mode) or nil
  if options ~= nil then
    return OpenPicker(card, options)
  end
  co = coroutine.create(function() Enter(card) end)
end

local TurnSection

-- Moves one card to the right (1) or to the left (-1) inside the shown group; past the end of the page the group's
-- next page slides into view. Past the group's last card (first card) the next (previous) section comes in as L1 / R1
-- and the arrows bring it (TurnSection); with no section that way the focus stays.
local function Move(direction)
  if pages:group_edge(direction) then
    if not TurnSection(direction, false, direction < 0) then
      Log("move", direction, ": no section that way")
    end
    return
  end
  local page_changed = pages:move_in_group(direction)
  if page_changed == nil then
    Log("move", direction, ": the group has no other card")
    return
  end
  Sound("move")
  if page_changed then
    ShowPage(direction)
  else
    FocusChanged()
  end
end

-- the next (1) or the previous (-1) page
local function Turn(direction)
  if pages:turn(direction) then
    Sound("move")
    ShowPage(direction)
  end
end

-- group `group` (0-based), from a click on its tab, L1 / R1, an arrow or a move past the shown group's end: its first
-- page on its first card, or with `last` its last page on its last card; it slides in from `direction` (default: the
-- side its page is on)
local function ShowGroup(group, direction, last)
  local page, before = pages:first_page_of(group), pages:page()
  if page == nil or page == before then
    return
  end
  while last and page + 1 < pages:pages() and pages:group(page + 1) == group do
    page = page + 1
  end
  pages:show(page, last and math.huge or 0)
  Sound("move")
  ShowPage(direction or (page > before and 1 or -1))
end

-- The one way to the previous (-1) or the next (1) section, for L1 / R1, the arrows and a move past the group's end:
-- with the group tabs the group there (ShowGroup), with no tab row the page there, on its first card (with `last` the
-- section's last card). With no section that way it wraps round only when `wrap` (L1 / R1: past the last tab comes
-- the first) and else answers false. The arrow on that side, when shown, pops.
function TurnSection(direction, wrap, last)
  local pressed = ARROWS.shown[direction < 0 and 1 or 2]
  local target = SectionNear(direction)
  if target == nil and wrap then
    target = shown.tabs >= 2 and (pages:group() + direction) % shown.tabs or pages:page_near(direction)
  end
  if target == nil then
    return false
  end
  if shown.tabs >= 2 then
    ShowGroup(target, direction, last)
  elseif pages:show(target, last and math.huge or 0) then
    Sound("move")
    ShowPage(direction)
  end
  if pressed then
    PressArrow(direction)
  end
  return true
end

-- L1 / R1 and the arrows: the previous (-1) or the next (1) section, past the last tab the first
local function SwitchTab(direction)
  TurnSection(direction, true)
end

-- up (-1) or down (1) in the focused card's column of cards; on a card alone they move nothing (the tab row takes no
-- focus)
local function MoveColumn(direction)
  if pages:move_in_stack(direction) == true then
    Sound("move")
    FocusChanged()
  end
end

-- the row's keys (CMD_FUNCTION ids of Features/ModesHub/Menus/menu.toml): previous / next card, Accept, previous / next group
-- tab, the wheel's page turns and up / down in a column of cards
local KEY_MOVES = {[FN_PREVIOUS] = {Move, -1}, [FN_NEXT] = {Move, 1}, [FN_ACCEPT] = {Accept},
  [FN_TAB_PREVIOUS] = {SwitchTab, -1}, [FN_TAB_NEXT] = {SwitchTab, 1},
  [FN_WHEEL_UP] = {Turn, -1}, [FN_WHEEL_DOWN] = {Turn, 1}}
KEY_MOVES[FN_UP], KEY_MOVES[FN_DOWN] = {MoveColumn, -1}, {MoveColumn, 1}

-- the keys while a question is asked over a card: up / down light the option above / below (past an end, the other
-- end), Accept chooses it
local PICKER_KEYS = {[FN_UP] = function() MovePicker(-1) end, [FN_DOWN] = function() MovePicker(1) end,
  [FN_ACCEPT] = function() Choose(picker.focus) end}
-- the wheel walks the options as up / down do (the cards under the veil keep their page)
PICKER_KEYS[FN_WHEEL_UP], PICKER_KEYS[FN_WHEEL_DOWN] = PICKER_KEYS[FN_UP], PICKER_KEYS[FN_DOWN]

-- a mode left entered by a menu that reset without VRFW.mode.leave: the scene is up, so no mode runs any more
local function ExitStaleMode()
  local key = VRFW.mode.active()
  if key ~= "" and not VRFW.mode.busy() then
    Log("mode", key, "was still entered: exited")
    VRFW.host.command(VRFW.commands.VRFW_MODE_EXIT, key, 0)
  end
end

-- true while the scene takes no key: before its first page, and while a mode starts or the scene leaves
local function Busy()
  return co ~= nil or not opened
end

function OnInit()
  Log = VRFW.logger.new("modes_hub")
  Kit = VRFW.screen_kit.new({ log = Log })
  Card = VRFW.slot_card
  PROMPTS.glyphs = {VRFW.menu_keys.GLYPH_FUNCL1, VRFW.menu_keys.GLYPH_FUNCR1}
  co = nil
  picker = nil
  ARROWS.hover = nil
  open_frames = 0
  ExitStaleMode()
  ReadSounds()
  layout = SceneLayout()
  ReadCards()
  pages = VRFW.card_pages.new(PAGE_SIZE, CARD_LIMIT, CARD_LIMIT - STACK_FIRST)
  local card = Card.geometry()
  placer = VRFW.layer_carousel.new({
    parts = {{layer = L_ROW, pivot = card.band_pivot}, {layer = L_WINDOW, pivot = card.window_pivot}},
    places = {[0] = {x = 0, scale = 1, alpha = 1}, {x = layout ~= nil and layout.page_pitch or 0, scale = 1, alpha = 1}}, frames = PAGE.frames,
  })
  LoadTextures()
  -- the screen stays black after the straight reset until the first page is shown (StepOpen fades it in)
end

-- Band instance `i` of the row takes no focus from the mouse resting on it. Every card, tab, prompt, arrow and lock
-- line is an on-screen instance of the row, so the game's own hover focus moved the row's focus to the band under the
-- pointer and played its own move sound each time it did. Where two touch areas overlap (a lock line over its card,
-- a card instance the page does not use, hidden at the centre card's place), that focus jumped between them every
-- frame and the sound repeated while the pointer rested on a card (owner 2026-11-23). The row's focus is the
-- script's alone (OnChangeFocus): the pointer focuses a card through StepPointer, which plays the sound once, only
-- when the focused card changes, and decides its clicks (the game's own click report, OnDecideFocus, decides nothing).
local function NoEngineHover(i)
  VRFW.host.menu_command(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, L_ROW, i, false)
end

function OnSetupLayer(a1, a2)
  if a1 == L_HEADER then
    SetupHeader()
  elseif a1 == L_ROW then
    NoEngineHover(a2)
    if a2 >= CARD_LIMIT then
      -- an arrow, a prompt, the group's name, a tab or a spare band: hidden until the scene opens, never the cursor's row
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, a1, a2, false)
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, a2, CURSOR_LOCATOR, false)
      return
    end
    Card.band_text(a2, "")   -- a card's band: blank until the scene opens and fills it
  elseif a1 == L_BANNER then
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, a1, a2, false)   -- shown by ShowBanner over a card with a status line
  elseif a1 == L_WINDOW_BASE then
    funcLuaMenuCommand(VRFW.commands.OPEN_LAYER, L_BANNER, 0)
    funcLuaMenuCommand(VRFW.commands.SET_MESH_VISIBLE, a1, WINDOW_ARROW, false)
    for i = 1, CARD_LIMIT do
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, 0, WINDOW_LABELS[i], true)
    end
    -- each window, then the name bar that rides it (§60): neither layer opens with a group
    for i = 0, CARD_LIMIT - 1 do
      funcLuaMenuCommand(VRFW.commands.OPEN_LAYER, L_WINDOW, i)
      funcLuaMenuCommand(VRFW.commands.OPEN_LAYER, L_NAME, i)
    end
  elseif a1 == L_WINDOW then
    Card.blank_window(a2)    -- blank until the scene opens and fills it
    -- hidden until the carousel places it (PlaceCards): before it the window draws the retail save screen's body, a
    -- wide grey panel behind the cards (owner 2026-11-19)
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, a1, a2, false)
    if a2 == CARD_LIMIT - 1 then
      windows_ready = true
    end
  elseif a1 == L_NAME then
    -- hidden until its card is filled and placed (LayOutNameBar, PlaceNameBar): it would draw the retail blue bar
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, a1, a2, false)
    if a2 == CARD_LIMIT - 1 then
      NAME.ready = true
    end
  end
end

function OnOpenLayer(a1, a2)
  if a1 == L_ROW and type(a2) == "number" then
    NoEngineHover(a2)
  end
  if a1 == L_HEADER then
    funcLuaMenuCommand(VRFW.commands.SET_MENU_TEXT_STRING, L_HEADER, L_HEADER_TEXT, Text(T_TITLE), 0)
  elseif a1 == L_ROW and a2 == 0 then
    rows_open = true
    funcLuaMenuCommand(VRFW.commands.OPEN_LAYER, L_CURSOR, 0)
    CursorShown(false)
    funcLuaMenuCommand(VRFW.commands.SET_ENABLE_CTRL_FOCUS, a1, true)
    funcLuaMenuCommand(VRFW.commands.FOCUS_COUNT, a1, CARD_LIMIT)
  elseif a1 == L_CURSOR then
    CursorShown(opened)   -- the cursor's own open shows it: it waits for the first page's focused card
  elseif a1 == L_GUIDE_LINE and opened then
    SetGuideText()
  end
end

-- The row's focus is the script's alone, as on the slot screen: the game's own focus changes (the pointer resting on a
-- card, the echo of the script's FOCUS_MOVE / FOCUS_SET) are not followed, since following them sent the focus back to
-- the first card after every left / right (owner 2026-11-19). A click gives a card the focus (DecideBand).
function OnChangeFocus(a1, a2)
end

-- Band `band` of the row was clicked (the zone under the click, OnEnter): a card is entered at once (its
-- focus first), a tab shows its group, an arrow or an L1 / R1 prompt switches the group tab as its key does.
local function DecideBand(band)
  if Busy() or type(band) ~= "number" then
    return
  end
  if picker ~= nil then
    if band >= CHOICE.first and band < CHOICE.first + #picker.options then
      Choose(band - CHOICE.first)   -- a click on an option chooses it
    end
    return
  end
  if band == ARROWS.first or band == ARROWS.first + 1 then
    SwitchTab(band == ARROWS.first and -1 or 1)
  elseif shown.tabs > 0 and (band == PROMPTS.first or band == PROMPTS.first + 1) then
    SwitchTab(band == PROMPTS.first and -1 or 1)
  elseif band >= TAB_FIRST and band < TAB_FIRST + shown.tabs then
    ShowGroup(band - TAB_FIRST)   -- a click on a tab shows its group's first page, the focus on its first card
  elseif band >= 0 and band < CARD_LIMIT and CardAt(band) ~= nil then
    local k = CardAt(band)
    if k ~= pages:place() then
      pages:show(pages:page(), k)
      FocusChanged()
    end
    Accept()
  end
end

-- logs the pointer's zone map (their band instances, in order) when it differs from the last one logged
local function LogZoneMap(P)
  local names = {}
  for _, zone in ipairs(P.zones) do
    names[#names + 1] = tostring(zone.id)
  end
  local map = table.concat(names, ",")
  if map ~= zone_map then
    zone_map = map
    Log("mouse areas mapped:", #names, "zones (band instances", map .. ")", picker ~= nil and "over a question" or "")
  end
end

-- the pointer's zones, each named by its band instance: a question's options while one is asked, else every shown
-- card (its whole picture, from its band's place on screen), the group tabs, the L1 / R1 prompts and the shown arrows
-- (each with the group icon under it). Every zone is read from where its band is drawn this frame
-- (LAYER_GLOBAL_POSITION) at the size it was drawn at, so the zones follow the cards' slide and focus size and the
-- tabs' lit and dimmed sizes.
local function PointerZones()
  local P = Kit.pointer()
  P.begin()
  local function Band(i, width, height, scale, shift)
    scale = band_scales[i] or scale
    local x, y = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_ROW, i)
    if type(x) == "number" and type(y) == "number" then
      P.box(x + (shift or 0) * scale, -y, width * scale / 2, height * scale / 2, i)
    end
  end
  if picker ~= nil then
    for k = 0, #picker.options - 1 do
      Band(CHOICE.first + k, layout.choice_width, layout.band_height, layout.choice_scale)
    end
    return P
  end
  -- a card: its picture, a full card's or a column card's (its instance), named by its instance. The picture's centre
  -- is `picture_dy` px under its band's origin (y up), the point the carousel scales the card about (the band's pivot,
  -- StepOpen), so the band drawn at `scale` has its origin picture_dy * scale over it. The name bar hangs inside the
  -- picture (LayOutNameBar), so the box covers it too.
  local picture_dy = PictureCentreY() - layout.row_y
  for place = 0, shown.size - 1 do
    local i = Instance(place)
    local x, y = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_ROW, i)
    local scale = CardScale(place)
    local width, tall = layout.shape_width, layout.shape_height
    if i >= STACK_FIRST then
      width, tall = layout.stack_width, layout.stack_height
    end
    if type(x) == "number" and type(y) == "number" then
      P.box(x, -(y + picture_dy * scale), width * scale / 2, tall * scale / 2, i)
    end
  end
  -- a tab or a prompt: the cell the tab row's plan gives it (PlanTabRow: its icon or glyph width and the gap to its
  -- neighbours), as tall as the icons, at the size it is drawn at (the same box as its touch area, LayOutTabBand)
  for k = 0, shown.tabs - 1 do
    Band(TAB_FIRST + k, tab_row.widths[k + 1] + layout.tab_gap, layout.tab_icon_height, layout.tab_scale)
  end
  if shown.tabs > 0 then
    for k = 0, #PROMPTS.glyphs - 1 do
      Band(PROMPTS.first + k, layout.prompt_width + layout.tab_gap, layout.tab_icon_height, layout.prompt_scale,
        layout.text_shift)
    end
  end
  -- an arrow: one box from its top down to the bottom of the group icon under it (ShowArrowIcon: arrow_icon_dy px
  -- under the arrow's centre), as wide as the wider of the two, so a click on the icon or between the two turns too
  for k = 1, #ARROWS.sprites do
    local i = ARROWS.first + k - 1
    local x, y = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, L_ROW, i)
    if ARROWS.shown[k] and type(x) == "number" and type(y) == "number" then
      local top, bottom, width = layout.arrow_height / 2, -layout.arrow_height / 2, ARROWS.widths[k]
      local icon = ARROWS.icon_widths[k]
      if icon ~= nil then
        bottom = -(layout.arrow_icon_dy + layout.arrow_icon_height / 2)
        width = math.max(width, icon)
      end
      P.box(x, -(y + (top + bottom) / 2), width / 2, (top - bottom) / 2, i)
    end
  end
  return P
end

-- the pointer's zones, laid again only in a frame with input news (the pointer moved, a key, a menu change) or while
-- the cards or the tabs move (`moving`) and the frame after, or when a question opened or closed; a quiet frame reads no
-- band position
local function PointerZonesDue(moving)
  local news = VRFW.input_news.version()
  local kept = pointer_zones
  if kept.zones == nil or moving or kept.moving or news ~= kept.news or picker ~= kept.picker then
    kept.zones, kept.news, kept.picker = PointerZones(), news, picker
    LogZoneMap(kept.zones)
  end
  kept.moving = moving
  return kept.zones
end

-- one frame of the pointer: resting on a card focuses it (on an option of a question, lights it); a click is decided
-- by the game's report of it (OnEnter), never here
local function StepPointer(moving)
  local P = PointerZonesDue(moving)
  local event = P.poll()
  local hot = event.hot
  HoverTab((picker == nil and type(hot) == "number" and hot >= TAB_FIRST and hot < TAB_FIRST + shown.tabs)
    and hot - TAB_FIRST or nil)
  ARROWS.hover_on((picker == nil and (hot == ARROWS.first or hot == ARROWS.first + 1)) and hot - ARROWS.first + 1 or nil)
  local hover = event.hover
  if type(hover) == "number" then
    if picker ~= nil then
      local k = hover - CHOICE.first
      if k ~= picker.focus and k >= 0 and k < #picker.options then
        MovePicker(k - picker.focus)
      end
    elseif hover < CARD_LIMIT and CardAt(hover) ~= nil and CardAt(hover) ~= pages:place() then
      pages:show(pages:page(), CardAt(hover))
      Sound("move")
      FocusChanged()
    end
  end
end

-- The game's late report of a click on a band's touch area: OnEnter of the same press answers 1, which cancels it, so
-- it decides nothing (deciding it too made one click act twice, owner 2026-12-06).
function OnDecideFocus(a1, a2)
end

-- A key of the row: the id comes first or second, as on the slot screen.
function OnFunction(a1, a2)
  if Busy() then
    return 1
  end
  -- an Accept with the left button down over a zone is that click's (OnEnter decides it); with the button down off
  -- every zone it is the footer's Accept guide, whose click sends the row's Accept, and enters the focused card
  local P = Kit.pointer()
  if (a1 == FN_ACCEPT or a2 == FN_ACCEPT) and layout ~= nil and P.owns() and P.at(P.position()) ~= nil then
    return 1
  end
  if picker ~= nil then
    local key = PICKER_KEYS[a1] or PICKER_KEYS[a2]
    if key ~= nil then
      key()
    end
    return 1
  end
  local move = KEY_MOVES[a1] or KEY_MOVES[a2]
  if move ~= nil then
    move[1](move[2])
  end
  return 1
end

-- The footer's guides answer through their own commands. A row's Enter is the game's first report of a mouse or free
-- cursor click (the keys' Accept is the row's CMD_FUNCTION) and the one decider of that click: with the mouse driving,
-- the band is the pointer's zone under the click (the game picks among touch areas that overlap what is drawn: the
-- group name, the lock lines; off every zone the click does nothing), else the game's band. Answering 1 cancels the
-- same press's OnDecideFocus.
function OnEnter(a1, a2)
  if L_KEY_GUIDES[a1] then
    return 1
  end
  if a1 ~= L_ROW then
    return nil
  end
  local band = a2
  local P = Kit.pointer()
  if layout ~= nil and (P.on or P.owns()) then
    local zone = P.at(P.position())
    band = zone ~= nil and zone.id or nil
  end
  DecideBand(band)
  return 1
end

function OnBack(a1)
  if picker ~= nil then
    -- Back closes the question: the card keeps the focus
    Sound("back")
    ClosePicker()
    return 1
  end
  if co == nil then
    Sound("back")
    co = coroutine.create(Leave)
  end
  return 1
end

-- frame-calls: own screen: the pointer's zones are laid only on input news or while the cards move (StepPointer); the page arrows pulse on the loader (VRFW.layer_pulse, declared on a press change); the slide, the picker fade and the tab fit run only while due
function Step()
  StepOpen()
  if opened then
    local tweening = look.tween ~= nil and look.tween:step()
    if tweening and slide.frame <= 0 then
      PlaceCards(0, 1)
    end
    local sliding = slide.frame > 0
    StepSlide()
    StepArrows()
    StepPicker()
    FitTabRow()
    if layout ~= nil and not Busy() then
      StepPointer(tweening or sliding)
    end
  end
  if co == nil then
    return
  end
  local ok, err = coroutine.resume(co)
  if not ok then
    Log.warn("scene failed:", tostring(err))
    co = coroutine.create(Leave)
  elseif coroutine.status(co) == "dead" then
    co = nil
  end
end
