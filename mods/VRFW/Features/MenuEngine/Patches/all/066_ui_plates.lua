-- lua_patch.scope: lazy

-- Advanced: List of providers that add badges to a move plate.
if VRFW.ui_plates == nil then
  local U = {
    LOG = 519897777,
    C = {
      EXIST = 262659071, OPEN = 629267548, IS_OPEN = 2640875187, VIS = 711242136, MESH = 3405944500,
      SPRITE = 558735651, NODE_VIS = 2158717427, NODE_POS = 2575768773, NODE_SCALE = 2885415772,
      GET_TRANS = VRFW.commands.GET_NODE_TRANSLATION, SET_TRANS = VRFW.commands.NODE_TRANSLATION, TEXT = 1083631230, TEXT_VIS = 1505208242,
      PRIM_VIS = 1233047821, PRIM_INDEX = 1927054058, PRIM_SET = 3609943765, SCALE = 3778714801, POS = 1389957207,
      FONT = 2333948100, ANIME = 3781155141,
      CHARA = 1131797651, SKILL_INFO = 2580586398, SKILL_POS = 26437624, COMMON_SKILL = 800895612,
      NAME_TEXT = VRFW.commands.SKILL_NAME,
    },
  }
  --- Advanced: Namespace of the UI plate helpers shared by the framework menus.
  VRFW.ui_plates = U
  local card_pages_hidden = false
  --- VRFW.ui_plates.hide_card_pages(): a screen that draws the move card's text itself turns the card's pages of every
  --- mod off on it (the pages, their dots, the card's quote bar).
  function U.hide_card_pages()
    card_pages_hidden = true
  end

  --- VRFW.ui_plates.set_card_pages(shown): a screen that shows some moves' card text itself turns the card's pages off
  --- (shown false) or back on (shown true) before each card fill; read at the fill, the next fill follows it.
  function U.set_card_pages(shown)
    card_pages_hidden = shown ~= true
  end

  --- VRFW.ui_plates.card_pages_shown(): false while the screen has the move card's pages off.
  function U.card_pages_shown()
    return not card_pages_hidden
  end
  local C = U.C

  local logger
  --- Internal: Logs through the ui logger.
  function U.log(...)
    logger = logger or VRFW.logger.new("VRFW.ui")
    logger(...)
  end

  --- Advanced: The layout table `name`; an empty table when it is not declared.
  function U.layout(name)
    local t = type(VRFW.ui_plates_layout) == "table" and VRFW.ui_plates_layout[name] or nil
    return type(t) == "table" and t or {}
  end

  local HR = {
    POS = 1445889390,              -- _icon_position_status_dmy01 (the position badge)
    ROLE = 260772049,
    SUPPORT = 3892654168,          -- _icon_mark_dmy01 (the supporter mark)
    TX_ICON2 = 2058213660,         -- #/menu/200_icon/15_icon_common2/<LG>/icon_common2.g4tx
    SLOT_POS = 255392163,          -- icon_position_status_dmy01 (the badge's texture slot)
    FRAME = 2273809808,            -- _seasonal_frame01
    LV_NUM = 3434305008,           -- num_status_lv01
    -- the "Lv." label, its lock and the digits' node; the rarity banner's node and mesh
    LV_PARTS = {MESH = 1034363700 --[[_gtxt_status_lv01]], LOCK = 4071435007 --[[_icon_lock_lv01]],
      NODE = 2976428572 --[[_num_status_lv01]]},
    RARITY = {NODE = 1457835367 --[[_pos_rarity01]], MESH = 1052197874 --[[_player_rarity01]]},
    PORTRAIT = 2531809341,         -- _icon_chr_status01 (the portrait icon)
    -- the band strip (a soccer11_04 plate showing only its two band sprites and / or its description box)
    BAND = {VRFW.name_ids._status_chr_base_s01, VRFW.name_ids._status_chr_base_s02},
    LOCS = {VRFW.name_ids._pos_lv01, VRFW.name_ids._pos_rarity01, VRFW.name_ids._pos_basara_offset01, VRFW.name_ids._pos_title01, 16246407, VRFW.name_ids._pos_name01},
    -- _pos_basara_offset01, _pos_title01, _pos_back01, _pos_name01
    MESHES = {VRFW.name_ids._icon_chr_status_base01, VRFW.name_ids._icon_chr_status_dmy01, VRFW.name_ids._icon_lock_status01, VRFW.name_ids._icon_build_dmy01, VRFW.name_ids._icon_position_status_dmy01, VRFW.name_ids._icon_type_base01, VRFW.name_ids._icon_type_status_dmy01, VRFW.name_ids._icon_body_dmy01,
      VRFW.name_ids._icon_mark_dmy01, VRFW.name_ids._seasonal_frame01, VRFW.name_ids._status_name_base01},
    -- seasonal frame, nickname box
    TEXTS = {VRFW.name_ids._text_name01, VRFW.name_ids._text_name02, VRFW.name_ids._text_grade01, VRFW.name_ids._text_title01},
    NUMS = {VRFW.name_ids.num_status_lv01, 2189811683, 1894841872, VRFW.name_ids.num_status_lv01_basara, 1372193137, 3589359157},   -- its 6 number settings
    OFF = {VRFW.name_ids._icon_chr_status_dmy01, VRFW.name_ids._icon_chr_status_base01, VRFW.name_ids._icon_mark_dmy01},                     -- portrait icon / base, mark: off screen
    EXPLAIN_POS = 3145402165,      -- _pos_explain01
    EXPLAIN_TEXT = 499981750,      -- _text_explain01
    -- the archetype box (a btl06_13 gauge frame copy)
    TX_BTL0613 = 1191797350, SP_FRAME = 538967808,
    BOX_HIDE = {VRFW.name_ids._gtxt_stamina01, VRFW.name_ids._hp_empty01, VRFW.name_ids._hp_bar02},
    posvis = {},                   -- "layer:inst" -> last visibility of the position badge
    rolevis = {},
    moved = {},
    home = {},                     -- "layer:inst" -> {x, y, z} layout translation of the glyph
  }
  --- Advanced: Header row plate helper: draws the header row of a plate list.
  U.header_row = HR

  --- The state key of (layer, inst).
  function HR.key(layer, inst)
    return tostring(layer) .. ":" .. tostring(inst or 0)
  end

  --- a mesh-visibility call on a row (a menu-command filter forwards them).
  function HR.track(layer, mesh, on, inst)
    if mesh == HR.ROLE then
      HR.rolevis[HR.key(layer, inst)] = on == true
    elseif mesh == HR.POS then
      HR.posvis[HR.key(layer, inst)] = on == true
    end
  end

  HR.POS_TYPE_ICON = {[1] = 0, [2] = 3, [3] = 2, [4] = 1}
  C.CHARA_INFO = 4060384944

  --- The position-type icon of a player param; nil when unknown.
  function HR.param_type(param)
    if type(param) ~= "number" or param == 0 then
      return nil
    end
    local okc, ok, t = pcall(funcLuaCommand, C.CHARA_INFO, param, 11)
    if not okc or ok == false or type(t) ~= "number" then
      return nil
    end
    return HR.POS_TYPE_ICON[t]
  end

  --- The natural position type of a handle: t, or nil, true for staff (a badge the game counts, or a staff card's data
  --- off a starter place: VRFW.card_style.header_staff_role) or no type yet.
  function HR.natural_type(hdl)
    if type(hdl) ~= "number" or hdl == 0 then
      return nil
    end
    local ok9, t9 = pcall(funcLuaCommand, C.CHARA, hdl, 9)
    if ok9 and type(t9) == "number" and (t9 < 0 or t9 > 3) then
      return nil, true
    end
    if VRFW.card_style.header_staff_role(hdl) ~= nil then
      return nil, true
    end
    local okp, param = pcall(funcLuaCommand, C.CHARA, hdl, 4)
    local t = okp and HR.param_type(param) or nil
    if t ~= nil then
      return t
    end
    if ok9 and type(t9) == "number" then
      return t9
    end
    return nil
  end

  --- Whether the handle plays in its natural position; nil when unknown, otherwise false, icon or true.
  function HR.natural(hdl)
    if type(GetSoccerCharaPositionIconByPosIconType) ~= "function" then
      return nil
    end
    local t, staff = HR.natural_type(hdl)
    if staff then
      return true
    end
    if t == nil then
      return nil
    end
    local oki, icon = pcall(GetSoccerCharaPositionIconByPosIconType, t)
    if oki and type(icon) == "number" and icon ~= 0 then
      return false, icon
    end
    return nil
  end

  --- Sets the row's badge to `icon`; answers the command's result, false for no icon.
  function HR.badge(layer, inst, icon)
    if icon == nil then
      return false
    end
    return VRFW.host.menu_command(C.SPRITE, layer, HR.TX_ICON2, icon, HR.SLOT_POS, 0, inst or 0)
  end

  --- Fills a row after the retail fill; answers staff, icon.
  function HR.after_fill(layer, inst, hdl, o)
    o = o or {}
    inst = inst or 0
    local staff, icon = o.staff, o.icon
    if o.staff == nil and o.known ~= true then          -- o.known: staff / icon given (nil = unknown character)
      staff, icon = HR.natural(hdl)
    end
    local k = HR.key(layer, inst)
    if o.natural ~= false and staff == false and icon ~= nil and HR.posvis[k] ~= false then
      HR.badge(layer, inst, icon)
    end
    if o.role == false then
      return staff, icon
    end
    HR.moved[k] = false
    VRFW.host.menu_command(C.MESH, layer, HR.SUPPORT, false, inst)
    local home = HR.home[k]
    if home == nil then
      local x, y, z = VRFW.host.menu_command(C.GET_TRANS, layer, inst, HR.ROLE)
      if type(x) ~= "number" or type(y) ~= "number" then
        return staff, icon
      end
      home = {x, y, z or 0}
      HR.home[k] = home
    end
    local L = U.layout("header_row")
    local pw, ph = (L.pos_badge or {68, 46})[1], (L.pos_badge or {68, 46})[2]
    local rw = L.role_glyph or 40
    if HR.posvis[k] == false and staff == false and icon ~= nil then
      HR.badge(layer, inst, icon)
      VRFW.host.menu_command(C.MESH, layer, HR.POS, true, inst)
      VRFW.host.menu_command(C.SET_TRANS, layer, inst, HR.ROLE, home[1], home[2], home[3])
    elseif HR.posvis[k] == false and staff == true then
      HR.moved[k] = true
      local x, y, z = VRFW.host.menu_command(C.GET_TRANS, layer, inst, HR.POS)
      if type(x) == "number" and type(y) == "number" then
        VRFW.host.menu_command(C.SET_TRANS, layer, inst, HR.ROLE, x + (pw - rw) / 2, y - (ph - rw) / 2, z or home[3])
      end
    else
      VRFW.host.menu_command(C.SET_TRANS, layer, inst, HR.ROLE, home[1], home[2], home[3])
    end
    return staff, icon
  end

  --- False when the archetype box of a row is hidden.
  function HR.arch_box_shown(layer, inst)
    local k = HR.key(layer, inst)
    if HR.moved[k] == true then
      return false
    end
    return HR.rolevis[k] ~= false
  end

  --- a dual archetype: the pair command `cmd` (the caller's own command) answers got, _, a, b.
  function HR.dual(hdl, cmd)
    if hdl == nil or cmd == nil then
      return false
    end
    local ok, got, _, a, b = pcall(funcLuaCommand, cmd, hdl)
    return ok and got == true and type(a) == "number" and type(b) == "number" and a >= 0 and a <= 5 and b >= 0
      and b <= 5 and a ~= b
  end

  --- Shows or hides a row's archetype box; answers true when shown.
  function HR.arch_box(tag, layer, inst, hdl, st, o)
    o = o or {}
    if HR.arch_box_shown(layer, inst) == false then
      VRFW.host.menu_command(C.VIS, tag, 0, false)
      return false
    end
    local dual = HR.dual(hdl, o.dual_cmd)
    if st.dual ~= dual then
      st.dual = dual
      local L = U.layout("header_row").arch_box or {}
      local b = (dual and L.box_dual or L.box) or {1042, 175, 81, 40}
      local g = L.gauge or {94, 816, 476, 44}
      VRFW.host.menu_command(C.SPRITE, tag, o.atlas or HR.TX_BTL0613, dual and o.sprite_dual or o.sprite, HR.SP_FRAME, 0, 0)
      local sx, sy = b[3] / g[3], b[4] / g[4]
      VRFW.host.menu_command(C.SCALE, tag, sx, sy, 1, 0)
      VRFW.host.menu_command(C.POS, tag, b[1] - g[1] * sx, -b[2] + g[2] * sy, 0, 0)
    end
    VRFW.host.menu_command(C.VIS, tag, 0, true)
    return true
  end

  --- The box layer's own setup (once per open): only the frame mesh, the box sprite.
  function HR.arch_box_setup(tag, o)
    for _, m in ipairs(HR.BOX_HIDE) do
      VRFW.host.menu_command(C.MESH, tag, m, false, 0)
    end
    VRFW.host.menu_command(C.SPRITE, tag, (o or {}).atlas or HR.TX_BTL0613, (o or {}).sprite, HR.SP_FRAME, 0, 0)
  end

  --- a status plate stripped to keep.band (its two band sprites) / keep.explain (the description box and text).
  function HR.band(layer, inst, keep)
    inst, keep = inst or 0, keep or {}
    for _, n in ipairs(HR.LOCS) do
      VRFW.host.menu_command(C.NODE_VIS, layer, n, false, inst)
    end
    for _, m in ipairs(HR.MESHES) do
      VRFW.host.menu_command(C.MESH, layer, m, false, inst)
    end
    for _, t in ipairs(HR.TEXTS) do
      VRFW.host.menu_command(C.TEXT, layer, t, "", inst)
      VRFW.host.menu_command(C.TEXT_VIS, layer, t, false, inst)
      VRFW.host.menu_command(C.NODE_VIS, layer, t, false, inst)
    end
    for _, n in ipairs(HR.NUMS) do
      VRFW.host.menu_command(C.PRIM_VIS, layer, inst, n, false)
    end
    for _, n in ipairs(HR.OFF) do
      VRFW.host.menu_command(C.NODE_POS, layer, inst, n, 0, -5000)
    end
    for _, m in ipairs(HR.BAND) do
      VRFW.host.menu_command(C.MESH, layer, m, keep.band == true, inst)
    end
    VRFW.host.menu_command(C.NODE_VIS, layer, HR.EXPLAIN_POS, keep.explain == true, inst)
    if keep.explain ~= true then
      VRFW.host.menu_command(C.TEXT, layer, HR.EXPLAIN_TEXT, "", inst)
      VRFW.host.menu_command(C.NODE_VIS, layer, HR.EXPLAIN_TEXT, false, inst)
    end
    VRFW.host.menu_command(C.TEXT_VIS, layer, HR.EXPLAIN_TEXT, keep.explain == true, inst)
  end

  HR.TITLE_REQUEST = 2881088748          -- the plate's request of its rarity title sprite
  -- The title request's arguments: its rarity (the sprite is rarity + 1), «show once loaded», «hide while it redraws».
  HR.TITLE_ARGUMENT = {rarity = 5, show_when_loaded = 6, hide_on_redraw = 7}
  --- Runs fill(...) under pcall with the title commands suppressed; answers pcall's results.
  --- The filter is a recorded wrapper (VRFW.host.with_function), so a command hook installed inside fill sits over it
  --- without stacking, and the global is always restored.
  function HR.without_title(fill, ...)
    local function filter(original)
      return function(id, ...)
        if id == HR.TITLE_REQUEST and select(3, ...) == HR.RARITY.MESH then
          local args = {n = select("#", ...), ...}
          local A = HR.TITLE_ARGUMENT
          if args.n < A.hide_on_redraw then
            args.n = A.hide_on_redraw
          end
          if args[A.hide_on_redraw] == nil then
            args[A.hide_on_redraw] = true
          end
          args[A.show_when_loaded] = false
          return original(id, table.unpack(args, 1, args.n))
        end
        if select(3, ...) == true and ((id == C.MESH and select(2, ...) == HR.RARITY.MESH)
            or (id == C.NODE_VIS and select(2, ...) == HR.RARITY.NODE)) then
          return nil
        end
        return original(id, ...)
      end
    end
    return pcall(VRFW.host.with_function, "funcLuaMenuCommand", filter, fill, ...)
  end

  --- Fills a status band; answers true, or false when it could not.
  function HR.band_fill(band, inst, hdl, o)
    o = o or {}
    inst = inst or 0
    if hdl == nil or type(UpdateCharaStatusPlateInfoByCharaStHdl) ~= "function" then
      return false
    end
    HR.without_title(UpdateCharaStatusPlateInfoByCharaStHdl, band, inst, hdl)
    local colour = o.colour or rawget(_ENV, "EVT_PC_ColorStatusPlate")
    if type(colour) == "function" then
      pcall(colour, band, inst, hdl)
    end
    HR.band(band, inst, {band = true})
    return true
  end

  -- a row at scale s with its top-left at screen (x, y) (defaults: its layout place at scale 1)
  local function RowAt(s, x, y)
    local L = U.layout("header_row")
    local o = L.row_origin or {957, 163}
    s = s or 1
    x, y = x or o[1], y or o[2]
    return s, x - o[1] * s, y - o[2] * s, x, y
  end

  --- Places a row by scale and position.
  function HR.place(layer, inst, s, x, y)
    local k, dx, dy = RowAt(s, x, y)
    VRFW.host.menu_command(C.SCALE, layer, k, k, 1, inst or 0)
    VRFW.host.menu_command(C.POS, layer, dx, -dy, 0, inst or 0)
  end

  --- Places a band under its row.
  function HR.place_band(band, inst, s, x, y)
    local k, dx, _, _, ry = RowAt(s, x, y)
    local B = U.layout("header_row").band or {}
    local sx, sy = B.sx or 1, B.sy or 1 / 3
    VRFW.host.menu_command(C.SCALE, band, k * sx, k * sy, 1, inst or 0)
    VRFW.host.menu_command(C.POS, band, dx + (B.dx or 46) * k, -(ry - (B.y0 or 164) * sy * k), 0, inst or 0)
  end

  --- a named placement of [header_row.variants.<name>]: s, x, y.
  function HR.variant(name)
    local v = (U.layout("header_row").variants or {})[name] or {}
    return v.s, v.x, v.y
  end

  --- Shows the level digits of a row; answers true, or false without a level.
  function HR.level(layer, inst, level)
    if type(level) ~= "number" or level <= 0 then
      return false
    end
    local prim = VRFW.host.menu_command(C.PRIM_INDEX, layer, inst or 0, HR.LV_NUM)
    if type(prim) == "number" then
      VRFW.host.menu_command(C.PRIM_SET, layer, inst or 0, prim, math.floor(level))
      VRFW.host.menu_command(C.PRIM_VIS, layer, inst or 0, HR.LV_NUM, true)
      VRFW.host.menu_command(C.NODE_VIS, layer, HR.LV_PARTS.NODE, true, inst or 0)
      VRFW.host.menu_command(C.MESH, layer, HR.LV_PARTS.MESH, true, inst or 0)
      VRFW.host.menu_command(C.MESH, layer, HR.LV_PARTS.LOCK, false, inst or 0)
      return true
    end
    return false
  end

  --- a row without a level: the "Lv." label, its lock and the digits off.
  function HR.level_off(layer, inst)
    VRFW.host.menu_command(C.MESH, layer, HR.LV_PARTS.MESH, false, inst or 0)
    VRFW.host.menu_command(C.MESH, layer, HR.LV_PARTS.LOCK, false, inst or 0)
    VRFW.host.menu_command(C.NODE_VIS, layer, HR.LV_PARTS.NODE, false, inst or 0)
    VRFW.host.menu_command(C.PRIM_VIS, layer, inst or 0, HR.LV_NUM, false)
  end

  --- a plate without its rarity banner: the banner's node and mesh off (the node holds only the banner).
  function HR.rarity_off(layer, inst)
    VRFW.host.menu_command(C.NODE_VIS, layer, HR.RARITY.NODE, false, inst or 0)
    VRFW.host.menu_command(C.MESH, layer, HR.RARITY.MESH, false, inst or 0)
  end

  HR.LEVEL_GROUP = 44923504        -- _pos_lv01
  HR.EXP_GROUP = 1469422130        -- _pos_exp01
  --- Hides a row's rarity, level and level group.
  function HR.bare(layer, inst)
    HR.rarity_off(layer, inst)
    HR.level_off(layer, inst)
    VRFW.host.menu_command(C.NODE_VIS, layer, HR.LEVEL_GROUP, false, inst or 0)
    VRFW.host.menu_command(C.NODE_VIS, layer, HR.EXP_GROUP, false, inst or 0)
  end

  HR.noTitle = {}
  --- False when the handle's title is hidden, true otherwise.
  function HR.shows_title(hdl)
    if hdl ~= nil and HR.noTitle[hdl] then
      return false
    end
    return true
  end

  --- Moves a row's portrait out of the way.
  function HR.portrait_off(layer, inst)
    VRFW.host.menu_command(C.NODE_POS, layer, inst or 0, HR.PORTRAIT, 0, -5000)
  end

  local MP = {
    TX09 = 868271091,              -- #/menu/00_soccer/soccer11/soccer11_09/<LG>/soccer11_09.g4tx
    GREY = 3456853121,             -- cmd_base_sp06 (the neutral plate)
    SP1 = 1349513506,
    AT = 2395587060, DF = 2796898008,   -- gtxt_cmd_at01 / gtxt_cmd_df01
    FOCUS = 148027488,             -- _sp_list_focus01 (the plate's own focus frame)
    ROUND_FRAME = 1963548556,      -- sp_list_focus01: the focus frame round the full plate's circle
    ARMED = 1206374040,            -- _gtxt_cmd_armed01
    AT_DMY = 365666709,
    kept = {},
    PAINT_ID = "VRFW.ui_plates.move_plate",   -- the plate's paint on its instance (VRFW.paint)
    IS_MESH_VIS = 2277921386,      -- CMND_IS_MESH_VISIBLE (layer, mesh, inst)
    SUB = 559600405,
    POS_BASE1 = 1517329426, POS_BASE2 = 3279539624,   -- _pos_base01 / _pos_base02 (plate / blank plate)
    POS_AT = 4081284803, POS_LOCK = 2244819350,       -- _pos_at01 / _pos_lock01
    PRIM_AT = 2467766246, PRIM_LOCK = 2330185550,
    TEXT = 3359986143,             -- _text_sp01
    FONT_DEFAULT = 368140940,
    AREA = 2164615260,             -- _icon_sp_area_dmy01 (the category icon)
    ICONS = {VRFW.name_ids._icon_sp_area_dmy01, VRFW.name_ids._icon_sp_sub_dmy01, VRFW.name_ids._gtxt_cmd_armed01},      -- category icon, sub icon, armed badge
    LOCK_ANIME = 908051707, ANIME_SET = 753088835,
    SLOT_ARG = 1803124851,         -- SetSkillItemLayerName's 4th argument (every caller's)
    -- The meshes a lock badge hides: the plate, category icon, sub icon, armed badge and focus frame.
    BADGE_HIDDEN = {VRFW.name_ids._cmd_base_sp01, VRFW.name_ids._icon_sp_area_dmy01, VRFW.name_ids._icon_sp_sub_dmy01, VRFW.name_ids._gtxt_cmd_armed01, VRFW.name_ids._sp_list_focus01},
  }
  --- Advanced: Move plate helper: draws a move's plate and its badges.
  U.move_plate = MP
  --- List of providers that add badges to a move plate.
  VRFW.move_badge_providers = VRFW.move_badge_providers or {}

  --- The move's place in the chara's match list (0..5), nil = not in it.
  function MP.position(chara, move)
    if chara == nil or chara == 0 or move == nil or move == 0 then
      return nil
    end
    local ok, pos = pcall(funcLuaCommand, C.SKILL_POS, chara, move)
    if not ok or type(pos) ~= "number" or pos < 0 or pos >= 6 then
      return nil
    end
    return pos
  end

  --- Pcall(f, ...) with the retail evolution lookup answering, for (chara, inst), the grade at the move's OWN place.
  function MP.graded(chara, move, inst, f, ...)
    if type(GetSkillEvoLevelByCharaStHdl) ~= "function" or move == nil or move == 0 then
      return pcall(f, ...)
    end
    local pos = MP.position(chara, move)
    MP.graded_seen = {pos = pos}
    local function own_place(prev)
      return function(h, p)
        if h == chara and p == inst then
          if pos == nil then
            return 0
          end
          local g = prev(h, pos)
          MP.graded_seen.rank = g
          return g
        end
        return prev(h, p)
      end
    end
    return pcall(VRFW.host.with_function, "GetSkillEvoLevelByCharaStHdl", own_place, f, ...)
  end

  --- Pcall(f, ...) with the retail evolution lookup answering `grade` for (chara, inst): a plate drawn at a chosen grade.
  function MP.at_grade(chara, inst, grade, f, ...)
    local function chosen_grade(prev)
      return function(h, p)
        if h == chara and p == inst then
          return grade
        end
        return prev(h, p)
      end
    end
    return pcall(VRFW.host.with_function, "GetSkillEvoLevelByCharaStHdl", chosen_grade, f, ...)
  end

  -- point the retail row fill at (row, page, ai) through o.set (default VRFW.skill_item_layer.set: not recorded as the
  -- screen's setting)
  local function Point(o, row)
    local set = o.set or VRFW.skill_item_layer.set
    local a = o.point                                   -- the screen's own 4th / 5th arguments (a recorded setting)
    set(row, o.page or 0, o.page_inst or 0, a and a[4] or MP.SLOT_ARG, a and a[5] or 0, o.blank or 0, o.ai or 0)
  end

  -- leave the screen's setting as the fill found it: o.restore when the caller names one, else the screen's own last
  -- SetSkillItemLayerName call (VRFW.skill_item_layer, recorded in 066_ui_plates_fills.lua)
  local function Restore(o)
    local set = o.set or VRFW.skill_item_layer.set
    local r = o.restore or VRFW.skill_item_layer.screen()
    set(table.unpack(r, 1, r.n or 7))
  end

  --- True when instance `inst` of `row` keeps what is drawn on it: its setup ran since it opened (VRFW.paint.ready).
  function MP.ready(row, inst)
    return VRFW.paint.ready(row, inst)
  end

  -- Opens the instance when it is not open yet (o.open: the screen's own way to open it).
  local function Open(o, row, inst)
    if type(o.open) == "function" then
      o.open(row, inst)
    elseif funcLuaMenuCommand(C.IS_OPEN, row, inst) ~= true then
      funcLuaMenuCommand(C.OPEN, row, inst)
    end
  end

  -- Paints plate (row, inst) with draw(row, inst, chara, move, o) through VRFW.paint: now when the instance is ready,
  -- else at its setup, and again after every later setup; answers draw's answer, or true while it waits for the setup.
  local function Paint(draw, row, inst, chara, move, o)
    local answer = {true}
    VRFW.paint.on(row, inst, MP.PAINT_ID, function(layer, instance)
      answer = {draw(layer, instance, chara, move, o)}
    end)
    return table.unpack(answer)
  end

  --- Puts the kept parts of plate `e` back: the armed logo, no AT placeholder, the sub badge and, on a Row, the category
  --- icon (an empty row's also hidden by node). Run on the events that reset them, never per frame: the end of every
  --- fill and Row (its paint, which also runs at every setup), and every retail fill of a move row (SetupCharaSkillItem,
  --- SetupPersonalPlateCharaSkillItem: the badge pass, the armed logo and the plate base node, which shows its whole
  --- subtree again). Retail sets these meshes only in those fills, and a layer's visibility leaves them as they are.
  function MP.apply(e)
    funcLuaMenuCommand(C.MESH, e.row, MP.ARMED, e.badge_spot ~= false and e.armed == true, e.inst)
    funcLuaMenuCommand(C.MESH, e.row, MP.AT_DMY, false, e.inst)
    funcLuaMenuCommand(C.MESH, e.row, MP.SUB, e.sub == true, e.inst)
    if e.area ~= nil then
      funcLuaMenuCommand(C.MESH, e.row, MP.AREA, e.area, e.inst)
    end
    if e.area == false then
      funcLuaMenuCommand(C.NODE_VIS, e.row, MP.AREA, false, e.inst)
    end
  end

  --- Puts back the kept parts of every open kept plate of instance `inst` after a retail fill of that instance (the
  --- retail fill names no layer: it draws on the move row layer the screen set), and drops the closed ones.
  function MP.apply_instance(inst)
    for k, e in pairs(MP.kept) do
      if e.inst == inst then
        if funcLuaMenuCommand(C.IS_OPEN, e.row, e.inst) == true then
          MP.apply(e)
        else
          MP.kept[k] = nil
        end
      end
    end
  end

  --- Internal: called right after a retail fill of a move row (066_ui_plates_fills.lua wraps them): the kept plates of
  --- the filled instance get their parts back. This library's own fills put them back themselves (MP.filling).
  function MP.after_retail_fill(inst)
    if MP.filling ~= true and type(inst) == "number" then
      pcall(MP.apply_instance, inst)
    end
  end

  --- True when the move is armed.
  function MP.armed(move)
    if move == nil or move == 0 then
      return false
    end
    return tonumber(MP.details(move, 9)) == 8 and tonumber(MP.details(move, 13)) == 1
  end

  --- Fills a move plate; answers true, or false, why. o.grade = false draws no grade, a number that grade, nil the
  --- grade at the move's own place in the chara's list; o.power = the power shown (a plate without a player). The fill
  --- points the screen's SetSkillItemLayerName at the plate and then puts the screen's own setting back (its last call,
  --- VRFW.skill_item_layer; o.restore = other arguments to leave instead).
  function MP.fill(row, inst, chara, move, o)
    o = o or {}
    inst = inst or 0
    if type(SetupCharaSkillItem) ~= "function" or funcLuaMenuCommand(C.EXIST, row) ~= true then
      return false, "no row"
    end
    Open(o, row, inst)
    return Paint(MP.draw_fill, row, inst, chara, move, o)
  end

  --- Internal: draws the move plate of a ready instance (the paint of MP.fill, and the plate part of MP.row's paint).
  function MP.draw_fill(row, inst, chara, move, o)
    local key = tostring(row) .. ":" .. tostring(inst)
    Point(o, row)
    local ok, err
    MP.graded_seen = nil
    -- This library's own retail fill: its parts are put back at the end of this fill (MP.apply), not by the wrap.
    MP.filling = true
    if o.grade == false then
      ok, err = pcall(SetupCharaSkillItem, chara, move or 0, inst, false)
    elseif type(o.grade) == "number" then
      ok, err = MP.at_grade(chara, inst, o.grade, SetupCharaSkillItem, chara, move or 0, inst, false)
    else
      ok, err = MP.graded(chara, move, inst, SetupCharaSkillItem, chara, move or 0, inst, false)
    end
    MP.filling = false
    Restore(o)
    if not ok then
      funcLuaMenuCommand(C.VIS, row, inst, false)
      return false, err
    end
    -- The plate base node shows its whole subtree again, so it is set before the parts below (lock, badges, dummies).
    if o.full_base == true then
      funcLuaMenuCommand(C.NODE_VIS, row, MP.POS_BASE1, true, inst)
      funcLuaMenuCommand(C.NODE_VIS, row, MP.POS_BASE2, false, inst)
    end
    if o.focus ~= true then
      funcLuaMenuCommand(C.MESH, row, MP.FOCUS, false, inst)
    end
    -- o.power: the power the plate shows (the retail fill draws none without a player, chara 0)
    if type(o.power) == "number" then
      local prim = funcLuaMenuCommand(C.PRIM_INDEX, row, inst, MP.PRIM_AT)
      funcLuaMenuCommand(C.PRIM_SET, row, inst, prim, o.power)
      funcLuaMenuCommand(C.NODE_VIS, row, MP.POS_AT, true, inst)
      funcLuaMenuCommand(C.PRIM_VIS, row, inst, MP.PRIM_AT, true)
    end
    local armed = o.armed
    if armed == nil then
      armed = MP.armed(move)
    end
    -- The lock of a locked or fixed row sits on the AT spot that the armed badge shares, so that row shows no badge there.
    local badge_spot = o.locked ~= true and o.fixed ~= true
    funcLuaMenuCommand(C.MESH, row, MP.ARMED, badge_spot and armed == true, inst)
    funcLuaMenuCommand(C.MESH, row, MP.AT_DMY, false, inst)
    -- The lock and its learn level follow the caller's rule only: a learned move never keeps the retail fill's lock.
    MP.lock(row, inst, o.locked == true or o.fixed == true, o.locked == true and o.need or 0)
    local sub = move ~= nil and move ~= 0 and funcLuaMenuCommand(MP.IS_MESH_VIS, row, MP.SUB, inst) == true
    if move ~= nil and move ~= 0 then
      local asked = false
      for _, p in ipairs(VRFW.move_badge_providers) do
        if type(p.has_badge) == "function" then
          if not asked then
            asked, sub = true, false
          end
          sub = sub or p.has_badge(move, chara) == true
        end
      end
    end
    MP.kept[key] = {row = row, inst = inst, move = move, armed = armed == true, sub = sub, badge_spot = badge_spot}
    MP.apply(MP.kept[key])
    if o.log == true then
      U.log("move plate fill", row, inst, string.format("%08X", VRFW.ids.unsigned(move)), "armed", tostring(armed == true),
        "badge", tostring(sub))
      -- Diagnostics: the list position and saved rank the fill's grade lookup answered (nil = never asked).
      local seen = MP.graded_seen or {}
      U.log(string.format("move plate grade %d:%d chara %08X move %08X pos %s rank %s", VRFW.ids.unsigned(row), inst,
        VRFW.ids.unsigned(chara), VRFW.ids.unsigned(move), tostring(seen.pos), tostring(seen.rank)))
    end
    if o.show ~= false then
      funcLuaMenuCommand(C.VIS, row, inst, true)
      -- The badge slots the fill claimed while the row was hidden show with it.
      VRFW.move_badges.sync_row(row, inst)
    end
    return true
  end

  --- a list row's move plate: MP.fill (shown by the caller) plus the row states; answers true, or false, why.
  --- o.blank = true: an empty row shows the game's blank slot plate.
  --- o.empty_plate = {atlas, sprite}: an empty row (and the neutral plate under every fill) draws that sprite of the
  --- row's slot instead of the retail flat grey (MP.GREY), e.g. a mod's grey copy of a patterned move card.
  function MP.row(row, inst, chara, move, o)
    o = o or {}
    move = move or 0
    if type(SetupCharaSkillItem) ~= "function" or funcLuaMenuCommand(C.EXIST, row) ~= true then
      return false, "no row"
    end
    Open(o, row, inst)
    return Paint(MP.draw_row, row, inst, chara, move, o)
  end

  --- Internal: draws the list row plate of a ready instance (the paint of MP.row).
  function MP.draw_row(row, inst, chara, move, o)
    -- the neutral plate first: the retail fill only sets an element plate for a move with an element
    local neutral = o.empty_plate or {MP.TX09, MP.GREY}
    funcLuaMenuCommand(C.SPRITE, row, neutral[1], neutral[2], MP.SP1, 0, inst)
    local f = {}
    for k, v in pairs(o) do
      f[k] = v
    end
    f.show = false
    -- o.blank: an empty row keeps the retail fill's blank plate (_pos_base02), the game's own empty slot, instead of
    -- the move plate with no move on it
    f.full_base = not (o.blank == true and move == 0)
    local ok, err = MP.draw_fill(row, inst, chara, move, f)
    if not ok then
      return false, err
    end
    local empty = move == 0
    if empty then
      funcLuaMenuCommand(C.SPRITE, row, neutral[1], neutral[2], MP.SP1, 0, inst)
    elseif o.locked then
      funcLuaMenuCommand(C.SPRITE, row, MP.TX09, MP.GREY, MP.SP1, 0, inst)
    end
    -- The category icon is kept with the other badge meshes: an instance's first draw puts the layout's dummy quads
    -- back, and on an empty row the category quad has no sprite (the white square).
    local kept = MP.kept[tostring(row) .. ":" .. tostring(inst)]
    if kept ~= nil then
      kept.area = not empty
    end
    if empty then
      for _, m in ipairs(MP.ICONS) do
        funcLuaMenuCommand(C.MESH, row, m, false, inst)
      end
      -- The category quad is also hidden by node, as the retail fill hides an empty slot's parts: a later draw of the
      -- plate base can show its sprite-less mesh again (the white square).
      funcLuaMenuCommand(C.NODE_VIS, row, MP.AREA, false, inst)
      if kept ~= nil then
        kept.sub = false
      end
      funcLuaMenuCommand(C.TEXT, row, MP.TEXT, o.empty_text or "---", inst)
      funcLuaMenuCommand(C.FONT, row, inst, MP.TEXT, MP.FONT_DEFAULT)
      funcLuaMenuCommand(C.NODE_VIS, row, MP.POS_AT, false, inst)
      funcLuaMenuCommand(C.PRIM_VIS, row, inst, MP.PRIM_AT, false)
      -- The game gives an empty row the plain frame of its blank plate; the full plate shows the circle on its left.
      if f.full_base and VRFW.move_frame ~= nil then
        VRFW.move_frame.set_cap(row, inst, MP.ROUND_FRAME)
      end
    else
      funcLuaMenuCommand(C.NODE_VIS, row, MP.AREA, true, inst)
      funcLuaMenuCommand(C.MESH, row, MP.AREA, true, inst)
      local name = o.name or MP.name(move)
      if o.locked then
        funcLuaMenuCommand(C.TEXT, row, MP.TEXT, (o.lock_color or "") .. name .. (o.lock_color and "[C]" or ""), inst)
      elseif o.suffix ~= nil then
        funcLuaMenuCommand(C.TEXT, row, MP.TEXT, name .. o.suffix, inst)
      end
    end
    funcLuaMenuCommand(C.MESH, row, MP.FOCUS, false, inst)
    if kept ~= nil then
      MP.apply(kept)
    end
    return true
  end

  --- Shows or hides the lock part of plate (row, inst), with learn level `level` drawn inside the lock when above 0.
  function MP.lock(row, inst, lock, level)
    local lv = lock and (tonumber(level) or 0) or 0
    if lock then
      funcLuaMenuCommand(C.ANIME, row, inst, MP.LOCK_ANIME, 0, MP.ANIME_SET)
      funcLuaMenuCommand(C.NODE_VIS, row, MP.POS_AT, false, inst)
      funcLuaMenuCommand(C.PRIM_VIS, row, inst, MP.PRIM_AT, false)
    end
    funcLuaMenuCommand(C.NODE_VIS, row, MP.POS_LOCK, lock, inst)
    if lv > 0 then
      local idx = funcLuaMenuCommand(C.PRIM_INDEX, row, inst, MP.PRIM_LOCK)
      if type(idx) == "number" and idx >= 0 then
        funcLuaMenuCommand(C.PRIM_SET, row, inst, idx, lv)
      end
    end
    funcLuaMenuCommand(C.PRIM_VIS, row, inst, MP.PRIM_LOCK, lock and lv > 0)
  end

  -- The meshes a dimmed plate shades: its base, category icon and sub icon.
  MP.DIM_MESHES = {VRFW.name_ids._cmd_base_sp01, MP.AREA, MP.SUB}

  --- Draws plate (row, inst) with the disabled look (`on` true: its base and icons shaded, its name dimmed;
  --- VRFW.disabled_rows) or as drawn (`on` false): a move that may not be picked. Call only from OnInit, Step or another callback.
  function MP.dim(row, inst, on)
    for _, mesh in ipairs(MP.DIM_MESHES) do
      VRFW.disabled_rows.dim_mesh(row, inst, mesh, on)
    end
    VRFW.disabled_rows.dim_text(row, inst, MP.TEXT, on)
  end

  --- Shows plate (row, inst) as its lock part alone at node position (x, y) with `level` inside; answers true, or false, why.
  function MP.lock_badge(row, inst, level, x, y)
    if funcLuaMenuCommand(C.EXIST, row) ~= true then
      return false, "no row"
    end
    MP.kept[tostring(row) .. ":" .. tostring(inst)] = nil   -- no move on it: no badge mesh is kept any more
    return Paint(function(layer, instance) return MP.draw_lock_badge(layer, instance, level, x, y) end, row, inst)
  end

  --- Internal: draws the lock badge plate of a ready instance (the paint of MP.lock_badge).
  function MP.draw_lock_badge(row, inst, level, x, y)
    funcLuaMenuCommand(C.NODE_VIS, row, MP.POS_BASE1, true, inst)
    funcLuaMenuCommand(C.NODE_VIS, row, MP.POS_BASE2, false, inst)
    MP.lock(row, inst, true, level)
    for _, mesh in ipairs(MP.BADGE_HIDDEN) do
      funcLuaMenuCommand(C.MESH, row, mesh, false, inst)
    end
    funcLuaMenuCommand(C.TEXT, row, MP.TEXT, "", inst)
    funcLuaMenuCommand(C.NODE_POS, row, inst, MP.POS_LOCK, 0, x)
    funcLuaMenuCommand(C.NODE_POS, row, inst, MP.POS_LOCK, 1, y)
    return true
  end

  --- Skill info field `field` of `move`; nil when it cannot be read.
  function MP.details(move, field, ...)
    local okc, ok, v = pcall(funcLuaCommand, C.SKILL_INFO, move, field, ...)
    if okc and ok then
      return v
    end
    return nil
  end

  --- The move's name; "" when it cannot be read.
  function MP.name(move)
    local id = MP.details(move, 4)
    if id ~= nil then
      local ok, s = pcall(funcLuaCommand, C.NAME_TEXT, id)
      if ok and type(s) == "string" and s ~= "" then
        return s
      end
    end
    return ""
  end

  --- The plate sprite of the move.
  function MP.plate_sprite(move)
    local el = tonumber(MP.details(move, 7)) or 0
    local okc, ok, common = pcall(funcLuaCommand, C.COMMON_SKILL, move)
    if el == 5 and okc and ok and common then
      el = 6
    end
    if el < 1 or el > 6 then
      el = 6
    end
    if type(GetSkillCommandElementIcon) == "function" then
      local okg, spr = pcall(GetSkillCommandElementIcon, el)
      if okg and type(spr) == "number" and spr ~= 0 then
        return spr
      end
    end
    return MP.SP1
  end

  MP.TENS = {
    ON = {VRFW.name_ids._tension_on01, VRFW.name_ids._tension_on02, VRFW.name_ids._tension_on03, VRFW.name_ids._tension_on04, VRFW.name_ids._tension_on05, VRFW.name_ids._tension_on06, VRFW.name_ids._tension_on07, VRFW.name_ids._tension_on08, VRFW.name_ids._tension_on09,
      VRFW.name_ids._tension_on10},                 -- _tension_on01..10
    LOC = 923022909,               -- _pos_tension01
    PRIM = VRFW.card_prims.TENSION_NUMBER,   -- the cost number's setting
    DMY = 661115862,
    SCALE = 3413028567,            -- (team info, true) -> ok, the team's tension scale
  }

  --- The retail formula: lit squares = cost / scale x 10 (at least 1, at most 10); no scale = none.
  function MP.steps(cost, scale)
    if type(cost) ~= "number" or type(scale) ~= "number" or scale <= 0 then
      return 0
    end
    return math.min(10, math.max(1, math.floor(cost / scale * 10 + 0.5)))
  end

  --- The first tension scale the given teams answer (a table.pack: nil entries are skipped).
  function MP.tension_scale(teams)
    teams = teams or {255, n = 1}
    for i = 1, teams.n or #teams do
      local ti = teams[i]
      if ti ~= nil then
        local okc, ok, sc = pcall(funcLuaCommand, MP.TENS.SCALE, ti, true)
        if okc and ok and type(sc) == "number" and sc > 0 then
          return sc
        end
      end
    end
    return nil
  end

  --- Draws the tension gauge of a cost; answers steps, scale, or nil without one.
  function MP.tension(L, inst, cost, o)
    o = o or {}
    inst = inst or 0
    local T = MP.TENS
    if type(cost) ~= "number" then
      funcLuaMenuCommand(C.NODE_VIS, L, T.LOC, false, inst)
      return nil
    end
    local scale = o.scale or MP.tension_scale(o.teams)
    local steps = o.steps or MP.steps(cost, scale)
    for i = 1, 10 do
      funcLuaMenuCommand(C.MESH, L, T.ON[i], i <= steps, inst)
    end
    local idx = funcLuaMenuCommand(C.PRIM_INDEX, L, inst, T.PRIM)
    funcLuaMenuCommand(C.PRIM_SET, L, inst, idx, math.floor(cost + 0.5))
    funcLuaMenuCommand(C.PRIM_VIS, L, inst, T.PRIM, true)
    funcLuaMenuCommand(C.NODE_VIS, L, T.LOC, true, inst)
    if type(o.look) == "function" then
      pcall(o.look, L, inst)
    end
    funcLuaMenuCommand(C.MESH, L, T.DMY, false, inst)
    return steps, scale
  end

  --- No gauge at all: squares and number off too (they outlive a hidden locator).
  function MP.tension_off(L, inst)
    inst = inst or 0
    for i = 1, 10 do
      funcLuaMenuCommand(C.MESH, L, MP.TENS.ON[i], false, inst)
    end
    funcLuaMenuCommand(C.PRIM_VIS, L, inst, MP.TENS.PRIM, false)
    funcLuaMenuCommand(C.NODE_VIS, L, MP.TENS.LOC, false, inst)
  end

  --- The look of a move plate as a table (plate, category, ...).
  function MP.look(move, chara)
    local cat = tonumber(MP.details(move, 9)) or 0
    local catSprite = nil
    if type(GetSkillCategoryIcon) == "function" then
      local ok, spr = pcall(GetSkillCategoryIcon, cat, move, chara)
      if ok and type(spr) == "number" and spr ~= 0 then
        catSprite = spr
      end
    end
    local grade = 0
    local pos = MP.position(chara, move)
    if pos ~= nil and type(GetSkillEvoLevelByCharaStHdl) == "function" then
      local ok, g = pcall(GetSkillEvoLevelByCharaStHdl, chara, pos)
      grade = (ok and type(g) == "number") and g or 0
    end
    local power = nil
    if chara ~= nil and chara ~= 0 then
      power = tonumber(MP.details(move, 6, chara, grade))
    end
    if power == nil then
      power = tonumber(MP.details(move, 6))
    end
    local label = nil
    if cat == 1 or cat == 2 then
      label = MP.AT
    elseif cat == 3 or cat == 4 then
      label = MP.DF
    end
    return {plate = MP.plate_sprite(move), category = catSprite, label = label, name = MP.name(move), power = power,
      grade = grade}
  end
end
