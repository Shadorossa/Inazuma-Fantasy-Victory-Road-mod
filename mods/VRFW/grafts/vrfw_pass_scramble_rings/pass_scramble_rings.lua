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
-- game's two big DF / AT numbers are hidden; under each ring sits its pair «AT vs DF» on two half pills (red AT left,
-- blue DF right, layer vrfw_pass_scramble_pill), the element bonus included (the values the judge compares): each value
-- in the game's own big number (layer vrfw_pass_scramble_value, the object of soccer08_24_scramble_status_num_left)
-- with the small DF / AT label of its side's role (CMND_GET_SOCCER_SCRAMBLE_INFO kind 2 of its side of the screen), the
-- AT one always red and the DF one always blue; the viewer's own value exact, the other side's an approximate range
-- «lo-hi» in the same big number (two numbers and a dash cut from the game's own digits; percentages of the true value shifted once
-- per scramble); a «vs» text row between them; each half as wide as its own digits, the bar centred under the ring; beside each value the face of its player (layer vrfw_pass_scramble_face:
-- the AT value's owner, the passer or the receiver by the choice, and the defending contender). A defender's receiver
-- ring shows the extra choice's pair too, under the first one, after the extra ring's glyph. When the judge decides,
-- the local side's chosen bubble gets a coloured ring round its button (layer vrfw_pass_scramble_result: won, lost on
-- the values, or read by the defender), which pulses once and stays. No timing: the game's shrinking ring
-- stays hidden, the ring bands are drawn at the configured width and the menu's rank answers 0 (the game's «Perfect» /
-- «Miss» of a press is skipped in Rust); the coach AI script's cursor stops its ring on the real rank, so there only
-- the ring colours read rank 0. The passer side gets the extra ring (layer vrfw_pass_scramble_extra_ring: the button
-- glyph and its text, no portrait) over the receiver's ring, with its own pair under it; its press arrives as the menu
-- feed VRFW.pass_scramble: the rings end on the receiver's ring and CMND_VRFW_PASS_SCRAMBLE_EXTRA tells the judge.
-- A sure winner (its lowest number on screen above the other side's highest) gets green numbers and «↗» (layer
-- vrfw_pass_scramble_glyph), the other side red numbers and «↘»; decided once per scramble.
-- Places and look: options.toml [config.pass_scramble_rings]. The pairs are set up once (when the rows are ready and
-- when the menu makes a layer) and follow the game's own per-frame placing of its rings (CMND_SET_LAYER_LOCAL_POS).
-- The result stays on screen: the game asks CloseScrambleMenu as the choosing ends, before its judge runs (scramble
-- state 2, the judge in state 4), so while VRFW plays the close is held until result_hold_s after the judge's result
-- (at most result_wait_s for a result that never comes) and then asked as the game asked it; the menu's own Step
-- checks that time (a clock compare only, no engine call) while a close is held.

-- one local for the whole block (the chunk's local budget is shared)
local pass_scramble_rings = {
  OWNER = "VRFW.pass_scramble_rings",
  GAUGE = @crc:soccer08_40_scramble_gauge@,
  PERCENT = @crc:soccer08_41_just_get_persentage_num@,
  PERCENT_BASE = @crc:soccer08_41_just_get_persentage@,
  LABEL = @crc:vrfw_pass_scramble_ring_label@,
  EXTRA = @crc:vrfw_pass_scramble_extra_ring@,
  VALUE = @crc:vrfw_pass_scramble_value@,
  PILL = @crc:vrfw_pass_scramble_pill@,
  FACE = @crc:vrfw_pass_scramble_face@,
  RESULT = @crc:vrfw_pass_scramble_result@,
  -- the round face's portrait (soccer00_53_aura_buff_chara_icon): its mesh and texture slot (SwapLayerFaceIconTexBySoccerCharaHdl)
  FACE_MESH = @crc:_icon_chr_aura_dmy01@,
  FACE_SLOT = @crc:icon_chr_aura_dmy01@,
  -- the quads per pair slot: per half its two outer corners and its outer side strip (VRFW's plain round box pieces,
  -- PILL_EDGES), then its body as PILL_STRIPS strips left to right (the background's gradient), then a range's dash;
  -- the pill layer's count (Menus/pass_scramble_rings.toml) is SLOTS * PILL_PARTS
  PILL_EDGE = 3,
  PILL_STRIPS = 8,
  PILL_HALF = 11,                     -- PILL_EDGE + PILL_STRIPS: parts below it are the AT half's
  PILL_PARTS = 25,                    -- 2 * PILL_HALF + the dash + the two icon plates
  DASH = 22,                          -- the part of a range's dash
  ICON_PLATE = 23,                    -- the parts of the left and the right player icon's square plate (23, 24)
  -- the plain art shape of each half's edge parts (vrfw_plain_<shape>): AT half rounded on the left, DF half on the
  -- right; a body strip is round_c
  PILL_EDGES = {{[0] = "round_tl", "round_bl", "round_l"}, {[0] = "round_tr", "round_br", "round_r"}},
  -- the range dash: a sprite per role of VRFW's atlas vrfw_pass_scramble (Images/vrfw_pass_scramble/image.toml, made
  -- from the game's num_cover digits: red = the AT number's, blue = the DF number's), DASH_SIZE texels at scale 1
  DASH_ATLAS = VRFW.crc32("#/menu/220_img/vrfw_pass_scramble/vrfw_pass_scramble.g4tx"),
  DASH_AT = @crc:vrfw_pass_scramble_dash_red@,
  DASH_DF = @crc:vrfw_pass_scramble_dash_blue@,
  DASH_WIN = @crc:vrfw_pass_scramble_dash_green@,
  DASH_SIZE = {30, 15},
  -- the sure winner's digits (owner 2026-12-18): green copies of the game's red num_cover digits in the same atlas
  -- (vrfw_pass_scramble_green_<digit>), DIGIT_SIZE texels at scale 1 like the game's; per pair slot GLYPHS quads of
  -- layer GLYPH: DIGITS_MAX digits of the low (or only) number, DIGITS_MAX of a range's high number, then the AT
  -- side's arrow and the DF side's
  GLYPH = @crc:vrfw_pass_scramble_glyph@,
  DIGIT_SIZE = {68, 64},
  DIGITS_MAX = 4,
  GLYPHS = 10,
  ARROW_AT = 8,
  -- the arrows: the game's own element arrows (soccer08_24's language-free sheet), turned: the green «^» up as «↗»
  -- for the sure winner, the orange «v» tinted to arrow_lose_colour as «↘» for the other side; ARROW_SIZE texels
  ARROW_ATLAS = VRFW.crc32("#/menu/00_soccer/soccer08/soccer08_24/soccer08_24.g4tx"),
  ARROW_WIN = @crc:tech_arrow01@,
  ARROW_LOSE = @crc:tech_arrow02@,
  ARROW_SIZE = {48, 40},
  -- the value instances per pair slot: the viewer's own value, the other side's (exact, or a range's low end) and a
  -- range's high end
  VALUES = 3,
  VALUE_OWN = 0,
  VALUE_OTHER = 1,
  VALUE_HIGH = 2,
  -- the big number's DF / AT label mesh (soccer08_24.g4pkm), hidden on a range's high end
  LABEL_MESH = @crc:_gtxt_at01@,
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
  FEED = "VRFW.pass_scramble",
  KIND_TARGET = 0,                    -- CMND_GET_SOCCER_SCRAMBLE_INFO(0, k): the local team's offered teammate k
  KIND_CONTENDER = 1,                 -- CMND_GET_SOCCER_SCRAMBLE_INFO(1, team): that team's contender
  KIND_ROLE = 2,                      -- CMND_GET_SOCCER_SCRAMBLE_INFO(2, right): ok, the screen side attacks (AT)
  RINGS = 3,                          -- the game's rings: the receiver's (0) and the two teammates' (1, 2)
  EXTRA_SLOT = 3,                     -- the pair slot of the extra choice (slots 0..2 = the rings' places)
  SLOTS = 4,
  GLYPH_ROW = 4,                      -- the label row of the extra ring's glyph before a defender's extra pair
  FEED_EXTRA = 1,                     -- the feed's first value: the extra ring was pressed
  FEED_RESULT = 2,                    -- the feed's first value: the judge's result (bubble, result)
  config = nil,                       -- options.toml [config.pass_scramble_rings], read at the first scramble
  listened = false,                   -- the feed subscription was asked (once per VM)
  asking = false,                     -- InitializeScrambleMenu runs: its kind 1 ask opens VRFW's answer
  sides = nil,                        -- InitializeScrambleMenu's contenders: [1] the screen's right, [2] its left
  open = nil,                         -- this scramble's answer (nil = the game's own scramble)
  missing = {},                       -- globals the block could not wrap (logged at the first screen, not at load)
  -- the coach AI script: its own cursor plays the rings and stops one only on the game's top rank
  coach = type(SetupAutoPlayParam) == "function",
  colouring = false,                  -- GetGaugeMaterialColor runs: the ring colours read rank 0
  close = nil,                        -- the held CloseScrambleMenu: {nxt, args, asked = ms, at = ms or nil}
  no_art_logged = false,              -- the missing plain art was logged (once per VM)
  no_clock_logged = false,            -- the clock that did not answer was logged (once per VM)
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
    local function get(key, kind)
      return VRFW.host.config("VRFW", "pass_scramble_rings." .. key, kind or "number")
    end
    local w = VRFW.host.command(VRFW.commands.SCREEN_SIZE, 2)
    local h = VRFW.host.command(VRFW.commands.SCREEN_SIZE, 3)
    pass_scramble_rings.config = {
      pair_x = get("pair_x"), pair_y = get("pair_y"), pair_step = get("pair_step"),
      value_scale = get("value_scale"), digit_width = get("digit_width"), bar_max = get("bar_max"),
      vs_text = get("vs_text", "string"), vs_width = get("vs_width"), vs_gap = get("vs_gap"),
      value_anchor = get("value_anchor"), vs_anchor = get("vs_anchor"),
      label_x = get("label_x"), label_y = get("label_y"), label_scale = get("label_scale"),
      label_colour = get("label_colour"), glyph_gap = get("glyph_gap"),
      extra_x = get("extra_x"), extra_y = get("extra_y"), ring_band = get("ring_band"),
      range_width_pct = get("range_width_pct"), range_shift_pct = get("range_shift_pct"),
      range_round = get("range_round"),
      dash_gap = get("dash_gap"), dash_y = get("dash_y"),
      pill_height = get("pill_height"), pill_pad = get("pill_pad"), pill_y = get("pill_y"),
      pill_corner = get("pill_corner"),
      pill_alpha = get("pill_alpha"), pill_at_colour = get("pill_at_colour"), pill_df_colour = get("pill_df_colour"),
      pill_mid_colour = get("pill_mid_colour"),
      arrow_scale = get("arrow_scale"), arrow_gap = get("arrow_gap"), arrow_y = get("arrow_y"),
      arrow_turn = get("arrow_turn"), arrow_lose_colour = get("arrow_lose_colour"),
      face_size = get("face_size"), face_border = get("face_border"), face_gap = get("face_gap"), face_scale = get("face_scale"),
      face_x = get("face_x"), face_y = get("face_y"),
      result_x = get("result_x"), result_y = get("result_y"), result_size = get("result_size"),
      result_pulse_ms = get("result_pulse_ms"), result_pulse_scale = get("result_pulse_scale"),
      result_colours = {get("result_won_colour"), get("result_lost_colour"), get("result_read_colour"),
        get("result_overpower_colour")},
      result_hold_ms = math.max(0, get("result_hold_s") or 0) * 1000,
      result_wait_ms = math.max(0, get("result_wait_s") or 0) * 1000,
      half_w = (type(w) == "number" and w or 1920) / 2, half_h = (type(h) == "number" and h or 1080) / 2,
    }
  end
  return pass_scramble_rings.config
end

-- The pairs of a ring's answer (`<own>:<other>/<owner>` joined by `,`, `-` = unread): the ring's own pair and, marked
-- `x`, the extra choice's pair (a defender's receiver ring); each value a number or nil, owner = the handle of the
-- passer side's player whose stat the AT value is.
function PassScrambleRings.Pairs(answer)
  local main, extra = nil, nil
  for mark, own, other, owner in string.gmatch(answer or "", "(x?)([%-%d]+):([%-%d]+)/(%d+)") do
    local pair = {own = tonumber(own), other = tonumber(other), owner = tonumber(owner)}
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

-- A 0xRRGGBB colour as the menu's 0..1 parts.
function PassScrambleRings.Rgb(colour)
  local c = math.floor(colour)
  return math.floor(c / 65536) % 256 / 255, math.floor(c / 256) % 256 / 255, c % 256 / 255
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
  local scale = c.label_scale * PassScrambleRings.Scale(r.open, row == r.GLYPH_ROW and r.EXTRA_SLOT or row)
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, r.LABEL, r.TEXT_NODE, text, row)
  VRFW.host.menu_command(VRFW.commands.TEXT_COLOUR, r.LABEL, row, r.TEXT_NODE, true, VRFW.text_colour(c.label_colour))
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.LABEL, scale, scale, 1, row)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.LABEL, row, true)
end

-- Whether value `instance` (pair slot = instance / VALUES; part VALUE_OWN = the viewer's own, the others the other
-- side's) is the attacking (AT) side's.
function PassScrambleRings.Attacks(open, instance)
  if instance % pass_scramble_rings.VALUES == pass_scramble_rings.VALUE_OWN then
    return open.own_at
  end
  return open.other_at
end

-- The number value `instance` shows (nil = none): the viewer's own value, the other side's exact value or its
-- range's low end, or its range's high end.
function PassScrambleRings.ValueOf(open, instance)
  local r = pass_scramble_rings
  local slot, part = math.floor(instance / r.VALUES), instance % r.VALUES
  local pair, range = open.pairs[slot], open.range[slot]
  if pair == nil or pair.own == nil or pair.other == nil then
    return nil
  end
  if part == r.VALUE_OWN then
    return pair.own
  elseif part == r.VALUE_OTHER then
    return range ~= nil and range.low or pair.other
  end
  return range ~= nil and range.high or nil
end

-- Value `instance` (pair slot = instance / VALUES) as the game draws its big number: the red number for the AT side,
-- the blue one for the DF side (a decided pair: the sure winner's prims hidden under its green glyphs, the other
-- side's number red), the DF / AT label of that side's role (none on a range's high end), no plus, no
-- arrows, no offset number, at value_scale; hidden without a value.
function PassScrambleRings.ApplyValue(instance)
  local r = pass_scramble_rings
  local open = r.open
  local value = open ~= nil and PassScrambleRings.ValueOf(open, instance) or nil
  if value == nil then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.VALUE, instance, false)
    return
  end
  local attacks = PassScrambleRings.Attacks(open, instance)
  -- a decided pair: the sure winner's number is drawn green by the glyphs (both prims hidden), the other side's red
  local look = PassScrambleRings.Look(open, math.floor(instance / r.VALUES), instance % r.VALUES == r.VALUE_OWN)
  local red = look == "lose" or (look == nil and attacks)
  local prim = red and r.PRIM_RED or r.PRIM_BLUE
  local index = VRFW.host.menu_command(@crc:CMND_SEARCH_PRIM_INDEX@, r.VALUE, instance, prim)
  VRFW.host.menu_command(r.PRIM_NUMBER, r.VALUE, instance, index, value)
  VRFW.host.menu_command(r.PRIM_VISIBLE, r.VALUE, instance, r.PRIM_BLUE, look == nil and not red)
  VRFW.host.menu_command(r.PRIM_VISIBLE, r.VALUE, instance, r.PRIM_RED, look ~= "win" and red)
  VRFW.host.menu_command(r.PRIM_VISIBLE, r.VALUE, instance, r.PRIM_OFFSET, false)
  for _, node in ipairs(r.VALUE_NODES) do
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, r.VALUE, node, false, instance)
  end
  local label = instance % r.VALUES ~= r.VALUE_HIGH
  VRFW.host.menu_command(r.SWAP_TEXTURE, r.VALUE, r.LABEL_SHEET, attacks and r.LABEL_AT or r.LABEL_DF, r.LABEL_SLOT, 0, instance)
  -- the game's own digit-count offset (its label over the first digit); it shows the label again, so the label's
  -- visibility (hidden on a range's high end) is set after it
  if type(PlayScrambleStatusNumOffset) == "function" then
    PlayScrambleStatusNumOffset(r.VALUE, instance, value)
  end
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, r.VALUE, r.LABEL_MESH, label, instance)
  -- TEMP probe (range labels, 2026-12-15): what each value asked and whether its label mesh is shown after the offset
  PassScrambleRings.Probe("value probe: instance", instance, "value", value, "role", attacks and "AT" or "DF",
    "label asked", label and (attacks and "AT" or "DF") or "hidden",
    "label mesh after the offset", PassScrambleRings.LabelShown(instance))
  local scale = PassScrambleRings.Config().value_scale * PassScrambleRings.Scale(open, math.floor(instance / r.VALUES))
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.VALUE, scale, scale, 1, instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.VALUE, instance, true)
end

-- TEMP probe (range labels, 2026-12-15): its own log, 200 lines a session (the scramble's own log keeps its 20).
function PassScrambleRings.Probe(...)
  pass_scramble_rings.probe_logger = pass_scramble_rings.probe_logger or VRFW.logger.new("VRFW pass scramble rings:", 200)
  pass_scramble_rings.probe_logger(...)
end

-- TEMP probe (range labels, 2026-12-15): whether value instance `instance`'s DF / AT label mesh is shown now (a one-off
-- read through CMND_VRFW_LAYER_MESH_VISIBLE, never per frame): "shown", "hidden" or "unread".
function PassScrambleRings.LabelShown(instance)
  local r = pass_scramble_rings
  local id = VRFW.commands.VRFW_LAYER_MESH_VISIBLE
  local shown = id ~= nil and VRFW.host.command(id, r.VALUE, instance, r.LABEL_MESH) or nil
  if shown == nil then
    return "unread"
  end
  return shown and "shown" or "hidden"
end

-- Whether the plain art and the quad tint reach this script (VRFW.screen_art, VRFW.screen_kit); without them the pills
-- and the result ring stay hidden, logged once.
function PassScrambleRings.CanDraw()
  local r = pass_scramble_rings
  if VRFW.screen_art ~= nil and VRFW.screen_kit ~= nil then
    return true
  end
  if not r.no_art_logged then
    r.no_art_logged = true
    PassScrambleRings.Log("VRFW.screen_art / VRFW.screen_kit not in this script: no pills, no result ring")
  end
  return false
end

-- Where pill part `part` sits across the whole pill, 0 = its left end, 1 = its right end: an edge part at its half's
-- end, a body strip at its middle (the AT half spans 0 to 0.5, the DF half 0.5 to 1).
function PassScrambleRings.PillAt(part)
  local r = pass_scramble_rings
  local df = part >= r.PILL_HALF
  local k = part - (df and r.PILL_HALF or 0)
  if k < r.PILL_EDGE then
    return df and 1 or 0
  end
  return ((df and 1 or 0) + (k - r.PILL_EDGE + 0.5) / r.PILL_STRIPS) / 2
end

-- The background's colour at `t` across the pill (0 left, 1 right): pill_at_colour to pill_mid_colour at the centre to
-- pill_df_colour (owner 2026-12-18: the left team's colour to the right one's, always), as 0..1 parts.
function PassScrambleRings.PillColour(t)
  local c = PassScrambleRings.Config()
  local from, to = c.pill_at_colour, c.pill_mid_colour
  if t >= 0.5 then
    from, to, t = c.pill_mid_colour, c.pill_df_colour, t - 0.5
  end
  local f = t * 2
  local r1, g1, b1 = PassScrambleRings.Rgb(from)
  local r2, g2, b2 = PassScrambleRings.Rgb(to)
  return r1 + (r2 - r1) * f, g1 + (g2 - g1) * f, b1 + (b2 - b1) * f
end

-- Pill quad `instance` (pair slot = instance / PILL_PARTS; parts: per half two corners, a side strip and its body
-- strips, then the range's dash) as this scramble wants it: a pill part its plain round box piece in the background's
-- colour where it sits (PillColour) at pill_alpha,
-- the dash its role's dash sprite (DASH_AT / DASH_DF, untinted, opaque); sized and placed by PlacePair; hidden without
-- a pair (the dash without a range).
function PassScrambleRings.ApplyPill(instance)
  local r = pass_scramble_rings
  local open = r.open
  local pair = open ~= nil and open.pairs[math.floor(instance / r.PILL_PARTS)] or nil
  if pair == nil or pair.own == nil or pair.other == nil or not PassScrambleRings.CanDraw() then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.PILL, instance, false)
    return
  end
  local c = PassScrambleRings.Config()
  local part = instance % r.PILL_PARTS
  local dash = part == r.DASH
  if dash and open.range[math.floor(instance / r.PILL_PARTS)] == nil then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.PILL, instance, false)
    return
  end
  local tex, sprite, red, green, blue
  if part >= r.ICON_PLATE then
    -- the square plate behind a player icon, in the colour of its side's role (the left icon is the viewer's)
    local at = (part == r.ICON_PLATE) == open.own_at
    tex, sprite = VRFW.screen_art.plain("round_c")
    red, green, blue = PassScrambleRings.Rgb(at and c.pill_at_colour or c.pill_df_colour)
    VRFW.host.menu_command(VRFW.screen_kit.C.SPRITE, r.PILL, tex, sprite, VRFW.screen_kit.QUAD_SLOT, 0, instance)
    VRFW.screen_kit.tint(r.PILL, instance, red, green, blue)
    VRFW.host.menu_command(VRFW.screen_kit.C.ALPHA, r.PILL, instance, 0, 1)
    local size = open.pill_size[instance]
    if size ~= nil then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.PILL, size.w / VRFW.screen_kit.QUAD_SIDE, size.h / VRFW.screen_kit.QUAD_SIDE, 1, instance)
    end
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.PILL, instance, true)
    return
  end
  if dash then
    local look = PassScrambleRings.Look(open, math.floor(instance / r.PILL_PARTS), false)
    local piece = look == "win" and r.DASH_WIN or ((look == "lose" or (look == nil and open.other_at)) and r.DASH_AT or r.DASH_DF)
    tex, sprite, red, green, blue = r.DASH_ATLAS, piece, 1, 1, 1
  else
    local df = part >= r.PILL_HALF
    local edge = r.PILL_EDGES[df and 2 or 1][part - (df and r.PILL_HALF or 0)]
    tex, sprite = VRFW.screen_art.plain(edge or "round_c")
    -- the left half is the viewer's: red when he attacks, blue when he defends; the gradient follows
    local at = PassScrambleRings.PillAt(part)
    red, green, blue = PassScrambleRings.PillColour(open.own_at and at or 1 - at)
  end
  VRFW.host.menu_command(VRFW.screen_kit.C.SPRITE, r.PILL, tex, sprite, VRFW.screen_kit.QUAD_SLOT, 0, instance)
  VRFW.screen_kit.tint(r.PILL, instance, red, green, blue)
  VRFW.host.menu_command(VRFW.screen_kit.C.ALPHA, r.PILL, instance, 0, dash and 1 or c.pill_alpha)
  local size = open.pill_size[instance]
  if size ~= nil then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.PILL, size.w / VRFW.screen_kit.QUAD_SIDE, size.h / VRFW.screen_kit.QUAD_SIDE, 1, instance)
  end
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.PILL, instance, true)
end

-- The handle of face `instance`'s player (pair slot = instance / 2; even = the left face, the viewer's side, odd = the
-- right one, the rival's: the AT value's owner is the AT side's player, the defending contender the DF side's); nil
-- without a pair.
function PassScrambleRings.FaceHandle(open, instance)
  local pair = open.pairs[math.floor(instance / 2)]
  if pair == nil or pair.own == nil or pair.other == nil then
    return nil
  end
  local left = instance % 2 == 0
  local hdl = (left == open.own_at) and pair.owner or open.rival
  return (type(hdl) == "number" and hdl ~= 0) and hdl or nil
end

-- Face `instance` as this scramble wants it: its player's round face at face_scale (the game's own HUD face swap,
-- soccer_common SwapLayerFaceIconTexBySoccerCharaHdl), else hidden.
function PassScrambleRings.ApplyFace(instance)
  local r = pass_scramble_rings
  local open = r.open
  local hdl = open ~= nil and PassScrambleRings.FaceHandle(open, instance) or nil
  if hdl == nil or type(SwapLayerFaceIconTexBySoccerCharaHdl) ~= "function" then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.FACE, instance, false)
    return
  end
  local scale = PassScrambleRings.Config().face_scale * PassScrambleRings.Scale(open, math.floor(instance / 2))
  SwapLayerFaceIconTexBySoccerCharaHdl(hdl, r.FACE, instance, r.FACE_MESH, r.FACE_SLOT, nil, 1, true, true, true, false, false)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.FACE, scale, scale, 1, instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.FACE, instance, true)
end

-- The result ring as this scramble wants it: the plain ring round the chosen bubble's button in the result's colour,
-- else hidden (its place and its pulse follow the rings' placing: PlaceResult).
function PassScrambleRings.ApplyResult()
  local r = pass_scramble_rings
  local open = r.open
  local result = open ~= nil and open.result or nil
  if result == nil or not PassScrambleRings.CanDraw() then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.RESULT, 0, false)
    return
  end
  local tex, sprite = VRFW.screen_art.plain("ring")
  local red, green, blue = PassScrambleRings.Rgb(result.colour)
  VRFW.host.menu_command(VRFW.screen_kit.C.SPRITE, r.RESULT, tex, sprite, VRFW.screen_kit.QUAD_SLOT, 0, 0)
  VRFW.screen_kit.tint(r.RESULT, 0, red, green, blue)
  result.scale = nil
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.RESULT, 0, true)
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
  local ok, defender, receiver, t1, t2, l0, l1, l2, l3, glyph, rival = VRFW.host.command(@crc:CMND_VRFW_PASS_SCRAMBLE_RINGS@, team, contender)
  if ok ~= true then
    r.open = nil
    return
  end
  r.open = {
    defender = defender == true, players = {receiver, t1, t2}, texts = {l0, l1, l2, l3}, glyph = glyph or "",
    rival = rival, own = contender, handles = {}, place = {}, ring_place = {}, receiver_place = nil, extra = false,
    pairs = {}, label_text = {}, range = {}, verdict = {}, scale = {}, pill_size = {}, gauge_pos = {}, glyph_pos = {},
    result = nil, own_at = false, other_at = false, ready = false,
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
      open.ring_place[ring] = ring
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
    open.ring_place[entry.ring] = place - 1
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

-- The framework's monotonic clock in ms (CMND_VRFW_CLOCK_MS: VRFW.now_ms lives only in the scripts' VM, not in a
-- menu's); nil when it does not answer (logged once: then no shift, no pulse, no hold).
function PassScrambleRings.Now()
  local r = pass_scramble_rings
  local ms = VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)
  if type(ms) == "number" then
    return ms
  end
  if not r.no_clock_logged then
    r.no_clock_logged = true
    PassScrambleRings.Log("CMND_VRFW_CLOCK_MS does not answer: ranges unshifted, no pulse, no hold of the screen")
  end
  return nil
end

-- A draw in [-1, 1] for pair slot `slot`, made once per scramble from the clock (the menu's own: no game state); 0
-- without the clock.
function PassScrambleRings.Draw(slot)
  local now = PassScrambleRings.Now()
  if now == nil then
    return 0
  end
  local seed = (math.floor(now) + (slot + 1) * 7919) % 100003
  return ((seed * 7907) % 10007) / 10007 * 2 - 1
end

-- The other side's `value` as an approximate range {low, high} (owner 2026-12-11: never the exact value, every part a
-- percentage of it): ±range_width_pct % round a centre shifted by up to ±range_shift_pct % (one draw per scramble and
-- pair slot), each end rounded to range_round for the display only. nil for a value of 0 or below (shown exact).
function PassScrambleRings.Range(value, slot)
  local c = PassScrambleRings.Config()
  if value <= 0 then
    return nil
  end
  local centre = value * (1 + PassScrambleRings.Draw(slot) * c.range_shift_pct / 100)
  local half = value * c.range_width_pct / 100
  local step = c.range_round > 0 and c.range_round or 1
  local function shown(x)
    return math.max(0, math.floor(x / step + 0.5) * step)
  end
  return {low = shown(centre - half), high = shown(centre + half)}
end

-- Pair slot `slot`'s verdict on the numbers on screen (owner 2026-12-18): "own" or "other" when that side's lowest
-- number is above the other side's highest (the viewer's own value is exact, the other side's its range or exact
-- value), nil when the ranges touch or an exact tie is possible.
function PassScrambleRings.Verdict(open, slot)
  local pair, range = open.pairs[slot], open.range[slot]
  if pair == nil or pair.own == nil or pair.other == nil then
    return nil
  end
  local low, high = pair.other, pair.other
  if range ~= nil then
    low, high = range.low, range.high
  end
  if pair.own > high then
    return "own"
  elseif low > pair.own then
    return "other"
  end
  return nil
end

-- How pair slot `slot`'s own side (`own` true) or other side is drawn: "win" (green, «↗»), "lose" (red, «↘») or nil
-- (undecided: its role's colour, no arrow).
function PassScrambleRings.Look(open, slot, own)
  local verdict = open.verdict[slot]
  if verdict == nil then
    return nil
  end
  return (verdict == "own") == own and "win" or "lose"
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
  -- the other side's ranges
  for slot = 0, r.SLOTS - 1 do
    local pair = open.pairs[slot]
    if pair ~= nil and pair.own ~= nil and pair.other ~= nil then
      open.range[slot] = PassScrambleRings.Range(pair.other, slot)
      open.verdict[slot] = PassScrambleRings.Verdict(open, slot)
      local own_half, vs_w, other_half = PassScrambleRings.Widths(open, slot)
      open.scale[slot] = math.min(1, c.bar_max / (own_half + vs_w + other_half))
    end
  end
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

-- The width of one number at value_scale (digit_width per digit at scale 1).
function PassScrambleRings.NumberWidth(value)
  local c = PassScrambleRings.Config()
  return PassScrambleRings.Digits(value) * c.digit_width * c.value_scale
end

-- The width of the viewer's own value (`own` true) or the other side's in pair slot `slot`: one number, or a range's
-- two numbers with the dash between them (dash_gap each side).
function PassScrambleRings.SideWidth(open, slot, own)
  local w = PassScrambleRings.NumbersWidth(open, slot, own)
  if open.verdict[slot] ~= nil then
    local c = PassScrambleRings.Config()
    w = w + c.arrow_gap + PassScrambleRings.ArrowSize()
  end
  return w
end

-- The width of one side's numbers alone: one number, or a range's two numbers with the dash between them.
function PassScrambleRings.NumbersWidth(open, slot, own)
  local c = PassScrambleRings.Config()
  local range = not own and open.range[slot] or nil
  if range == nil then
    return PassScrambleRings.NumberWidth(own and open.pairs[slot].own or open.pairs[slot].other)
  end
  return PassScrambleRings.NumberWidth(range.low) + c.dash_gap + PassScrambleRings.DashSize() + c.dash_gap + PassScrambleRings.NumberWidth(range.high)
end

-- The widths of pair slot `slot`'s bar at full size: the viewer's half, «vs» and the rival's half, each half as wide as
-- its icon, its digits (a range's two numbers) and its arrow.
function PassScrambleRings.Widths(open, slot)
  local c = PassScrambleRings.Config()
  local ends = c.pill_pad + c.face_size + 2 * c.face_border + c.face_gap + c.vs_gap
  return ends + PassScrambleRings.SideWidth(open, slot, true), c.vs_width * c.label_scale,
    ends + PassScrambleRings.SideWidth(open, slot, false)
end

-- The size of pair slot `slot`'s bar (1 = full): smaller only when its digits make it wider than bar_max.
function PassScrambleRings.Scale(open, slot)
  return open.scale[slot] or 1
end

-- An arrow's width and height (ARROW_SIZE texels at arrow_scale).
function PassScrambleRings.ArrowSize()
  local r, c = pass_scramble_rings, PassScrambleRings.Config()
  return r.ARROW_SIZE[1] * c.arrow_scale, r.ARROW_SIZE[2] * c.arrow_scale
end

-- The digits of `value` left to right (a whole number, never below 0).
function PassScrambleRings.DigitsOf(value)
  local out, s = {}, tostring(math.floor(math.abs(value or 0)))
  for k = 1, #s do
    out[k] = tonumber(string.sub(s, k, k))
  end
  return out
end

-- Glyph quad `instance` (pair slot = instance / GLYPHS) as this scramble wants it, set once: a digit of the sure
-- winner's green number (its low or only number, then a range's high one), or a side's arrow of a decided pair, sized
-- at value_scale / arrow_scale and turned by arrow_turn degrees (the «^» clockwise, the «v» counterclockwise); hidden
-- otherwise. Placed by PlacePair.
function PassScrambleRings.ApplyGlyph(instance)
  local r = pass_scramble_rings
  local open = r.open
  local slot, part = math.floor(instance / r.GLYPHS), instance % r.GLYPHS
  local verdict = open ~= nil and open.verdict[slot] or nil
  local function hide()
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.GLYPH, instance, false)
  end
  if verdict == nil or not PassScrambleRings.CanDraw() then
    hide()
    return
  end
  local c = PassScrambleRings.Config()
  local tex, sprite, w, h, turn, red, green, blue
  if part >= r.ARROW_AT then
    local at = part == r.ARROW_AT
    local look = PassScrambleRings.Look(open, slot, at == open.own_at)
    w, h = PassScrambleRings.ArrowSize()
    tex = r.ARROW_ATLAS
    if look == "win" then
      sprite, turn, red, green, blue = r.ARROW_WIN, -c.arrow_turn, 1, 1, 1
    else
      sprite, turn = r.ARROW_LOSE, c.arrow_turn
      red, green, blue = PassScrambleRings.Rgb(c.arrow_lose_colour)
    end
  else
    local digit = PassScrambleRings.WinDigit(open, slot, part)
    if digit == nil then
      hide()
      return
    end
    tex, sprite, turn, red, green, blue = r.DASH_ATLAS, VRFW.crc32("vrfw_pass_scramble_green_" .. digit), 0, 1, 1, 1
    w, h = r.DIGIT_SIZE[1] * c.value_scale, r.DIGIT_SIZE[2] * c.value_scale
  end
  local scale = PassScrambleRings.Scale(open, slot)
  w, h = w * scale, h * scale
  VRFW.host.menu_command(VRFW.screen_kit.C.SPRITE, r.GLYPH, tex, sprite, VRFW.screen_kit.QUAD_SLOT, 0, instance)
  VRFW.screen_kit.tint(r.GLYPH, instance, red, green, blue)
  VRFW.host.menu_command(VRFW.screen_kit.C.ALPHA, r.GLYPH, instance, 0, 1)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.GLYPH, w / VRFW.screen_kit.QUAD_SIDE, h / VRFW.screen_kit.QUAD_SIDE, 1, instance)
  VRFW.host.menu_command(VRFW.commands.LAYER_ROTATE, r.GLYPH, 0, 0, math.rad(turn), instance)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, r.GLYPH, instance, true)
end

-- The sure winner's numbers in pair slot `slot` ({number} or a range's {low, high}).
function PassScrambleRings.WinNumbers(open, slot)
  local pair, range = open.pairs[slot], open.range[slot]
  if open.verdict[slot] == "own" then
    return {pair.own}
  end
  return range ~= nil and {range.low, range.high} or {pair.other}
end

-- The digit glyph `part` of pair slot `slot` shows (nil = none): digit part % DIGITS_MAX of the sure winner's number
-- part // DIGITS_MAX.
function PassScrambleRings.WinDigit(open, slot, part)
  local r = pass_scramble_rings
  local number = PassScrambleRings.WinNumbers(open, slot)[math.floor(part / r.DIGITS_MAX) + 1]
  if number == nil then
    return nil
  end
  return PassScrambleRings.DigitsOf(number)[part % r.DIGITS_MAX + 1]
end

-- Glyph quad `instance` at (x, y, z), sent only when its place changed (the rings' placing comes every frame).
function PassScrambleRings.PlaceGlyph(place, instance, x, y, z)
  local r = pass_scramble_rings
  local at = r.open.glyph_pos[instance]
  if at ~= nil and at.x == x and at.y == y and at.z == z then
    return
  end
  r.open.glyph_pos[instance] = {x = x, y = y, z = z}
  place(r.GLYPH, x, y, z, instance)
end

-- The range dash's width and height at value_scale (DASH_SIZE texels at scale 1, as the digits it was cut from).
function PassScrambleRings.DashSize()
  local r, c = pass_scramble_rings, PassScrambleRings.Config()
  return r.DASH_SIZE[1] * c.value_scale, r.DASH_SIZE[2] * c.value_scale
end

-- Pair slot `slot` centred under the ring at (x, y) of the ring layer, left to right: the AT half (pill_pad, the AT
-- player's face, its value), «vs», the DF half (its value, the DF player's face, pill_pad). Each half is as wide
-- as its own digits need (Widths), and the whole bar is centred under the ring, not «vs»; a bar wider than bar_max is
-- drawn smaller as a whole, round its centre (Scale). Each value sits next to «vs» (vs_gap from it) and each face at its half's outer end. A number grows to the
-- left of its place (owner screenshot 2026-12-11: its digits end at the place): value_anchor 1 places it by its right
-- edge. A range is its low number, its role's dash sprite (DASH_SIZE at value_scale, dash_gap from each number) and
-- its high number. The two half pills meet at the middle of «vs» (round outer corners, square inner edge). `place(layer, x, y, z,
-- instance)` sets one place.
function PassScrambleRings.PlacePair(place, slot, x, y, z)
  local r = pass_scramble_rings
  local open = r.open
  local pair = open.pairs[slot]
  if pair == nil or pair.own == nil or pair.other == nil then
    return
  end
  local c = PassScrambleRings.Config()
  -- the ring layer's places are from the screen's centre, the other layers' from its top left
  local ax, ay = x + c.half_w + c.pair_x, y - c.half_h + c.pair_y
  if slot == r.EXTRA_SLOT and open.defender then
    ay = ay - c.pair_step
  end
  -- everything below is laid out at full size; the bar's scale moves each place towards its centre
  local scale, set = PassScrambleRings.Scale(open, slot), place
  place = function(layer, px, py, pz, instance)
    set(layer, ax + (px - ax) * scale, ay + (py - ay) * scale, pz, instance)
  end
  local face = c.face_size + 2 * c.face_border      -- an icon with its plate's border
  local own_half, vs_w, other_half = PassScrambleRings.Widths(open, slot)
  local left = ax - (own_half + vs_w + other_half) / 2
  local vs_left = left + own_half
  local middle, right = vs_left + vs_w / 2, vs_left + vs_w + other_half
  local own_left = vs_left - c.vs_gap - PassScrambleRings.SideWidth(open, slot, true)        -- the viewer's side is always the left one
  local other_left = vs_left + vs_w + c.vs_gap
  -- one side's numbers from its left edge: the value, or a range's low number, dash and high number; a decided pair's
  -- arrow after them (arrow_gap), and the sure winner's green digits over its (hidden) numbers, one digit_width each
  local look_own = PassScrambleRings.Look(open, slot, true)
  local function side(own, from)
    local base = slot * r.VALUES
    local look = own and look_own or PassScrambleRings.Look(open, slot, false)
    local nth = 0
    local function number(part, value, at)
      place(r.VALUE, at + PassScrambleRings.NumberWidth(value) * c.value_anchor, ay, z, base + part)
      if look == "win" then
        -- the prim's digits end at its place: they start NumberWidth before it
        local step, left = c.digit_width * c.value_scale, at + PassScrambleRings.NumberWidth(value) * (c.value_anchor - 1)
        for k = 1, math.min(PassScrambleRings.Digits(value), r.DIGITS_MAX) do
          local glyph = slot * r.GLYPHS + nth * r.DIGITS_MAX + k - 1
          PassScrambleRings.PlaceGlyph(place, glyph, left + (k - 0.5) * step, ay, z)
        end
      end
      nth = nth + 1
    end
    local range = not own and open.range[slot] or nil
    if range == nil then
      number(own and r.VALUE_OWN or r.VALUE_OTHER, own and pair.own or pair.other, from)
    else
      number(r.VALUE_OTHER, range.low, from)
      local dash_w, dash_h = PassScrambleRings.DashSize()
      local dash_x = from + PassScrambleRings.NumberWidth(range.low) + c.dash_gap + dash_w / 2
      PassScrambleRings.PillPart(place, slot * r.PILL_PARTS + r.DASH, dash_x, ay + c.dash_y, dash_w, dash_h, z, scale)
      number(r.VALUE_HIGH, range.high, dash_x + dash_w / 2 + c.dash_gap)
    end
    if look ~= nil then
      local arrow_w = PassScrambleRings.ArrowSize()
      local glyph = slot * r.GLYPHS + r.ARROW_AT + ((own == open.own_at) and 0 or 1)
      local arrow_x = from + PassScrambleRings.NumbersWidth(open, slot, own) + c.arrow_gap + arrow_w / 2
      PassScrambleRings.PlaceGlyph(place, glyph, arrow_x, ay + c.arrow_y, z)
    end
  end
  side(true, own_left)
  side(false, other_left)
  -- the text rows' own offset (their text box sits away from their layer's place) undone at their scale
  local function text_place(row, tx)
    place(r.LABEL, tx + c.label_x * c.label_scale, ay + c.label_y * c.label_scale, z, row)
  end
  text_place(slot, vs_left + vs_w * c.vs_anchor)
  if slot == r.EXTRA_SLOT and open.defender then
    text_place(r.GLYPH_ROW, left - c.glyph_gap)
  end
  local fy = ay + c.face_y
  place(r.FACE, left + c.pill_pad + face / 2 + c.face_x, fy, z, slot * 2)
  place(r.FACE, right - c.pill_pad - face / 2 + c.face_x, fy, z, slot * 2 + 1)
  -- each icon's square plate (its role's colour) is face_border larger than the icon on every side
  local plate = c.face_size + 2 * c.face_border
  local lx, rx = left + c.pill_pad + face / 2 + c.face_x, right - c.pill_pad - face / 2 + c.face_x
  PassScrambleRings.PillPart(place, slot * r.PILL_PARTS + r.ICON_PLATE, lx, fy, plate, plate, z, scale)
  PassScrambleRings.PillPart(place, slot * r.PILL_PARTS + r.ICON_PLATE + 1, rx, fy, plate, plate, z, scale)
  -- the half pills: boxes with pill_corner round outer corners (kept between 1 and half the height), square where
  -- they meet at the middle of «vs»; each half = its two corners, its outer side strip between them and its body
  -- in PILL_STRIPS equal strips left to right, side by side, never overlapping (overlapping translucent quads would
  -- darken)
  local h, py = c.pill_height, ay + c.pill_y
  local k = math.max(1, math.min(c.pill_corner, h / 2))
  local top, bottom = py + h / 2 - k / 2, py - h / 2 + k / 2
  local function half(first, edge_x, from, to)
    local base = slot * r.PILL_PARTS + first
    PassScrambleRings.PillPart(place, base, edge_x, top, k, k, z, scale)
    PassScrambleRings.PillPart(place, base + 1, edge_x, bottom, k, k, z, scale)
    PassScrambleRings.PillPart(place, base + 2, edge_x, py, k, h - 2 * k, z, scale)
    local w = (to - from) / r.PILL_STRIPS
    for strip = 0, r.PILL_STRIPS - 1 do
      PassScrambleRings.PillPart(place, base + r.PILL_EDGE + strip, from + w * (strip + 0.5), py, w, h, z, scale)
    end
  end
  half(0, left + k / 2, left + k, middle)
  half(r.PILL_HALF, right - k / 2, middle, right - k)
end

-- Pill quad `instance` w x h (at full size, drawn at `scale`) centred on (x, y); its scale sent only when its size changed.
function PassScrambleRings.PillPart(place, instance, x, y, w, h, z, scale)
  w, h = w * scale, h * scale
  local r = pass_scramble_rings
  local size = r.open.pill_size[instance]
  if size == nil or size.w ~= w or size.h ~= h then
    r.open.pill_size[instance] = {w = w, h = h}
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.PILL, w / VRFW.screen_kit.QUAD_SIDE, h / VRFW.screen_kit.QUAD_SIDE, 1, instance)
  end
  place(r.PILL, x, y, z, instance)
end

-- The result ring round the button of the bubble at (x, y) of the ring layer: result_size, pulsing for result_pulse_ms
-- after the result (up to result_pulse_scale and back), then held; its scale is sent only when it changed.
function PassScrambleRings.PlaceResult(place, x, y, z)
  local r = pass_scramble_rings
  local result = r.open.result
  local c = PassScrambleRings.Config()
  local now = PassScrambleRings.Now()
  local t = (now ~= nil and result.start ~= nil) and (now - result.start) / math.max(1, c.result_pulse_ms) or 1
  local grow = (t > 0 and t < 1) and math.sin(math.pi * t) * (c.result_pulse_scale - 1) or 0
  local scale = c.result_size * (1 + grow) / VRFW.screen_kit.QUAD_SIDE
  if result.scale ~= scale then
    result.scale = scale
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, r.RESULT, scale, scale, 1, 0)
  end
  place(r.RESULT, x + c.half_w + c.result_x, y - c.half_h + c.result_y, z, 0)
end

-- Ring place `instance` of the game's rings at (x, y, z): its pair, at the receiver's ring the extra ring with its
-- pair (the passer side) or the extra choice's pair under the receiver's (a defender), and the result ring at the
-- local side's chosen bubble.
function PassScrambleRings.PlaceRing(place, instance, x, y, z)
  local r = pass_scramble_rings
  local open = r.open
  if instance < r.RINGS then
    PassScrambleRings.PlacePair(place, instance, x, y, z)
  end
  local result = open.result
  if result ~= nil and result.bubble < r.RINGS and open.ring_place[result.bubble] == instance then
    PassScrambleRings.PlaceResult(place, x, y, z)
  end
  if instance ~= open.receiver_place then
    return
  end
  if open.extra then
    local c = PassScrambleRings.Config()
    local ex, ey = x + c.extra_x, y + c.extra_y
    place(r.EXTRA, ex, ey, z, 0)
    PassScrambleRings.PlacePair(place, r.EXTRA_SLOT, ex, ey, z)
    if result ~= nil and result.bubble == r.EXTRA_SLOT then
      PassScrambleRings.PlaceResult(place, ex, ey, z)
    end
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
  for instance = 0, PassScrambleRings.Count(r.PILL) - 1 do
    PassScrambleRings.ApplyPill(instance)
  end
  for instance = 0, PassScrambleRings.Count(r.FACE) - 1 do
    PassScrambleRings.ApplyFace(instance)
  end
  for instance = 0, PassScrambleRings.Count(r.GLYPH) - 1 do
    PassScrambleRings.ApplyGlyph(instance)
  end
  if PassScrambleRings.Count(r.EXTRA) > 0 then
    PassScrambleRings.ApplyExtra()
  end
  if PassScrambleRings.Count(r.RESULT) > 0 then
    PassScrambleRings.ApplyResult()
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

-- The judge's result on the local side's chosen bubble (0 = the receiver's ring, 1 / 2 = the teammates', 3 = the extra
-- ring; result 1 = won, 2 = lost on the values, 3 = read by the defender and the read stood, 4 = read but won on power): the result ring shows it and starts its
-- pulse (the rings' placing carries it).
function PassScrambleRings.Result(bubble, result)
  local r = pass_scramble_rings
  local c = PassScrambleRings.Config()
  local colour = c.result_colours[result]
  if type(bubble) ~= "number" or colour == nil then
    PassScrambleRings.Log("result not understood:", bubble, result)
    return
  end
  r.open.result = {bubble = bubble, colour = colour, start = PassScrambleRings.Now(), scale = nil}
  -- TEMP probe (range labels, 2026-12-15): the label meshes long after the offset animations, once per scramble
  for instance = 0, PassScrambleRings.Count(r.VALUE) - 1 do
    local value = PassScrambleRings.ValueOf(r.open, instance)
    if value ~= nil then
      PassScrambleRings.Probe("value probe at the result: instance", instance, "value", value, "label mesh", PassScrambleRings.LabelShown(instance))
    end
  end
  PassScrambleRings.ApplyResult()
  PassScrambleRings.PlaceAll(r.open)
  PassScrambleRings.Log("result", result, "on bubble", bubble)
  if r.close ~= nil then
    r.close.at = (r.open.result.start or r.close.asked) + c.result_hold_ms
  end
end

-- CloseScrambleMenu while VRFW plays: held until result_hold_s after the judge's result (asked at once when that time
-- has passed), at most result_wait_s when no result comes; the game's own close then runs as it was asked.
function PassScrambleRings.Close(nxt, ...)
  local r = pass_scramble_rings
  local c = PassScrambleRings.Config()
  if r.close ~= nil then
    return
  end
  if not PassScrambleRings.Active() or c.result_hold_ms <= 0 then
    return nxt(...)
  end
  local now = PassScrambleRings.Now()
  if now == nil then
    return nxt(...)
  end
  local result = r.open.result
  local at = (result ~= nil and result.start ~= nil) and result.start + c.result_hold_ms or nil
  if at ~= nil and now >= at then
    return nxt(...)
  end
  r.close = {nxt = nxt, args = table.pack(...), asked = now, at = at}
end

-- The menu's Step: a held close is asked once its time has come (the result held result_hold_s, or no result after
-- result_wait_s).
function PassScrambleRings.Step(nxt, ...)
  local results = table.pack(nxt(...))
  local r = pass_scramble_rings
  local held = r.close
  if held ~= nil then
    local now = PassScrambleRings.Now() or math.huge
    local due = held.at ~= nil and now >= held.at
    local late = held.at == nil and now - held.asked >= PassScrambleRings.Config().result_wait_ms
    if due or late then
      r.close = nil
      if late then
        PassScrambleRings.Log("no result after", now - held.asked, "ms: the screen closes")
      end
      held.nxt(table.unpack(held.args, 1, held.args.n))
    end
  end
  return table.unpack(results, 1, results.n)
end

-- The feed: the judge's result (Result), or the extra ring's press, which ends the rings on the receiver's ring while
-- they still run (the main script's DecideScrambleTarget, the coach AI script's StopScrambleGaugeRing).
function PassScrambleRings.Feed(kind, bubble, result)
  local r = pass_scramble_rings
  local open = r.open
  if not PassScrambleRings.Active() then
    return
  end
  if kind == r.FEED_RESULT then
    PassScrambleRings.Result(bubble, result)
    return
  end
  if kind ~= r.FEED_EXTRA or not open.extra then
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
  r.open, r.asking, r.sides, r.close = nil, true, {right, left}, nil
  if not r.listened then
    r.listened = true
    if #r.missing > 0 then
      PassScrambleRings.Log("not defined in this script:", table.concat(r.missing, ", "), "(their part stays the game's)")
    end
    if not VRFW.menu_event.listen(r.FEED, r.OWNER, PassScrambleRings.Feed) then
      PassScrambleRings.Log("the feed does not reach this menu: the extra ring cannot be pressed")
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
  elseif layer == r.PILL then
    PassScrambleRings.ApplyPill(instance)
  elseif layer == r.FACE then
    PassScrambleRings.ApplyFace(instance)
  elseif layer == r.GLYPH then
    PassScrambleRings.ApplyGlyph(instance)
  elseif layer == r.RESULT then
    PassScrambleRings.ApplyResult()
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
PassScrambleRings.Wrap("CloseScrambleMenu", PassScrambleRings.Close)
PassScrambleRings.Wrap("Step", PassScrambleRings.Step)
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
