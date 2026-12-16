-- BasicQOL player level badge and name plate (../player_level_badge.toml, ../name_plate.toml, docs/mods/basicqol.md
-- «Player level badge» and «Player name plate»): every player card the game fills gets BasicQOL's flat badge (on the
-- quad of the Chronicle level sync plate) on its right edge with the player's level, and BasicQOL's flat name plate
-- under its bottom edge with the player's name, both sized and placed as shares of the card's declared size and tinted
-- with the menus' contrast colour (read at each fill). On the two Chronicle pre-match screens a battle the game levels
-- down shows the lock and min(level, cap); everywhere else the plain badge and the level. Drawn only when the game fills
-- a card, dropped when the bank empties it, hidden when the game or a bank list hides it: no per-frame call. The screen opens and closes the badge, plate and name layers
-- with its cards (their layer group); each piece is hidden at its setup (OnSetupLayer) and drawn there when its card was
-- filled before it opened. Never opened by hand: an instance outside the screen's close holds the menu in its close
-- (State 4) for ever. The coach card carries the name plate only, when its fill names its coach (a player card fill, or
-- a match team's coach by soccer chara handle); the team's coach card fill names none and carries no plate. The row
-- «card_level_name» (options.toml) picks the pieces at each fill: none, the badge, or the badge and the name plate.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
BasicQOL.player_level_badge = type(BasicQOL.player_level_badge) == "table" and BasicQOL.player_level_badge or {}
local stem = VRFW.host.stem()
if stem ~= nil and BasicQOL.player_level_badge[stem] == nil then
  local crc32, Cmd = VRFW.crc32, VRFW.commands
  local B = {
    -- card layer -> the layers that ride it, by kind (player_level_badge.toml, name_plate.toml); the coach card carries
    -- the name plate only
    RIDES = {
      team00_01_chara_card_for_soccer = { badge = "basicqol_player_level_badge", plate = "basicqol_player_name_plate",
        name = "basicqol_player_name" },
      team00_01_chara_card_for_list = { badge = "basicqol_player_level_badge_list", plate = "basicqol_player_name_plate_list",
        name = "basicqol_player_name_list" },
      team00_01_chara_card_for_leader = { plate = "basicqol_player_name_plate_leader", name = "basicqol_player_name_leader" },
    },
    KINDS = { "badge", "plate", "name" },
    -- the card joints the rows hang on: large card, small card
    LARGE_JOINT = "_pos_base01",
    SMALL_JOINT = "_pos_base02",
    SMALL_BASE = crc32("_icon_chr_base_s01"),        -- shown on the small card only
    -- the card's touch boxes (centred on its joint; their top-left corners give the small card's share of the large one)
    LARGE_TOUCH = crc32("_touch_chr01"),
    SMALL_TOUCH = crc32("_touch_chr02"),
    ATLAS = crc32("#/menu/20_cmn/cmn01/cmn01_26/cmn01_26.g4tx"),
    PLATE_SLOT = crc32("icon_sync_base01"),           -- the plate quad's sprite slot (badge and name plate)
    PLATE_MESH = crc32("_sync_base01"),               -- the plate quad (centred on the layer's joint): its size
    -- the colour preset of the plate's material (player_level_badge.toml, name_plate.toml): the tint
    TINT = crc32("basicqol_level_badge_tint"),
    -- the badge sprites (../image.toml), one per digit count of the level: "<prefix><digits>"
    PLAIN_PREFIX = "basicqol_player_level_badge_",
    LOCKED_PREFIX = "basicqol_player_level_badge_locked_",
    MAX_DIGITS = 3,
    NAME_PLATE_SPRITE = crc32("basicqol_player_name_plate"),   -- the name plate's sprite (../image.toml)
    NAME_NODE = crc32("_text_list01_on"),            -- the name layer's text (centred on the layer's joint)
    -- The plate's number setting (MenuNumberSettingName of cmn01_26_level_sync_icon, as the Chronicle command screen
    -- reads it; the name is not known).
    NUMBER = 1406188098,
    LEVEL_FIELD = 0,                                   -- CHARA_STATUS field: the level
    FULL_NAME_FIELD = 0,                               -- GET_CHARA_INFO fields: the full name, the short name
    SHORT_NAME_FIELD = 10,
    COACH_CARD_FIELD = 5,                              -- SOCCER_CHARA_INFO field: the chara param id
    MOD = "BasicQOL",
    CONFIG = "player_level_badge.",
    -- Unnamed game command: () -> not 0 while the next match levels the team down (soccer_vs_mydock_menu OnInit).
    SYNC_ACTIVE = 154247333,
    SYNC_FIELD = 10,                                   -- GAME_INFO field: a difficulty row's level sync
    -- How each pre-match Chronicle screen learns the battle's level sync: «dock» reads the game's own sync state and
    -- the levels with the game's level cap flag set; «route» asks the battle's sync level. Every other screen: none.
    SYNC_RULE = { soccer_vs_mydock_menu = "dock", vs_route_town_vs_team_menu = "route" },
    shares = nil,                                      -- the config's placement shares and colour sources
    plate = nil,                                       -- { w, h } of the plate quad
    text_box = nil,                                    -- { w, h } of the name layer's text box
    cards = {},                                        -- card layer -> { large = {w, h}, small = {w, h} } (false: unknown)
    unsized = {},                                      -- card layers logged once for a missing declared size
    sprites = { plain = {}, locked = {} },             -- digit count -> sprite crc
    rides = {},                                        -- card layer crc -> kind -> ride (below)
    ride_of = {},                                      -- ride layer crc -> ride
    present = {},                                      -- ride layer crc -> whether this screen has the layer
    drawn = {},                                        -- "piece:idx" -> { ride, idx } while the card carries the piece
                                                       -- (shown or hidden with its card)
    pending = {},                                      -- "piece:idx" -> the fill (below) of a card whose piece instance
                                                       -- the screen has not opened yet
    waiting = {},                                      -- "piece:idx" -> the fill of an open name instance set up before
                                                       -- any plate gave the plate quad's size
    route = { game = nil, difficulty = nil, cap = nil },  -- the route screen's battle and its level sync
    dock_active = nil,
  }
  -- A ride: { kind, piece (layer name), layer (crc), large / small (the attach traces "<piece>:<joint>"), card (the card
  -- layer crc) }. A fill: { layer, idx, handle, given (the level the fill gave), card (chara param id) }.
  for card_name, kinds in pairs(B.RIDES) do
    local card = crc32(card_name)
    B.rides[card] = {}
    for kind, piece in pairs(kinds) do
      local ride = { kind = kind, piece = piece, layer = crc32(piece), large = crc32(piece .. ":" .. B.LARGE_JOINT),
        small = crc32(piece .. ":" .. B.SMALL_JOINT), card = card }
      B.rides[card][kind] = ride
      B.ride_of[ride.layer] = ride
    end
  end
  BasicQOL.player_level_badge[stem] = B
  local OWNER = "BasicQOL.player_level_badge"
  local Real, Game = VRFW.host.real_menu_command, VRFW.host.command

  local function IsNumber(v)
    return type(v) == "number" and v > 0
  end

  local function Shares()
    if B.shares == nil then
      local function read(key)
        return VRFW.host.config(B.MOD, B.CONFIG .. key)
      end
      local function number(key)
        return VRFW.host.config(B.MOD, B.CONFIG .. key, "number")
      end
      B.shares = { width = number("width_share"), past_right = number("past_right_share"),
        over_top = number("over_top_share"), lower = number("lower_share"), colour_key = read("colour_key"),
        colour_row = read("colour_row"), above = number("priority_above_card"),
        plate_width = number("name_plate_width_share"), plate_below = number("name_plate_below_share"),
        name_width = number("name_width_share"), name_height = number("name_height_share"),
        name_above = number("name_above_plate"), show_row = read("show_row"),
        badge_from = number("badge_from_value"), name_from = number("name_from_value") }
    end
    return B.shares
  end

  -- the layer-local position of `node` on (layer, idx), or nil
  local function Pose(layer, idx, node)
    local x, y, _, found = Real(Cmd.GET_MESH_POSE, layer, idx, node)
    if found ~= false and type(x) == "number" and type(y) == "number" then
      return x, y
    end
    return nil
  end

  -- { w, h } of a node centred on its layer's joint (its pose is its top-left corner), read once before any scale is set
  -- on the layer
  local function Centred(layer, idx, node)
    local x, y = Pose(layer, idx, node)
    if x == nil or x == 0 or y == 0 then
      return nil
    end
    return { w = -2 * x, h = 2 * y }
  end

  -- { w, h } of the plate quad (the badge and the name plate share the retail plate's quad; the name layer has none and
  -- uses the size a badge or plate read)
  local function Plate(ride, idx)
    if B.plate == nil and ride.kind ~= "name" then
      B.plate = Centred(ride.layer, idx, B.PLATE_MESH)
    end
    return B.plate
  end

  local function TextBox(layer, idx)
    if B.text_box == nil then
      B.text_box = Centred(layer, idx, B.NAME_NODE)
    end
    return B.text_box
  end

  -- the large and small card sizes of card layer `layer`: the card layout's declared size, the small card scaled by
  -- the ratio of the two touch boxes (both under the same output joint, so the ratio holds at any card scale)
  local function Cards(layer, idx)
    local c = B.cards[layer]
    if c == nil then
      local w, h = VRFW.card_layout.card_size(layer, idx)
      local lx, ly = Pose(layer, idx, B.LARGE_TOUCH)
      local sx, sy = Pose(layer, idx, B.SMALL_TOUCH)
      if lx == nil or sx == nil or lx == 0 or ly == 0 then
        return nil                      -- the card's touch boxes are not posed yet: asked again at the next fill
      end
      -- a card layout without a declared size gives no badge at all, logged once, never a badge of size 0
      if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 or sx == 0 or sy == 0 then
        if not B.unsized[layer] then
          B.unsized[layer] = true
          B.log = B.log or VRFW.logger.new("BasicQOL.player_level_badge")
          B.log("no badge on card layer " .. tostring(layer) .. ": its declared size is " .. tostring(w) .. " x "
            .. tostring(h) .. " (VRFW.card_layout.card_size)")
        end
        return nil
      end
      c = { large = { w = w, h = h }, small = { w = w * sx / lx, h = h * sy / ly } }
      B.cards[layer] = c
    end
    return c
  end

  -- x, y, scale of the badge on a card of size `card` (centred on its joint, y up)
  local function Place(card, plate)
    local s = Shares()
    local scale = s.width * card.w / plate.w
    local w, h = plate.w * scale, plate.h * scale
    return card.w / 2 + (s.past_right - 0.5) * w, card.h / 2 + (s.over_top - 0.5) * h - s.lower * card.h, scale
  end

  -- x, y, width, height of the name plate on a card of size `card`: name_plate_width_share of the card wide, the
  -- badge's height, centred across, name_plate_below_share of its height under the card's bottom edge
  local function PlateBox(card, plate)
    local s = Shares()
    local h = plate.h * s.width * card.w / plate.w
    return 0, -card.h / 2 - (s.plate_below - 0.5) * h, s.plate_width * card.w, h
  end

  -- r, g, b (0..1) of the menus' contrast colour: the served theme's palette key, else the row's stored colour
  local function Colour()
    local s = Shares()
    local r, g, b = Game(Cmd.VRFW_THEME_COLOR, s.colour_key)
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
      return r / 255, g / 255, b / 255
    end
    -- the row's colour also while its parent row is off (a view argument: the stored value comes second)
    local v, stored = Game(Cmd.VRFW_OPTION_GET, s.colour_row, 0)
    v = type(v) == "number" and v or stored
    if type(v) ~= "number" then
      return nil
    end
    local function channel(shift)
      return math.floor(v / shift) % 256 / 255
    end
    return channel(65536), channel(256), channel(1)            -- "#RRGGBB" stored as its 24-bit number
  end

  local function Tint(ride, idx)
    local r, g, b = Colour()
    if r ~= nil then
      return Real(Cmd.MATERIAL_COLOR, ride.layer, idx, B.TINT, r, g, b), r, g, b
    end
    return nil
  end

  -- the sprite of a badge showing `level`: its digit count and lock
  local function Sprite(level, locked)
    local digits = math.min(#tostring(math.floor(level)), B.MAX_DIGITS)
    local set = locked and B.sprites.locked or B.sprites.plain
    if set[digits] == nil then
      set[digits] = crc32((locked and B.LOCKED_PREFIX or B.PLAIN_PREFIX) .. tostring(digits))
    end
    return set[digits]
  end

  -- One log line per screen, digit count and lock: what a badge drew (its sprite, the tint and the number, with the
  -- game's answers), so a badge that shows another look at another digit count names the step that differs.
  local trail_seen = {}
  local trail_log = nil
  local function Trail(piece, idx, level, locked, sprite, sprite_set, r, g, b, tinted, number, valued)
    local digits = #tostring(math.floor(level))
    local key = piece .. ":" .. digits .. ":" .. tostring(locked)
    if trail_seen[key] then
      return
    end
    trail_seen[key] = true
    trail_log = trail_log or VRFW.logger.new("BasicQOL.player_level_badge")
    trail_log(stem, piece, "instance", idx, "level", level, "locked", tostring(locked),
      string.format("sprite %08X set %s", VRFW.ids.unsigned(sprite), tostring(sprite_set)),
      string.format("tint %s %s %s answered %s", tostring(r), tostring(g), tostring(b), tostring(tinted)),
      "number", tostring(number), "valued", tostring(valued))
  end

  -- The battle's level sync of this screen: the cap (0 = none) and, for «dock», a function giving a handle's capped level.
  local function RouteCap()
    local r = B.route
    if r.cap == nil and r.game ~= nil and r.difficulty ~= nil then
      local chronicle = rawget(_ENV, "IsChronicleBattle")
      local ok, cap = false, 0
      if type(chronicle) ~= "function" or chronicle() == true then
        ok, cap = Game(Cmd.GAME_INFO, r.game, B.SYNC_FIELD, r.difficulty)
      end
      r.cap = ok and IsNumber(cap) and cap or 0
    end
    return r.cap or 0
  end

  local function DockActive()
    if B.dock_active == nil then
      local v = Game(B.SYNC_ACTIVE)
      B.dock_active = type(v) == "number" and v ~= 0
    end
    return B.dock_active
  end

  -- The level a handle's card shows under the game's level cap flag (the flag the dock screen sets for its team level).
  local function DockLevel(handle)
    local set, clear = rawget(_ENV, "SetLevelCapByteFlag"), rawget(_ENV, "ClearLevelCapByteFlag")
    if type(set) ~= "function" or type(clear) ~= "function" then
      return Game(Cmd.CHARA_STATUS, handle, B.LEVEL_FIELD)
    end
    set()
    local level = Game(Cmd.CHARA_STATUS, handle, B.LEVEL_FIELD)
    clear()
    return level
  end

  -- level, locked: what the badge of a card shows, from its status handle or the level its fill gave.
  local function Shown(handle, given)
    local rule = B.SYNC_RULE[stem]
    if rule == "dock" and IsNumber(handle) and DockActive() then
      return DockLevel(handle), true
    end
    local level = IsNumber(handle) and Game(Cmd.CHARA_STATUS, handle, B.LEVEL_FIELD) or given
    if rule == "route" and IsNumber(level) then
      local cap = RouteCap()
      if cap > 0 then
        return math.min(level, cap), true
      end
    end
    return level, false
  end

  -- The player's name as the game shows it on its cards: its full name or its short name, as the game's name setting
  -- (the nickname pill) picks.
  local function Name(card)
    if not IsNumber(card) then
      return ""
    end
    local field = Game(Cmd.FULL_NAMES_SHOWN) == false and B.SHORT_NAME_FIELD or B.FULL_NAME_FIELD
    local a, b = Game(Cmd.GET_CHARA_INFO, card, field)
    local s = type(a) == "string" and a or b
    return type(s) == "string" and s or ""
  end

  local function Key(ride, idx)
    return ride.piece .. ":" .. tostring(idx)
  end

  -- Whether this screen has the ride's layer (the rival screen has no badge layer).
  local function Present(ride)
    local p = B.present[ride.layer]
    if p == nil then
      local count = Real(Cmd.GET_CREATE_LAYER_NUM, ride.layer)
      p = type(count) == "number" and count > 0
      B.present[ride.layer] = p
    end
    return p
  end

  -- The piece draws right above its card, as the game puts a piece over its parent (the user title over its name plate:
  -- the parent's priority + 1, include/soccer/soccer_common UpdateUserNamePlate); the name over its plate. The game sets
  -- a card's priority itself (the formation's order, the focused card's raise), so the pieces follow every change.
  local function Above(ride, idx, card_priority)
    if type(card_priority) == "number" then
      local s = Shares()
      local step = s.above + (ride.kind == "name" and s.name_above or 0)
      Real(Cmd.SET_DRAW_PRIORITY, ride.layer, idx, card_priority + step, true)
    end
  end

  -- The card no longer carries the piece: nothing was read for it.
  local function Drop(ride, idx)
    local key = Key(ride, idx)
    B.pending[key] = nil
    B.waiting[key] = nil
    if B.drawn[key] then
      Real(Cmd.SET_LAYER_VISIBLE, ride.layer, idx, false)
      B.drawn[key] = nil
    end
  end

  -- The pieces of a card follow the card's visibility: the game hides and shows a filled card again without filling it
  -- anew (until 2026-12-03 a card shown again stayed without its badge).
  local function Follow(ride, idx, on)
    local key = Key(ride, idx)
    if B.pending[key] ~= nil then
      B.pending[key].on = on
    end
    if B.waiting[key] ~= nil then
      B.waiting[key].on = on
    end
    if B.drawn[key] then
      Real(Cmd.SET_LAYER_VISIBLE, ride.layer, idx, on)
    end
  end

  -- The badge on its open instance: its sprite, tint and number; false when the card shows no level.
  local function DrawBadge(ride, idx, fill, card, plate)
    local level, locked = Shown(fill.handle, fill.given)
    if not IsNumber(level) then
      return false
    end
    local x, y, scale = Place(card, plate)
    Real(Cmd.SET_LAYER_LOCAL_SCALE, ride.layer, scale, scale, 1, idx)
    Real(Cmd.SET_LAYER_LOCAL_POS, ride.layer, x, y, 0, idx)
    local sprite = Sprite(level, locked)
    local sprite_set = Real(Cmd.SET_SPRITE, ride.layer, B.ATLAS, sprite, B.PLATE_SLOT, 0, idx)
    local tinted, r, g, b = Tint(ride, idx)
    local number = Real(Cmd.PRIM_INDEX, ride.layer, idx, B.NUMBER)
    local valued = nil
    if type(number) == "number" then
      valued = Real(Cmd.PRIM_VALUE, ride.layer, idx, number, level)
    end
    Trail(ride.piece, idx, level, locked, sprite, sprite_set, r, g, b, tinted, number, valued)
    return true
  end

  -- The name plate on its open instance: the plate quad stretched to the plate's box; false without a name.
  local function DrawPlate(ride, idx, fill, card, plate)
    if Name(fill.card) == "" then
      return false
    end
    local x, y, w, h = PlateBox(card, plate)
    Real(Cmd.SET_LAYER_LOCAL_SCALE, ride.layer, w / plate.w, h / plate.h, 1, idx)
    Real(Cmd.SET_LAYER_LOCAL_POS, ride.layer, x, y, 0, idx)
    Real(Cmd.SET_SPRITE, ride.layer, B.ATLAS, B.NAME_PLATE_SPRITE, B.PLATE_SLOT, 0, idx)
    Tint(ride, idx)
    return true
  end

  -- The name on its open instance: name_height_share of the plate's height tall, squeezed across (never cut) to
  -- name_width_share of its width; false without a name.
  local function DrawName(ride, idx, fill, card, plate)
    local name = Name(fill.card)
    local box = TextBox(ride.layer, idx)
    if name == "" or box == nil then
      return false
    end
    local s = Shares()
    local x, y, w, h = PlateBox(card, plate)
    local scale = s.name_height * h / box.h
    Real(Cmd.SET_MENU_TEXT_STRING, ride.layer, B.NAME_NODE, name, idx)
    local drawn = VRFW.text_fold.measure(ride.layer, idx, B.NAME_NODE, name)
    local across = scale
    if drawn ~= nil and drawn * scale > s.name_width * w then
      across = s.name_width * w / drawn
    end
    Real(Cmd.SET_LAYER_LOCAL_SCALE, ride.layer, across, scale, 1, idx)
    Real(Cmd.SET_LAYER_LOCAL_POS, ride.layer, x, y, 0, idx)
    return true
  end

  local DRAW = { badge = DrawBadge, plate = DrawPlate, name = DrawName }

  local function Copy(fill, on)
    return { layer = fill.layer, idx = fill.idx, handle = fill.handle, given = fill.given, card = fill.card, on = on }
  end

  -- One piece of a filled card: on the row of the size the card shows, placed and drawn, shown. `set_up`: called from
  -- the piece instance's OnSetupLayer (it is open; no open check).
  local DrawRide
  function DrawRide(ride, fill, set_up)
    local idx = fill.idx
    local key = Key(ride, idx)
    if not set_up and Real(Cmd.IS_OPEN_LAYER, ride.layer, idx) ~= true then
      B.pending[key] = Copy(fill, true)
      return
    end
    local plate, cards = Plate(ride, idx), Cards(fill.layer, idx)
    if plate == nil and ride.kind == "name" then
      B.waiting[key] = Copy(fill, fill.on ~= false)
      Real(Cmd.SET_LAYER_VISIBLE, ride.layer, idx, false)
      return
    end
    if plate == nil or cards == nil then
      Drop(ride, idx)
      return
    end
    local small = Real(Cmd.IS_MESH_VISIBLE, fill.layer, B.SMALL_BASE, idx) == true
    if not DRAW[ride.kind](ride, idx, fill, small and cards.small or cards.large, plate) then
      Drop(ride, idx)
      return
    end
    Real(Cmd.SET_LAYER_ATTACH_LOCATOR_TRACE, fill.layer, idx, ride.large, not small)
    Real(Cmd.SET_LAYER_ATTACH_LOCATOR_TRACE, fill.layer, idx, ride.small, small)
    Above(ride, idx, Real(Cmd.GET_DRAW_PRIORITY, fill.layer, idx))
    Real(Cmd.SET_LAYER_VISIBLE, ride.layer, idx, true)
    B.drawn[key] = { ride = ride, idx = idx }
    -- the names set up before any plate size was known
    for name_key, waiting in pairs(B.waiting) do
      B.waiting[name_key] = nil
      local name = B.rides[waiting.layer].name
      DrawRide(name, waiting, true)
      if not waiting.on then
        Follow(name, waiting.idx, false)
      end
    end
  end

  -- Which pieces the cards carry, from the row show_row (read at each fill, so a changed row shows at the next fill):
  -- kind -> whether it is drawn. A row that answers nothing keeps every piece (the row's default).
  local function Wanted()
    local s = Shares()
    local v = type(s.show_row) == "string" and Game(Cmd.VRFW_OPTION_GET, s.show_row) or nil
    if type(v) ~= "number" then
      return { badge = true, plate = true, name = true }
    end
    local names = v >= s.name_from
    return { badge = v >= s.badge_from, plate = names, name = names }
  end

  -- Every piece of card (layer, idx) the screen has; a piece the row turns off is dropped.
  local function Draw(layer, idx, handle, given, card)
    local rides = B.rides[layer]
    if rides == nil then
      return
    end
    local fill = { layer = layer, idx = idx or 0, handle = handle, given = given, card = card }
    if not IsNumber(fill.card) and IsNumber(handle) then
      fill.card = VRFW.player_badges.card_of(handle)
    end
    local wanted = Wanted()
    for _, kind in ipairs(B.KINDS) do
      local ride = rides[kind]
      if ride ~= nil and Present(ride) then
        if wanted[kind] then
          pcall(DrawRide, ride, fill, false)
        else
          pcall(Drop, ride, fill.idx)
        end
      end
    end
  end

  -- A piece instance the screen opened is set up: the last fill of its card is drawn on it (shown or hidden with its
  -- card); with none (no fill yet, or the card was emptied meanwhile) it is hidden until its card's next fill.
  local function PieceSetup(_, layer, idx)
    local ride = B.ride_of[layer]
    if ride == nil then
      return
    end
    idx = idx or 0
    local key = Key(ride, idx)
    local p = B.pending[key]
    B.pending[key] = nil
    if p == nil then
      Real(Cmd.SET_LAYER_VISIBLE, layer, idx, false)
      return
    end
    pcall(DrawRide, ride, p, true)
    if not p.on then
      Follow(ride, idx, false)
    end
  end

  local function Pack(...)
    return { n = select("#", ...), ... }
  end

  -- The coach's card (chara param id) of a match team's coach card fill: the soccer chara handle's param id, as the
  -- game's GetSoccerCharaInfo(handle, 5) reads it (include/soccer/soccer_common; 0 / nil / false: no chara).
  local function CoachCard(soccer)
    if soccer == nil or soccer == 0 or soccer == false then
      return nil
    end
    local has, card = Game(Cmd.SOCCER_CHARA_INFO, soccer, B.COACH_CARD_FIELD)
    return has and card or nil
  end

  -- The card fills: (layer, idx, status handle, ...), (layer, idx, chara param id, b, b, position, 0, level, ...), one
  -- table, or a coach card: (layer, idx, soccer chara handle, ...), (layer, idx, team, ...). The team's coach card names
  -- no chara (the game reads its coach itself), so it carries no plate: its pieces are dropped.
  local function CardFill(nxt, id, ...)
    local result = Pack(nxt(id, ...))
    ListChanged()
    local first, second, third = ...
    if id == Cmd.FILL_PLAYER_CARD_BY_TABLE then
      if type(first) == "table" then
        pcall(Draw, first.layerName, first.layerIdx, first.charaStHdl, first.level, first.charaParamId)
      end
    elseif id == Cmd.FILL_PLAYER_CARD_BY_STATUS then
      pcall(Draw, first, second, third, nil, nil)
    elseif id == Cmd.FILL_LEADER_CARD_BY_SOCCER_HANDLE then
      local ok, card = pcall(CoachCard, third)
      pcall(Draw, first, second, nil, nil, ok and card or nil)
    elseif id == Cmd.FILL_LEADER_CARD_OF_TEAM then
      pcall(Draw, first, second, nil, nil, nil)
    else
      pcall(Draw, first, second, nil, (select(8, ...)), third)
    end
    return table.unpack(result, 1, result.n)
  end

  -- A card instance the game hides takes its pieces with it, and brings them back when the game shows it again.
  local function CardVisible(nxt, id, layer, idx, on, ...)
    local rides = B.rides[layer]
    if rides ~= nil and type(on) == "boolean" then
      for _, ride in pairs(rides) do
        pcall(Follow, ride, idx or 0, on)
      end
    end
    return nxt(id, layer, idx, on, ...)
  end

  -- A card the game lifts or lowers takes its pieces along (only the pieces it carries).
  local function CardPriority(nxt, id, layer, idx, priority, ...)
    local result = Pack(nxt(id, layer, idx, priority, ...))
    local rides = B.rides[layer]
    if rides ~= nil then
      for _, ride in pairs(rides) do
        if B.drawn[Key(ride, idx or 0)] then
          pcall(Above, ride, idx or 0, priority)
        end
      end
    end
    return table.unpack(result, 1, result.n)
  end

  -- The bank's empty card (its UpdateCharaCard with no player, 0: the game hides the card's face, numbers and texts
  -- and sends no card fill; the set grid's «+» card) carries no piece: the pieces of the player it showed go.
  local function CardEmptied(_, layer, idx, handle)
    ListChanged()
    local rides = B.rides[layer]
    if rides == nil or handle ~= 0 then
      return
    end
    for _, ride in pairs(rides) do
      pcall(Drop, ride, idx or 0)
    end
  end

  -- A list shows a card instance only while it holds a row (row instances are a ring); the list view hides the others
  -- itself, with no script call, and calls OnListLayerAllUpdated once its rows are laid out (the game's item list hides
  -- its pieces there by CMND_IS_LAYER_VISIBLE of each item instance). Every card instance carrying pieces, or waiting
  -- for them, takes the list's visibility: the pieces of a card the list hid (a shorter list: a filter, the set grid)
  -- go with it, never showing over an empty place with the name and level of the row it held before. The game calls
  -- OnListLayerAllUpdated every frame: the instances are asked only in the two calls after the list changed (a row
  -- drawn, a card filled or emptied), never every frame (owner rule: no game calls per frame in menus).
  B.LIST_SETTLE = 2
  B.list_dirty = 0
  local function ListChanged()
    B.list_dirty = B.LIST_SETTLE
  end
  local function ListUpdated()
    if B.list_dirty <= 0 then
      return
    end
    B.list_dirty = B.list_dirty - 1
    local cards = {}
    local function note(card, idx)
      cards[card] = cards[card] or {}
      cards[card][idx] = true
    end
    for _, d in pairs(B.drawn) do
      note(d.ride.card, d.idx)
    end
    for _, list in ipairs({ B.pending, B.waiting }) do
      for _, fill in pairs(list) do
        note(fill.layer, fill.idx)
      end
    end
    for card, instances in pairs(cards) do
      for idx in pairs(instances) do
        local on = Real(Cmd.IS_LAYER_VISIBLE, card, idx)
        if type(on) == "boolean" then
          for _, ride in pairs(B.rides[card]) do
            pcall(Follow, ride, idx, on)
          end
        end
      end
    end
  end

  -- The route screen asks the battle's rival team at open (game, difficulty row): both are kept for its sync level.
  local function RouteBattle(nxt, id, game, difficulty, ...)
    if type(game) == "number" and type(difficulty) == "number" then
      B.route = { game = game, difficulty = difficulty, cap = nil }
    end
    return nxt(id, game, difficulty, ...)
  end

  VRFW.host.hook_command({ Cmd.FILL_PLAYER_CARD_BY_STATUS, Cmd.FILL_PLAYER_CARD, Cmd.FILL_PLAYER_CARD_BY_TABLE,
    Cmd.FILL_LEADER_CARD_BY_SOCCER_HANDLE, Cmd.FILL_LEADER_CARD_OF_TEAM }, CardFill, OWNER, { menu = true })
  VRFW.host.hook_command(Cmd.SET_LAYER_VISIBLE, CardVisible, OWNER, { menu = true })
  VRFW.host.hook_command(Cmd.SET_DRAW_PRIORITY, CardPriority, OWNER, { menu = true })
  VRFW.host.on(stem, "OnSetupLayer", { id = OWNER .. ".setup", phase = "after", fn = PieceSetup })
  -- the banks' own functions (no other screen of lua_patch.toml has them: nothing is hooked there)
  VRFW.host.on(stem, "UpdateCharaCard", { id = OWNER .. ".emptied", phase = "after", fn = CardEmptied })
  VRFW.host.on(stem, "UpdateItem", { id = OWNER .. ".row", phase = "after", fn = ListChanged })
  VRFW.host.on(stem, "OnListLayerAllUpdated", { id = OWNER .. ".list", phase = "after", fn = function()
    pcall(ListUpdated)
  end })
  if B.SYNC_RULE[stem] == "route" then
    VRFW.host.hook_command(Cmd.GAME_RIVAL_TEAM, RouteBattle, OWNER)
  end
end
