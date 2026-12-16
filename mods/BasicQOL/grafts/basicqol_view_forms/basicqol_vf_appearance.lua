do
  local STEM = VRFW.host.stem()
  local FV = {
    LIST = @crc:CMND_VRFW_FORM_LIST@,         -- CMND_VRFW_FORM_LIST(hdl) -> n, form1..formN
    MODEL = @crc:CMND_VRFW_FORM_MODEL@,
    CLEAR = @crc:CMND_VRFW_FORM_CLEAR@,
    SET_CHARA = VRFW.commands.SET_MODEL_CHARA,
    SET_MODEL = VRFW.commands.MODEL_SET,
    LAYER = @crc:team02_01_attach_formation_frame@,         -- team02_01_attach_formation_frame
    READY = VRFW.commands.MODEL_COMPLETE,
    POSE = VRFW.commands.MODEL_PLAY_MOTION, POSE_ANIM = VRFW.crc32("立ち1L"),
    POSE_UPD = @crc:CMND_UPDATE_CHARA_MODEL_POSE@, POSE_UPD_ARG = 3459069566,
    GUIDE = @crc:mainmenu01_06_base_button_guide@,        -- mainmenu01_06_base_button_guide
    BTN_TEXT = @crc:basicqol_view_forms_prompt@,
    BTN_ICON = @crc:basicqol_view_forms@,
    BTN_KEY = @crc:CMD_BASICQOL_VIEW_FORMS@,
    HEAD_TEXT = 1638840503,
    -- call a function of another menu (menu, name, ...); unnamed: set the button guide entries / key commands
    CALL_MENU_FUNCTION = VRFW.commands.CROSS_CALL, GUIDE_SET = VRFW.commands.GUIDE_TEXTS, GUIDE_KEYS = VRFW.commands.GUIDE_KEYS,
    -- the retail guide entries kept around the form key: texts and their key glyphs
    GUIDE_TEXTS = {2948285224, 2492731275, 986889694}, GUIDE_GLYPHS = {3891651141, 3705319142},
    NAMES = {[0] = "basicqol_view_forms_form0", [1] = "basicqol_view_forms_form1", [2] = "basicqol_view_forms_form2", [3] = "basicqol_view_forms_form3", [4] = "basicqol_view_forms_form4"},
    SE = @crc:CMND_SND_PLAY_SE@, SE_SWITCH = @crc:sy0009@, -- sy0009
    ARMOUR_FORMS = {[2] = true, [3] = true, [4] = true},
    WAIT = 120,
    TILES = @crc:basicqol_vf_tile@,
    FORM_TILE = 0, KEY_TILE = 1,
    BADGE = @crc:basicqol_vf_badge@,
    BADGE_GLYPH_NODE = @crc:_text_btn01@,
    BADGE_TEXT_NODE = @crc:_text_guide01@,
    BADGE_PLATE_MESH = @crc:_win_guide_base01@,
    -- The plate is right-anchored: the badge text sits this far right of the key.
    BADGE_TEXT_X = 102,
    ATLAS = "#/menu/102_team/basicqol_view_forms/basicqol_view_forms.g4tx",
    QUAD_NODE = @crc:icon_new01@,    -- icon_new01 (the cmn01_10 quad's node)
    QUAD_SIZE = 36,
    FORM_TILES = {[0] = @crc:basicqol_vf_tile_normal@, [1] = @crc:basicqol_vf_tile_miximax@,
      [2] = @crc:basicqol_vf_tile_armour@, [3] = @crc:basicqol_vf_tile_armour_miximax@,
      [4] = @crc:basicqol_vf_tile_armour_miximax@},
    KEY_TILE_SPRITE = @crc:basicqol_vf_tile_key@,
    LAYER_COUNT = @crc:CMND_GET_CREATE_LAYER_NUM@, VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
    POSITION = @crc:CMND_SET_LAYER_LOCAL_POS@, SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, FIT_PLATE = @crc:CMND_UPDATE_TEXT_PLATE@, PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,
    SPRITE = VRFW.commands.SET_SPRITE, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,
    CONFIG = @crc:CMND_BASICQOL_VIEW_FORMS_CFG@,
    BADGE_PAINT = "BasicQOL.view_forms.badge",
    hdl = 0, shown = 0, wait = 0, armour = false, entryModel = false, forms = {0}, idx = 1, dirty = false,
    labelled = false, sources = {"-"}, report = false, answered = false, guideDrawn = false,
    badgeWanted = false, badgeHooked = false, badgeForm = nil, badgeConfig = nil, viewed = false,
  }
  FV.ATLAS_CRC = VRFW.crc32(FV.ATLAS)
  -- The indicator's layers open and close with the screen (view_forms.toml: default flags) and start hidden at every
  -- setup; the indicator's paint shows them while «Ver apariencia» shows a player with forms (it never calls
  -- VRFW.paint.show). Until 2026-12-04 the graft opened them by hand, outside the screen's close.
  VRFW.paint.hidden({FV.TILES, FV.BADGE})

  local function H()
    return VRFW.host
  end
  -- the screen's retail locals (nil without the host / VRFW.debug)
  local function HostL()
    local h = type(H()) == "table" and type(H().hosts) == "table" and H().hosts[STEM] or nil
    return h ~= nil and h.L or nil
  end
  local function Local(k)
    local L = HostL()
    if L == nil then
      return nil
    end
    local ok, v = pcall(function()
      return L[k]
    end)
    return ok and v or nil
  end
  local function SetLocal(k, v)
    local L = HostL()
    if L ~= nil then
      pcall(function()
        L[k] = v
      end)
    end
  end
  local function Viewing()
    return Local("flag2") == true
  end
  local function Log(...)
    FV.logger = FV.logger or VRFW.logger.new("BasicQOL view_forms appearance")
    FV.logger(...)
  end

  function FV.reset()
    FV.hdl, FV.forms, FV.idx, FV.dirty, FV.sources, FV.report = 0, {0}, 1, false, {"-"}, false
    FV.answered, FV.guideDrawn = false, false
  end

  function FV.load(hdl)
    FV.hdl, FV.idx = hdl, 1
    local V = type(BasicQOL) == "table" and BasicQOL.view_forms or nil
    local src, answered
    if type(V) == "table" and type(V.forms) == "function" then
      FV.forms, src, answered = V.forms(hdl)
    else
      FV.forms = {0}
    end
    FV.sources = type(src) == "table" and src or {}
    FV.answered = answered == true
    FV.report = true
  end

  -- Drops the entry model; otherwise the next player or Normal keeps the armour.
  function FV.dropEntryModel()
    if FV.entryModel then
      FV.entryModel = false
      funcLuaMenuCommand(FV.SET_MODEL, FV.LAYER, 0, 0)
    end
  end

  function FV.current()
    return FV.forms[FV.idx] or 0
  end

  function FV.modelOf(hdl, f)
    local m = VRFW.host.command(FV.MODEL, hdl, f)
    if m == nil or type(m) ~= "number" then
      return 0
    end
    return m
  end


  function FV.header()
    local parent = @crc:chronicle_mode_top_menu@
    if g_parentMenuId ~= 0 and g_parentMenuId ~= nil then
      parent = g_parentMenuId
    end
    local text = VRFW.host.text(FV.HEAD_TEXT)
    if #FV.forms > 1 then
      local name = FV.NAMES[FV.current()] and VRFW.host.text(FV.NAMES[FV.current()]) or ""
      if name ~= "" then
        text = text .. " · " .. name
      end
      FV.labelled = true
    else
      FV.labelled = false
    end
    funcLuaCommand(FV.CALL_MENU_FUNCTION, parent, "SwapSoccerTopCommonHeaderTextByHeaderType", 5, text)
  end

  function FV.guide()
    if #FV.forms <= 1 then
      return false
    end
    local texts = {FV.GUIDE_TEXTS[1], FV.GUIDE_TEXTS[2], FV.BTN_TEXT, FV.GUIDE_TEXTS[3]}
    local icons = {FV.GUIDE_GLYPHS[1], FV.GUIDE_GLYPHS[2], FV.BTN_ICON, 0}
    local offs = {0, 18, 18, -36}
    local keys = {0, 0, FV.BTN_KEY, 0}
    VRFW.host.menu_command(FV.GUIDE_SET, g_parentMenuId, FV.GUIDE, texts, icons, offs)
    VRFW.host.menu_command(FV.GUIDE_KEYS, g_parentMenuId, FV.GUIDE, keys)
    return true
  end

  -- the indicator layout of options.toml [config.view_forms] (Features/ViewForms/Scripts/view_forms.lua), asked once; nil = no indicator
  function FV.badgeSettings()
    if FV.badgeConfig == nil then
      local answer = VRFW.host.command(FV.CONFIG)
      FV.badgeConfig = (type(answer) == "table") and answer or false
    end
    return FV.badgeConfig or nil
  end

  -- Returns the indicator's three instances.
  function FV.badgeParts()
    return {{FV.TILES, FV.FORM_TILE}, {FV.TILES, FV.KEY_TILE}, {FV.BADGE, 0}}
  end

  function FV.hideBadge()
    FV.badgeWanted = false
    if FV.badgeForm ~= nil then
      FV.badgeForm = nil
      for _, part in ipairs(FV.badgeParts()) do
        VRFW.host.menu_command(FV.VISIBLE, part[1], part[2], false)
      end
    end
  end

  -- The indicator's tile side and the centres of its key tile and form tile (x) and of both (y), from the config.
  function FV.badgeGeometry(c)
    local size = c.tile_size * c.badge_scale
    local keyX = c.badge_x - size / 2
    return size, keyX, keyX - size - c.tile_gap * c.badge_scale, c.badge_y
  end

  -- Lays out the two tiles and the key glyph from the config.
  function FV.placeBadge(c)
    local scale = c.badge_scale
    local size, keyX, formX, centreY = FV.badgeGeometry(c)
    local quad = size / FV.QUAD_SIZE
    for _, tile in ipairs({{FV.FORM_TILE, formX}, {FV.KEY_TILE, keyX}}) do
      VRFW.host.menu_command(FV.SCALE, FV.TILES, quad, quad, 1, tile[1])
      VRFW.host.menu_command(FV.POSITION, FV.TILES, tile[2], -centreY, 0, tile[1])
      VRFW.host.menu_command(FV.PRIORITY, FV.TILES, tile[1], c.badge_priority, true)
    end
    VRFW.host.menu_command(FV.SPRITE, FV.TILES, FV.ATLAS_CRC, FV.KEY_TILE_SPRITE, FV.QUAD_NODE, 0, FV.KEY_TILE)
    -- Reads the key's glyph.
    local glyph = VRFW.host.text(FV.BTN_ICON)
    if glyph == "" then
      glyph = "<CMD_BASICQOL_VIEW_FORMS>"
    end
    local k = c.key_scale * scale
    VRFW.host.menu_command(FV.SCALE, FV.BADGE, k, k, 1, 0)
    VRFW.host.menu_command(FV.POSITION, FV.BADGE, keyX + c.key_dx * scale + FV.BADGE_TEXT_X * k,
      -(centreY + c.key_dy * scale), 0, 0)
    VRFW.host.menu_command(FV.PRIORITY, FV.BADGE, 0, c.badge_priority + 1, true)
    VRFW.host.menu_command(FV.SET_TEXT, FV.BADGE, FV.BADGE_GLYPH_NODE, "", 0)
    VRFW.host.menu_command(FV.SET_TEXT, FV.BADGE, FV.BADGE_TEXT_NODE, glyph, 0)
    VRFW.host.menu_command(FV.FIT_PLATE, FV.BADGE, 0, FV.BADGE_TEXT_NODE)
    VRFW.host.menu_command(FV.MESH_VISIBLE, FV.BADGE, FV.BADGE_PLATE_MESH, false, 0)
  end

  -- True once the indicator's three instances are set up and its atlas is in.
  function FV.badgeReady()
    if not VRFW.paint.texture_in(FV.ATLAS) then
      return false
    end
    for _, part in ipairs(FV.badgeParts()) do
      if not VRFW.paint.ready(part[1], part[2]) then
        return false
      end
    end
    return true
  end

  -- The indicator's paint: placed, its form tile drawn and shown once it is ready; hidden until then and when unwanted.
  function FV.paintBadge()
    local c = FV.badgeSettings()
    if not FV.badgeWanted or c == nil or not FV.badgeReady() then
      for _, part in ipairs(FV.badgeParts()) do
        if VRFW.paint.ready(part[1], part[2]) then
          -- an unplaced quad draws the retail «!» sprite at the screen's top-left corner
          VRFW.host.menu_command(FV.VISIBLE, part[1], part[2], false)
        end
      end
      FV.badgeForm = nil
      return
    end
    FV.placeBadge(c)
    local form = FV.current()
    local sprite = FV.FORM_TILES[form] or FV.FORM_TILES[0]
    VRFW.host.menu_command(FV.SPRITE, FV.TILES, FV.ATLAS_CRC, sprite, FV.QUAD_NODE, 0, FV.FORM_TILE)
    for _, part in ipairs(FV.badgeParts()) do
      VRFW.host.menu_command(FV.VISIBLE, part[1], part[2], true)
    end
    FV.badgeForm = form
    VRFW.guide.moment("BasicQOL.view_forms")
    FV.reportOpen(true, "at " .. tostring(c.badge_x) .. "," .. tostring(c.badge_y) .. " from options.toml")
  end

  -- Gives each of the indicator's instances the indicator's paint, once.
  function FV.hookBadge()
    if FV.badgeHooked then
      return
    end
    FV.badgeHooked = true
    for _, part in ipairs(FV.badgeParts()) do
      VRFW.paint.on(part[1], part[2], FV.BADGE_PAINT, FV.paintBadge)
    end
    VRFW.paint.texture(FV.ATLAS, FV.BADGE_PAINT, FV.paintBadge)
  end

  -- Draws the form tile and the key tile at the top right of the shown character (now when they are ready, else
  -- through their paint); answers false with why when this player shows no indicator.
  function FV.badge()
    if #FV.forms <= 1 then
      FV.hideBadge()
      return false, FV.answered and "only Normal" or "no form viewer (CMND_VRFW_FORM_LIST unanswered)"
    end
    for _, layer in ipairs({FV.TILES, FV.BADGE}) do
      local count = VRFW.host.menu_command(FV.LAYER_COUNT, layer)
      if count == nil or type(count) ~= "number" or count <= 0 then
        return false, "no layer " .. (layer == FV.TILES and "basicqol_vf_tile" or "basicqol_vf_badge")
          .. " in this menu (content/menus/view_forms.toml not applied)"
      end
    end
    FV.badgeWanted = true
    FV.hookBadge()
    FV.paintBadge()
    return true
  end

  -- Logs one line per opened player.
  function FV.logOpen(guideDrawn, badgeDrawn, why)
    local parts = {}
    for i, f in ipairs(FV.forms) do
      parts[#parts + 1] = tostring(f) .. "=" .. tostring(FV.sources[i] or "?")
    end
    Log("open", STEM, FV.hdl, "forms " .. table.concat(parts, "; "), "viewer " .. (FV.answered and "yes" or "no"),
      "guide " .. (guideDrawn and "yes" or "no"), "indicator " .. (badgeDrawn and "yes" or "no") .. " (" .. tostring(why) .. ")")
  end

  -- Logs the opened player once, with whether the indicator is drawn and why.
  function FV.reportOpen(badgeDrawn, why)
    if FV.report then
      FV.report = false
      FV.logOpen(FV.guideDrawn, badgeDrawn, why)
    end
  end

  local function On(point, phase, fn)
    local h = H()
    if type(h) == "table" and type(h.on) == "function" then
      h.on(STEM, point, {id = "BasicQOL.view_forms_appearance", phase = phase, fn = fn})
    end
  end

  -- Wraps the retail builder, which always uses the retail chara path.
  On("UpdateViewChara3DModel", "around", function(nxt, a1, a2, a3)
    if not FV.noLocals and type(Local("n")) ~= "number" then
      FV.noLocals = true
      Log("no host locals (VRFW.host map / VRFW.debug): «Ver apariencia» not detected", STEM)
    end
    if not Viewing() or a1 == nil or a1 == 0 then
      FV.dropEntryModel()
      if FV.hdl ~= 0 or FV.shown ~= 0 then
        VRFW.host.command(FV.CLEAR)
      end
      -- a model still built in a form is ended first, so the retail build outside the view is Normal again
      if a1 ~= nil and a1 ~= 0 and (FV.shown ~= 0 or FV.leftFormModel) then
        pcall(EndViewChara3DModel)
        SetLocal("n3", 0)
        Log("form reset", a1, "outside the view")
      end
      FV.leftFormModel = false
      FV.reset()
      FV.shown = 0
      return nxt(a1, a2, a3)
    end
    if a1 ~= FV.hdl then
      FV.load(a1)
    end
    FV.dirty = true
    local f = FV.current()
    local m = FV.modelOf(a1, f)   -- arms (or clears) the framework's pick for this player
    if FV.shown ~= 0 or f ~= 0 or FV.leftFormModel then
      FV.leftFormModel = false
      FV.dropEntryModel()
      EndViewChara3DModel()
      SetLocal("n3", 0)
    end
    FV.shown = f
    FV.wait = FV.WAIT
    FV.armour = false
    if m == 0 or FV.ARMOUR_FORMS[f] ~= true then
      return nxt(a1, a2, a3)
    end
    -- Handles armour forms.
    FV.armour = true
    local chara = 0
    local ok, err = pcall(VRFW.host.with_commands, {menu = {[FV.SET_CHARA] = function(command, id, layer, idx, v, ...)
      if layer == FV.LAYER and v ~= 0 then
        chara = v
        command(FV.SET_MODEL, layer, idx, m)
        FV.entryModel = true
      end
      return command(id, layer, idx, v, ...)
    end}}, nxt, a1, a2, a3)
    Log("armour build", chara, m)
    if not ok then
      error(err, 0)
    end
  end)

  BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
  BasicQOL.view_forms = type(BasicQOL.view_forms) == "table" and BasicQOL.view_forms or {}

  --- Advanced: Where the form indicator stands on screen: left, top, width, height of its two tiles (px of the 1920x1080
  --- screen, y down), as FV.placeBadge lays them out; nothing without an indicator. A guide stop's `find`.
  function BasicQOL.view_forms.badge_place()
    local c = FV.badgeSettings()
    if c == nil then
      return nil
    end
    local size, keyX, formX, centreY = FV.badgeGeometry(c)
    return formX - size / 2, centreY - size / 2, keyX - formX + size, size
  end
  function BasicQOL.view_forms.appearance()
    if not Viewing() or FV.hdl == 0 or #FV.forms <= 1 then
      return false
    end
    FV.idx = FV.idx % #FV.forms + 1
    funcLuaCommand(FV.SE, FV.SE_SWITCH)
    Log("form", FV.hdl, FV.current())
    local leader = type(IsSelectLeaderCard) == "function" and IsSelectLeaderCard() or false
    UpdateViewChara3DModel(FV.hdl, Local("n") or 0, leader)
    return true
  end

  -- frame-calls: the model wait asks only while FV.wait counts; the header, guide and badge are written only when
  -- dirty or on a new view, the badge hidden once when the view ends.
  On("PostStep", "after", function()
    -- Waits until the model is ready.
    local viewing = Viewing()
    if FV.wait > 0 then
      FV.wait = FV.wait - 1
      if not viewing or #FV.forms <= 1 then
        FV.wait = 0
      elseif funcLuaMenuCommand(FV.READY, FV.LAYER, 0) == true then
        FV.wait = 0
        if FV.armour then
          funcLuaMenuCommand(FV.POSE, FV.LAYER, 0, FV.POSE_ANIM, 0, 0)
          funcLuaMenuCommand(FV.POSE_UPD, FV.LAYER, 0, FV.POSE_UPD_ARG)
          Log("pose", FV.hdl, FV.current())
        end
      elseif FV.wait == 0 then
        Log("notready", FV.hdl, FV.current())
      end
    end
    if not viewing then
      FV.labelled, FV.viewed = false, false
      FV.hideBadge()
      return
    end
    local changed = FV.dirty or not FV.viewed
    FV.viewed = true
    if FV.dirty then
      FV.dirty = false
      if #FV.forms > 1 or FV.labelled then
        FV.header()
      end
      FV.guideDrawn = FV.guide()
    end
    if changed then
      local shown, why = FV.badge()
      if not shown then
        FV.reportOpen(false, why)
      end
    end
  end)

  On("OnFunction", "around", function(nxt, a1, a2, ...)
    if Viewing() and a1 == @crc:close@ then
      FV.dropEntryModel()
    end
    local r = table.pack(nxt(a1, a2, ...))
    if not Viewing() then
      FV.dropEntryModel()
      if FV.hdl ~= 0 or FV.shown ~= 0 then
        VRFW.host.command(FV.CLEAR)
        FV.leftFormModel = FV.leftFormModel or FV.shown ~= 0
        FV.reset()
        FV.shown = 0
        FV.labelled = false
      end
    end
    return table.unpack(r, 1, r.n)
  end)
end
