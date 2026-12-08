-- VRFW pass scramble rings (soccer_scramble_menu and its coach AI script soccer_scramble_coach_ai_menu): while a
-- VRFW.Match.PassScramble declaration plays the scramble, the «Choose!» screen opens with VRFW's rings. The stems have
-- no framework host, so the block wraps the script's globals with VRFW.host.wrap_once (InitializeScrambleMenu,
-- OnSetupLayer, OnOpenLayer, SetupScrambleGaugeBase, UpdateScrambleGaugeRingVisible, CalcNowScrambleRingRank,
-- GetGaugeMaterialColor, SetVisibleScrambleStatusNumLayerAll; a global one script lacks is skipped). The rows take this
-- scramble's state once the menu has asked for all three rings' players (the main script asks in
-- InitializeScrambleMenu, the coach AI script while it sets its rings up). When the menu asks the game for its own
-- contender (CMND_GET_SOCCER_SCRAMBLE_INFO kind 1), CMND_VRFW_PASS_SCRAMBLE_RINGS(team, contender) says whether VRFW
-- plays this scramble, which side the local team is and what each ring shows. A defending local side gets the passer
-- side's receiver and offered teammates for its rings (kind 1 and kind 0 answered with them). The percentages and the
-- game's two big DF / AT numbers are hidden; under each ring sits its pair «own vs other» (the viewer's value against
-- the other side's, the element bonus included: the values the judge compares), drawn with the game's own big number
-- (layer vrfw_pass_scramble_value, the object of soccer08_24_scramble_status_num_left): own in the blue number, the
-- other side's in the red one, each smaller, with the small DF / AT label the game would give that side (its role in
-- this scramble: CMND_GET_SOCCER_SCRAMBLE_INFO kind 2 of its side of the screen), and a «vs» text row of
-- vrfw_pass_scramble_ring_label between them; the pair is centred under its ring. A defender's receiver ring shows the
-- extra choice's pair too, under the first one, after the extra ring's glyph. No timing: the game's shrinking ring
-- stays hidden, the ring bands are drawn at the configured width and the menu's rank answers 0 (the game's «Perfect» /
-- «Miss» of a press is skipped in Rust); the coach AI script's cursor stops its ring on the real rank, so there only
-- the ring colours read rank 0. The passer side gets the extra ring (layer vrfw_pass_scramble_extra_ring: the button
-- glyph and its text, no portrait) over the receiver's ring, with its own pair under it; its press arrives as the menu
-- feed VRFW.pass_scramble: the rings end on the receiver's ring and CMND_VRFW_PASS_SCRAMBLE_EXTRA tells the judge.
-- Places and look: options.toml [config.pass_scramble_rings]. The pairs are set up once (when the rows are ready and
-- when the menu makes a layer) and follow the game's own per-frame placing of its rings (CMND_SET_LAYER_LOCAL_POS);
-- nothing else runs per frame.

-- one local for the whole block (the chunk's local budget is shared)
local pass_scramble_rings = {
  OWNER = "VRFW.pass_scramble_rings",
  GAUGE = @crc:soccer08_40_scramble_gauge@,
  PERCENT = @crc:soccer08_41_just_get_persentage_num@,
  PERCENT_BASE = @crc:soccer08_41_just_get_persentage@,
  LABEL = @crc:vrfw_pass_scramble_ring_label@,
  EXTRA = @crc:vrfw_pass_scramble_extra_ring@,
  VALUE = @crc:vrfw_pass_scramble_value@,
  -- the game's two big numbers (right = the screen's first contender, left = its second), hidden while VRFW plays
  STATUS = {@crc:soccer08_24_scramble_status_num_right@, @crc:soccer08_24_scramble_status_num_left@},
  -- the big number's parts (soccer_scramble_menu SetScrambleStatusNumPrim / SetupScrambleStatusNum): the blue (DF)
  -- and the red (AT) number prims, the offset number prim, the plus sign and the element arrows
  PRIM_BLUE = 3088365257,
  PRIM_RED = 555607923,
  PRIM_OFFSET = 1444599781,
  VALUE_NODES = {@crc:_pos_plus@, @crc:_pos_cover_arrow_u01@, @crc:_pos_cover_arrow_d01@},
  -- its DF / AT label: the sheet's gtxt_at01 slot swapped (soccer_common SwapTexturePowerNum)
  LABEL_SHEET = 1428040253,           -- #/menu/00_soccer/soccer08/soccer08_24/<LG>/soccer08_24.g4tx
  LABEL_SLOT = 1570539531,            -- gtxt_at01
  LABEL_AT = 3298154929,              -- gtxt_at02
  LABEL_DF = 1977618215,              -- gtxt_df01
  PRIM_NUMBER = 3609943765,           -- menu (layer, instance, prim index, value)
  PRIM_VISIBLE = 1233047821,          -- menu (layer, instance, prim, visible)
  SWAP_TEXTURE = 558735651,           -- menu (layer, sheet, new texture, slot, 0, instance)
  SCREEN_SIZE = 4207852906,           -- (2) width, (3) height of the screen in layout units
  -- the cmn03_01 back button's text box: its text node and the plates kept hidden
  TEXT_NODE = @crc:_text_cmd_back01@,
  HIDDEN_MESHES = {@crc:_cmd_back_base01@, @crc:_cmd_back_base01_add@},
  BUTTON_NODE = @crc:_text_btn01@,
  BUTTON_BASE = @crc:_btn_base01@,
  -- the game's shrinking ring (the timing), hidden on every ring while VRFW plays
  TIMING_RING = @crc:_scramble_ring01@,
  -- the ring's band rates (the game sets them in SetupScrambleGaugeBase)
  BANDS = {@crc:base_size01@, @crc:base_size02@},
  -- the extra ring is a button, not a player: the portrait, its level and its marker stay hidden
  EXTRA_MESHES = {@crc:_icon_scramble_chr_dmy01@, @crc:_gtxt_lv_face01@, @crc:_scramble_ring01@},
  EXTRA_NODES = {@crc:_pos_icon01_on@, @crc:_pos_icon01_off@},
  SCRAMBLE_INFO = @crc:CMND_GET_SOCCER_SCRAMBLE_INFO@,
  LOCAL_POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
  FEED = "VRFW.feed:VRFW.pass_scramble",
  KIND_TARGET = 0,                    -- CMND_GET_SOCCER_SCRAMBLE_INFO(0, k): the local team's offered teammate k
  KIND_CONTENDER = 1,                 -- CMND_GET_SOCCER_SCRAMBLE_INFO(1, team): that team's contender
  KIND_ROLE = 2,                      -- CMND_GET_SOCCER_SCRAMBLE_INFO(2, right): ok, the screen side attacks (AT)
  RINGS = 3,                          -- the game's rings: the receiver's (0) and the two teammates' (1, 2)
  EXTRA_SLOT = 3,                     -- the pair slot of the extra choice (slots 0..2 = the rings' places)
  SLOTS = 4,
  GLYPH_ROW = 4,                      -- the label row of the extra ring's glyph before a defender's extra pair
  config = nil,                       -- options.toml [config.pass_scramble_rings], read at the first scramble
  listened = false,                   -- the feed subscription was asked (once per VM)
  asking = false,                     -- InitializeScrambleMenu runs: its kind 1 ask opens VRFW's answer
  sides = nil,                        -- InitializeScrambleMenu's contenders: [1] the screen's right, [2] its left
  open = nil,                         -- this scramble's answer (nil = the game's own scramble)
  missing = {},                       -- globals the block could not wrap (logged at the first screen, not at load)
  -- the coach AI script: its own cursor plays the rings and stops one only on the game's top rank
  coach = type(SetupAutoPlayParam) == "function",
  colouring = false,                  -- GetGaugeMaterialColor runs: the ring colours read rank 0
}

local PassScrambleRings = {}          -- this block's functions

function PassScrambleRings.Log(...)
  pass_scramble_rings.logger = pass_scramble_rings.logger or VRFW.logger.new("VRFW pass scramble rings:", VRFW.logger.FEW_LINES)
  pass_scramble_rings.logger(...)
end

-- options.toml [config.pass_scramble_rings], read once; the screen's size with it (the game's percentage places its
-- rows from the ring by half of it: the pairs do the same).
function PassScrambleRings.Config()
  if pass_scramble_rings.config == nil then
    local function get(key, default)
      local value = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, "VRFW", "pass_scramble_rings." .. key)
      if type(value) ~= type(default) then
        PassScrambleRings.Log("options.toml [config.pass_scramble_rings]", key, "missing:", default, "is used")
        return default
      end
      return value
    end
    local w = VRFW.host.command(pass_scramble_rings.SCREEN_SIZE, 2)
    local h = VRFW.host.command(pass_scramble_rings.SCREEN_SIZE, 3)
    pass_scramble_rings.config = {
      pair_x = get("pair_x", 0), pair_y = get("pair_y", -92), pair_step = get("pair_step", 70),
      value_scale = get("value_scale", 0.5), digit_width = get("digit_width", 54),
      vs_text = get("vs_text", "vs"), vs_width = get("vs_width", 44), vs_gap = get("vs_gap", 6),
      label_x = get("label_x", 278), label_y = get("label_y", -145), label_scale = get("label_scale", 0.8),
      label_colour = get("label_colour", 0xFFFFFF), glyph_gap = get("glyph_gap", 40),
      extra_x = get("extra_x", 0), extra_y = get("extra_y", 0), ring_band = get("ring_band", 0),
      half_w = (type(w) == "number" and w or 1920) / 2, half_h = (type(h) == "number" and h or 1080) / 2,
    }
  end
  return pass_scramble_rings.config
end

-- The pairs of a ring's answer (`<own>:<other>` joined by `,`, `-` = unread): the ring's own pair and, marked `x`,
-- the extra choice's pair (a defender's receiver ring); each value a number or nil.
function PassScrambleRings.Pairs(answer)
  local main, extra = nil, nil
  for mark, own, other in string.gmatch(answer or "", "(x?)([%-%d]+):([%-%d]+)") do
    local pair = {own = tonumber(own), other = tonumber(other)}
    if mark ~= "" then
      extra = extra or pair
    else
      main = main or pair
    end
  end
  return main, extra
end

-- VRFW draws this scramble's rings: its answer is open and every ring's player is known.
function PassScrambleRings.Active()
  local open = pass_scramble_rings.open
  return open ~= nil and open.ready == true
end

-- The number of instances layer `layer` has now (0 before the menu made it).
function PassScrambleRings.Count(layer)
  local n = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, layer)
  return type(n) == "number" and n or 0
end

-- Label row `row` as this scramble wants it: its text shown, else hidden (the back button's plates always hidden).
function PassScrambleRings.ApplyLabel(row)
  local r = pass_scramble_rings
  local text = r.open ~= nil and r.open.label_text[row] or nil
  for _, mesh in ipairs(r.HIDDEN_MESHES) do
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, r.LABEL, mesh, false, row)
  end
  if text == nil or text == "" then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.LABEL, row, false)
    return
  end
  local c = PassScrambleRings.Config()
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, r.LABEL, r.TEXT_NODE, text, row)
  VRFW.host.menu_command(VRFW.commands.TEXT_COLOUR, r.LABEL, row, r.TEXT_NODE, true, VRFW.text_colour(c.label_colour))
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.LABEL, c.label_scale, c.label_scale, 1, row)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.LABEL, row, true)
end

-- Value `instance` (pair slot = instance / 2 rounded down; even = the viewer's own, odd = the other side's) as the game draws its big
-- number: own in the blue number, the other side's in the red one, the DF / AT label of that side's role, no plus, no
-- arrows, no offset number, at value_scale; hidden without a value.
function PassScrambleRings.ApplyValue(instance)
  local r = pass_scramble_rings
  local open = r.open
  local pair = open ~= nil and open.pairs[math.floor(instance / 2)] or nil
  local other = instance % 2 == 1
  local value = pair and (other and pair.other or pair.own) or nil
  if value == nil then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.VALUE, instance, false)
    return
  end
  local prim = other and r.PRIM_RED or r.PRIM_BLUE
  local index = VRFW.host.menu_command(@crc:CMND_SEARCH_PRIM_INDEX@, r.VALUE, instance, prim)
  VRFW.host.menu_command(r.PRIM_NUMBER, r.VALUE, instance, index, value)
  VRFW.host.menu_command(r.PRIM_VISIBLE, r.VALUE, instance, r.PRIM_BLUE, not other)
  VRFW.host.menu_command(r.PRIM_VISIBLE, r.VALUE, instance, r.PRIM_RED, other)
  VRFW.host.menu_command(r.PRIM_VISIBLE, r.VALUE, instance, r.PRIM_OFFSET, false)
  for _, node in ipairs(r.VALUE_NODES) do
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, r.VALUE, node, false, instance)
  end
  local attacks = (other and open.other_at) or (not other and open.own_at)
  VRFW.host.menu_command(r.SWAP_TEXTURE, r.VALUE, r.LABEL_SHEET, attacks and r.LABEL_AT or r.LABEL_DF, r.LABEL_SLOT, 0, instance)
  -- the game's own digit-count offset (its label over the first digit)
  if type(PlayScrambleStatusNumOffset) == "function" then
    PlayScrambleStatusNumOffset(r.VALUE, instance, value)
  end
  local c = PassScrambleRings.Config()
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.VALUE, c.value_scale, c.value_scale, 1, instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.VALUE, instance, true)
end

-- The band rates of ring `instance` of layer `layer` at the configured width.
function PassScrambleRings.ApplyBands(layer, instance)
  local band = PassScrambleRings.Config().ring_band
  for _, rate in ipairs(pass_scramble_rings.BANDS) do
    VRFW.host.menu_command(VRFW.commands.GROUP_RATE, layer, rate, 0, band, instance)
  end
end

-- The extra ring as this scramble wants it: a button ring with the choice's glyph for the passer side, else hidden.
function PassScrambleRings.ApplyExtra()
  local r = pass_scramble_rings
  local open = r.open
  if open == nil or not open.extra then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.EXTRA, 0, false)
    return
  end
  for _, mesh in ipairs(r.EXTRA_MESHES) do
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, r.EXTRA, mesh, false, 0)
  end
  for _, node in ipairs(r.EXTRA_NODES) do
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, r.EXTRA, node, false, 0)
  end
  PassScrambleRings.ApplyBands(r.EXTRA, 0)
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, r.EXTRA, r.BUTTON_NODE, open.glyph, 0)
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, r.EXTRA, r.BUTTON_BASE, true, 0)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.EXTRA, 0, true)
end

-- A layer of the game hidden while VRFW plays (the percentages, the big numbers).
function PassScrambleRings.Hide(layer, instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, false)
end

-- Every instance made so far of the game's layers VRFW replaces (percentages, big numbers) hidden.
function PassScrambleRings.HideGame()
  local r = pass_scramble_rings
  for _, layer in ipairs({r.PERCENT, r.PERCENT_BASE, r.STATUS[1], r.STATUS[2]}) do
    for instance = 0, PassScrambleRings.Count(layer) - 1 do
      PassScrambleRings.Hide(layer, instance)
    end
  end
end

-- The menu asks for the local team's contender: VRFW's answer for this scramble, kept for the whole screen.
function PassScrambleRings.Ask(team, contender)
  local r = pass_scramble_rings
  local ok, defender, receiver, t1, t2, l0, l1, l2, l3, glyph = VRFW.host.command(@crc:CMND_VRFW_PASS_SCRAMBLE_RINGS@, team, contender)
  if ok ~= true then
    r.open = nil
    return
  end
  r.open = {
    defender = defender == true, players = {receiver, t1, t2}, texts = {l0, l1, l2, l3}, glyph = glyph or "",
    own = contender, handles = {}, place = {}, receiver_place = nil, extra = false, pairs = {}, label_text = {},
    gauge_pos = {}, own_at = false, other_at = false, ready = false,
  }
  PassScrambleRings.Log("rings for team", team, defender and "(defender: the passer side's players)" or "(passer side)")
end

-- CMND_GET_SOCCER_SCRAMBLE_INFO: kind 1 opens VRFW's answer; a defender's kind 1 / kind 0 name the passer side's players.
function PassScrambleRings.Info(nxt, id, kind, arg, ...)
  local r = pass_scramble_rings
  if kind == r.KIND_CONTENDER and r.asking then
    r.asking = false
    local ok, contender = nxt(id, kind, arg, ...)
    PassScrambleRings.Ask(arg, contender)
    if r.open ~= nil then
      if r.open.defender then
        contender = r.open.players[1]
      end
      r.open.handles[0] = contender
    end
    return ok, contender
  end
  if kind == r.KIND_TARGET and r.open ~= nil and (arg == 0 or arg == 1) then
    local ok, handle = nxt(id, kind, arg, ...)
    if r.open.defender then
      ok, handle = true, r.open.players[arg + 2]
    end
    r.open.handles[arg + 1] = handle
    return ok, handle
  end
  return nxt(id, kind, arg, ...)
end

-- The rings' places left to right, as the main script sorts them (GetScrambleCharaScreenPos x): place -> ring. The
-- coach AI script keeps each ring at its own instance.
function PassScrambleRings.Places(open)
  if type(GetScrambleCharaScreenPos) ~= "function" then
    for ring = 0, pass_scramble_rings.RINGS - 1 do
      open.place[ring] = ring
    end
    open.receiver_place = 0
    return
  end
  local order = {}
  for ring = 0, pass_scramble_rings.RINGS - 1 do
    local x = GetScrambleCharaScreenPos(open.handles[ring], 0, 0)
    order[#order + 1] = {ring = ring, x = type(x) == "number" and x or 0}
  end
  table.sort(order, function(a, b) return a.x < b.x end)
  for place, entry in ipairs(order) do
    open.place[place - 1] = entry.ring
    if entry.ring == 0 then
      open.receiver_place = place - 1
    end
  end
end

-- Each side's role in this scramble as the game draws it on its big numbers: CMND_GET_SOCCER_SCRAMBLE_INFO kind 2 of
-- the screen side of the local contender (InitializeScrambleMenu's first contender = the right, the second = the left)
-- and of the other side; without a match the local side attacks when it passes.
function PassScrambleRings.Roles(open)
  local r = pass_scramble_rings
  local own_right = nil
  if r.sides ~= nil and open.own ~= nil then
    if open.own == r.sides[1] then
      own_right = true
    elseif open.own == r.sides[2] then
      own_right = false
    end
  end
  if own_right ~= nil then
    local ok_own, own_at = VRFW.host.command(r.SCRAMBLE_INFO, r.KIND_ROLE, own_right)
    local ok_other, other_at = VRFW.host.command(r.SCRAMBLE_INFO, r.KIND_ROLE, not own_right)
    if ok_own == true and ok_other == true then
      open.own_at, open.other_at = own_at == true, other_at == true
      PassScrambleRings.Log("roles from the game: own", open.own_at and "AT" or "DF", "other", open.other_at and "AT" or "DF")
      return
    end
  end
  open.own_at, open.other_at = not open.defender, open.defender
  PassScrambleRings.Log("roles from the side: own", open.own_at and "AT" or "DF", "other", open.other_at and "AT" or "DF")
end

-- This scramble's rings once every ring's player is known: places, pairs, «vs» rows, roles and the extra ring,
-- computed once.
function PassScrambleRings.Ready(open)
  local r = pass_scramble_rings
  local c = PassScrambleRings.Config()
  PassScrambleRings.Places(open)
  for place = 0, r.RINGS - 1 do
    local main, extra = PassScrambleRings.Pairs(open.texts[open.place[place] + 1])
    open.pairs[place] = main
    if extra ~= nil and open.defender then
      open.pairs[r.EXTRA_SLOT] = extra
      open.label_text[r.GLYPH_ROW] = open.glyph
    end
  end
  if not open.defender and open.glyph ~= "" then
    open.extra = true
    open.pairs[r.EXTRA_SLOT] = PassScrambleRings.Pairs(open.texts[r.EXTRA_SLOT + 1])
  end
  for slot = 0, r.SLOTS - 1 do
    local pair = open.pairs[slot]
    if pair ~= nil and pair.own ~= nil and pair.other ~= nil then
      open.label_text[slot] = c.vs_text
    end
  end
  PassScrambleRings.Roles(open)
  open.ready = true
  PassScrambleRings.Log("rings ready", r.coach and "(coach AI screen)" or "")
end

-- The game's rings made so far lose the timing: the shrinking ring hidden, the bands at VRFW's width.
function PassScrambleRings.ApplyRings()
  local r = pass_scramble_rings
  for ring = 0, PassScrambleRings.Count(r.GAUGE) - 1 do
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, r.GAUGE, r.TIMING_RING, false, ring)
    PassScrambleRings.ApplyBands(r.GAUGE, ring)
  end
end

-- The number of digits value `value` draws with (0 without one).
function PassScrambleRings.Digits(value)
  if value == nil then
    return 0
  end
  return #tostring(math.floor(math.abs(value)))
end

-- Pair slot `slot` centred under the ring at (x, y) of the ring layer: the two numbers (each placed by its right
-- edge, as the game places its big numbers) around the «vs» row; `place(layer, x, y, z, instance)` sets one place.
function PassScrambleRings.PlacePair(place, slot, x, y, z)
  local r = pass_scramble_rings
  local open = r.open
  local pair = open.pairs[slot]
  if pair == nil then
    return
  end
  local c = PassScrambleRings.Config()
  -- the ring layer's places are from the screen's centre, the number and text layers' from its top left
  local ax, ay = x + c.half_w + c.pair_x, y - c.half_h + c.pair_y
  if slot == r.EXTRA_SLOT and open.defender then
    ay = ay - c.pair_step
  end
  local digit = c.digit_width * c.value_scale
  local half = c.vs_width * c.label_scale / 2 + c.vs_gap
  local own_w, other_w = PassScrambleRings.Digits(pair.own) * digit, PassScrambleRings.Digits(pair.other) * digit
  local left = ax - (own_w + 2 * half + other_w) / 2
  local mid = left + own_w + half
  place(r.VALUE, left + own_w, ay, z, slot * 2)
  place(r.VALUE, mid + half + other_w, ay, z, slot * 2 + 1)
  -- the text row's own offset (its text box sits away from its layer's place) undone at its scale
  local lx, ly = c.label_x * c.label_scale, c.label_y * c.label_scale
  place(r.LABEL, mid + lx, ay + ly, z, slot)
  if slot == r.EXTRA_SLOT and open.defender then
    place(r.LABEL, left - c.glyph_gap + lx, ay + ly, z, r.GLYPH_ROW)
  end
end

-- Ring place `instance` of the game's rings at (x, y, z): its pair, and at the receiver's ring the extra ring with its
-- pair (the passer side) or the extra choice's pair under the receiver's (a defender).
function PassScrambleRings.PlaceRing(place, instance, x, y, z)
  local r = pass_scramble_rings
  local open = r.open
  if instance < r.RINGS then
    PassScrambleRings.PlacePair(place, instance, x, y, z)
  end
  if instance ~= open.receiver_place then
    return
  end
  if open.extra then
    local c = PassScrambleRings.Config()
    place(r.EXTRA, x + c.extra_x, y + c.extra_y, z, 0)
    PassScrambleRings.PlacePair(place, r.EXTRA_SLOT, x + c.extra_x, y + c.extra_y, z)
  elseif open.defender then
    PassScrambleRings.PlacePair(place, r.EXTRA_SLOT, x, y, z)
  end
end

-- The rows at the rings the menu placed before they were ready.
function PassScrambleRings.PlaceAll(open)
  local place = function(layer, x, y, z, instance)
    VRFW.host.menu_command(pass_scramble_rings.LOCAL_POS, layer, x, y, z, instance)
  end
  for instance, at in pairs(open.gauge_pos) do
    PassScrambleRings.PlaceRing(place, instance, at.x, at.y, at.z)
  end
end

-- The menu set rings up: once every ring's player is known the rows, the rings, the percentages and the big numbers
-- take this scramble's state; before that VRFW's rows stay hidden.
function PassScrambleRings.Setup()
  local r = pass_scramble_rings
  local open = r.open
  if open ~= nil and not open.ready and open.handles[0] ~= nil and open.handles[1] ~= nil and open.handles[2] ~= nil then
    PassScrambleRings.Ready(open)
    PassScrambleRings.ApplyRings()
    PassScrambleRings.HideGame()
    PassScrambleRings.PlaceAll(open)
  end
  for row = 0, PassScrambleRings.Count(r.LABEL) - 1 do
    PassScrambleRings.ApplyLabel(row)
  end
  for instance = 0, PassScrambleRings.Count(r.VALUE) - 1 do
    PassScrambleRings.ApplyValue(instance)
  end
  if PassScrambleRings.Count(r.EXTRA) > 0 then
    PassScrambleRings.ApplyExtra()
  end
end

-- CMND_SET_LAYER_LOCAL_POS: a ring's place carries its pair (and at the receiver's ring the extra ring).
function PassScrambleRings.Place(nxt, id, layer, x, y, z, instance, ...)
  local r = pass_scramble_rings
  local open = r.open
  if open ~= nil and layer == r.GAUGE and type(x) == "number" and type(y) == "number" and type(instance) == "number" then
    local at = open.gauge_pos[instance] or {}
    at.x, at.y, at.z = x, y, z
    open.gauge_pos[instance] = at
    if open.ready then
      PassScrambleRings.PlaceRing(function(l, px, py, pz, i) nxt(id, l, px, py, pz, i) end, instance, x, y, z)
    end
  end
  return nxt(id, layer, x, y, z, instance, ...)
end

-- The feed: the extra ring's press ends the rings on the receiver's ring while they still run (the main script's
-- DecideScrambleTarget, the coach AI script's StopScrambleGaugeRing).
function PassScrambleRings.Feed(pressed)
  local open = pass_scramble_rings.open
  if pressed ~= 1 or not PassScrambleRings.Active() or not open.extra then
    return
  end
  if IsRunScrambleGaugeRing() ~= true then
    return
  end
  if type(GetSelectScrambleRingIndex) == "function" and GetSelectScrambleRingIndex() >= 0 then
    return
  end
  local decide = DecideScrambleTarget or StopScrambleGaugeRing
  if VRFW.host.command(@crc:CMND_VRFW_PASS_SCRAMBLE_EXTRA@) == true then
    decide(open.receiver_place)
    PassScrambleRings.Log("extra ring pressed")
  end
end

-- InitializeScrambleMenu(right, left, ...): a fresh answer per screen (the first kind 1 ask opens it), the screen's
-- two contenders kept for the roles, then the rows take it.
function PassScrambleRings.Initialize(previous, right, left, ...)
  local r = pass_scramble_rings
  r.open, r.asking, r.sides = nil, true, {right, left}
  if not r.listened then
    r.listened = true
    if #r.missing > 0 then
      PassScrambleRings.Log("not defined in this script:", table.concat(r.missing, ", "), "(their part stays the game's)")
    end
    local ok, why = VRFW.menu_event.on(r.FEED, 0, r.OWNER, PassScrambleRings.Feed)
    if not ok and why ~= VRFW.menu_event.LATER then
      PassScrambleRings.Log("the feed does not reach this menu: the extra ring cannot be pressed:", tostring(why))
    end
  end
  local results = table.pack(previous(right, left, ...))
  PassScrambleRings.Setup()
  return table.unpack(results, 1, results.n)
end

-- OnSetupLayer: VRFW's rows take this scramble's state when the menu makes them; the game's rings lose the timing;
-- the game's big numbers stay hidden while VRFW plays.
function PassScrambleRings.SetupLayer(layer, instance)
  local r = pass_scramble_rings
  if layer == r.GAUGE and r.open ~= nil and not r.open.ready then
    PassScrambleRings.Setup()
  elseif layer == r.LABEL then
    PassScrambleRings.ApplyLabel(instance)
  elseif layer == r.VALUE then
    PassScrambleRings.ApplyValue(instance)
  elseif layer == r.EXTRA then
    PassScrambleRings.ApplyExtra()
  elseif (layer == r.STATUS[1] or layer == r.STATUS[2]) and r.open ~= nil then
    PassScrambleRings.Hide(layer, instance)
  end
end

-- OnOpenLayer: the game's percentage rows and big numbers stay hidden while VRFW plays.
function PassScrambleRings.OpenLayer(layer, instance)
  local r = pass_scramble_rings
  if r.open == nil then
    return
  end
  if (PassScrambleRings.Active() and (layer == r.PERCENT or layer == r.PERCENT_BASE)) or layer == r.STATUS[1] or layer == r.STATUS[2] then
    PassScrambleRings.Hide(layer, instance)
  end
end

-- SetupScrambleGaugeBase(ring): the game's band rates are set; VRFW's width replaces them.
function PassScrambleRings.GaugeBase(ring)
  if PassScrambleRings.Active() then
    PassScrambleRings.ApplyBands(pass_scramble_rings.GAUGE, ring or 0)
  end
end

-- UpdateScrambleGaugeRingVisible(ring): the game shows its shrinking ring; it stays hidden while VRFW plays.
function PassScrambleRings.RingVisible(ring)
  local r = pass_scramble_rings
  if PassScrambleRings.Active() then
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, r.GAUGE, r.TIMING_RING, false, ring)
  end
end

-- Wraps the script's global `name` once (VRFW.host.wrap_once): `after(...)` runs after the game's function with its
-- arguments. A global the script lacks is noted for the first screen's log line.
function PassScrambleRings.After(name, after)
  PassScrambleRings.Wrap(name, function(nxt, ...)
    local results = table.pack(nxt(...))
    after(...)
    return table.unpack(results, 1, results.n)
  end)
end

-- VRFW.host.wrap_once of the script's global `name` under this block's owner; a global the script lacks is noted.
function PassScrambleRings.Wrap(name, fn)
  if not VRFW.host.wrap_once(name, pass_scramble_rings.OWNER, fn) then
    local missing = pass_scramble_rings.missing
    missing[#missing + 1] = name
  end
end

PassScrambleRings.Wrap("InitializeScrambleMenu", PassScrambleRings.Initialize)
-- the menu's timing rank means nothing while VRFW plays: 0, with none of the game's «just» colours (the coach AI
-- cursor stops its ring on the real rank, so there only the colours read 0)
PassScrambleRings.Wrap("CalcNowScrambleRingRank", function(nxt, ...)
  local r = pass_scramble_rings
  if PassScrambleRings.Active() and (not r.coach or r.colouring) then
    return 0
  end
  return nxt(...)
end)
PassScrambleRings.Wrap("GetGaugeMaterialColor", function(nxt, ...)
  local r = pass_scramble_rings
  r.colouring = true
  local results = table.pack(nxt(...))
  r.colouring = false
  return table.unpack(results, 1, results.n)
end)
-- the game shows its two big numbers: they stay hidden while VRFW plays (the pairs under the rings replace them)
PassScrambleRings.Wrap("SetVisibleScrambleStatusNumLayerAll", function(nxt, visible, ...)
  if pass_scramble_rings.open ~= nil then
    visible = false
  end
  return nxt(visible, ...)
end)
PassScrambleRings.After("OnSetupLayer", PassScrambleRings.SetupLayer)
PassScrambleRings.After("OnOpenLayer", PassScrambleRings.OpenLayer)
PassScrambleRings.After("SetupScrambleGaugeBase", PassScrambleRings.GaugeBase)
PassScrambleRings.After("UpdateScrambleGaugeRingVisible", PassScrambleRings.RingVisible)

VRFW.host.hook_command(pass_scramble_rings.SCRAMBLE_INFO, PassScrambleRings.Info, pass_scramble_rings.OWNER)
VRFW.host.hook_command(pass_scramble_rings.LOCAL_POS, PassScrambleRings.Place, pass_scramble_rings.OWNER, { menu = true })
