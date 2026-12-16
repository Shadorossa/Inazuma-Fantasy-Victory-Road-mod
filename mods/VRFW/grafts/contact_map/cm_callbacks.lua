local function OnTextureIn(_path, ok)
  tex_changed = true
  if ok then
    OtNote("tex in")
  end
end

function OnInit()
  Log = VRFW.logger.new("contact_map")
  art = VRFW.screen_art.get(ART_SCREEN)
  Kit = VRFW.screen_kit.new({log = Log, on_texture = OnTextureIn, art = art, fallback = FALLBACK, fallback_any = FALLBACK_ANY})
  Ptr = Kit.pointer()
  OT.f, OT.lines, OT.setup, OT.ev = 0, 0, {}, {}
  OtNote("init")
  VRFW.param.clear(KEY_RESULT)
  for _, path in ipairs(VRFW.screen_art.atlases(ART_SCREEN)) do
    Kit.texture(path)
  end
  local plain = {}
  for role in pairs(FALLBACK) do
    if art[role] == nil then
      plain[#plain + 1] = role
    end
  end
  if #plain > 0 then
    table.sort(plain)
    Log("art: plain fallback (vrfw_plain) for", #plain, "role(s):", table.concat(plain, " "))
  end
  ready, open_guard, SET, MAP, mode = false, VRFW.key_repeat.wait(20), nil, nil, "list"
  for layer in pairs(BUST.key) do
    VRFW.face_icon.forget(layer)   -- the busts are built again from scratch
  end
  HUB.menu, HUB.on, BUST.key, BUST.chara = nil, false, {}, {}
  if VRFW.param.has(KEY_PARENT) then
    local parent = Int(VRFW.param.get(KEY_PARENT))
    VRFW.param.clear(KEY_PARENT)
    HUB.menu = parent ~= 0 and parent or nil
  end
  focus = {list = 1, zones = 1, grid = 1, network = 1, shop = 1}
  -- Reads the body types the model's pose has (the framework reads menu_chara_model_pose_config).
  local SHOP_POSE = 2328706751   -- the retail shop's model pose
  local bodies = nil
  local list = Call(@crc:CMND_VRFW_MODEL_POSE_BODIES@, SHOP_POSE)
  if type(list) == "table" and #list > 0 then
    bodies = {}
    for _, b in ipairs(list) do
      bodies[b] = true
    end
  end
  Log("model pose bodies", type(list) == "table" and #list or -1)
  -- Dresses each player in his own team's kit instead of the generic kit.
  local function TeamKit(pid)
    local team = VRFW_ContactMapPages.FORM.filled
    if type(team) ~= "number" or team == 0 then
      return nil
    end
    local okc, cnt = funcLuaCommand(VRFW.commands.TEAM_INFO, team, 8)
    for m = 0, ((okc and type(cnt) == "number") and cnt or 0) - 1 do
      local okp, param = funcLuaCommand(VRFW.commands.TEAM_MEMBER, team, m, 0)
      if okp and Int(param) == Int(pid) then
        local _, slot = funcLuaCommand(VRFW.commands.TEAM_MEMBER, team, m, 7)
        if type(slot) == "number" and slot < 16 then
          local _, uni = funcLuaCommand(VRFW.commands.TEAM_INFO, team, 4)
          if type(uni) == "number" and uni ~= 0 then
            return uni
          end
        end
        return nil
      end
    end
    return nil
  end
  local function Kit(pid)
    local r = Call(@crc:CMND_VRFW_CONTACT_KIT@, pid)
    local u, f = 0, 0
    if type(r) == "table" and type(r.uniform) == "number" then
      u, f = r.uniform, tonumber(r.flags) or 0
    end
    local ok, tu = pcall(TeamKit, pid)
    if ok and tu ~= nil then
      u = tu
    end
    return u, f
  end
  Model = VRFW.chara_model.new(L_MODEL, {kit = Kit, shadow = L_SHADOW, log = Log, pose = SHOP_POSE, bodies = bodies})
  -- (RS turned the 3D player)
  function Model.no_turn()
    pcall(funcLuaMenuCommand, VRFW.commands.MODEL_TURN, L_MODEL, 0, false)
  end
  -- Places the model PANEL.MODEL_X metres right of where its build put it.
  function Model.place()
    local B = Model.build
    if B == nil or not B.done or Model.pend ~= nil or Model.pid == nil then
      return
    end
    local function Read(...)
      local r = table.pack(pcall(funcLuaMenuCommand, @crc:CMND_GET_CHARA_MODEL_POS@, L_MODEL, 0, 0, ...))
      if not r[1] then
        return nil
      end
      if type(r[2]) == "boolean" then
        if r[2] and type(r[3]) == "number" and type(r[4]) == "number" and type(r[5]) == "number" then
          return r[3], r[4], r[5]
        end
        return nil
      end
      if type(r[2]) == "number" and type(r[3]) == "number" and type(r[4]) == "number" then
        return r[2], r[3], r[4]
      end
      return nil
    end
    local ok, x, y, z = true, Read()
    if x == nil then
      x, y, z = Read(@crc:chara_edit_model_menu@)
    end
    if not (type(x) == "number" and type(y) == "number" and type(z) == "number") then
      -- Handles an unreadable position.
      if Model.placed ~= B then
        Model.placed = B
        Model.cam = true
        local okc = pcall(funcLuaCommand, 284729675, @crc:MenuCamera@, -PANEL.MODEL_X, 0, 0)
        Log("model pos unread: camera offset", -PANEL.MODEL_X, tostring(okc))
      end
      return
    end
    -- Skips the move when the model is already at the target place.
    local at = PANEL.MODEL_AT
    if math.abs(x - at[1]) < 0.005 and math.abs(y - at[2]) < 0.005 and math.abs(z - at[3]) < 0.005 then
      return
    end
    local ok2 = pcall(funcLuaMenuCommand, @crc:CMND_SET_CHARA_MODEL_POS@, L_MODEL, 0, at[1], at[2], at[3], 0)
    Model.px = at[1]
    Model.moves = (Model.moves or 0) + 1
    if Model.moves <= 6 then
      Log("model pos", x, y, z, "->", at[1], at[2], at[3], tostring(ok2))
    end
  end
  STATUS.card = nil
  local set = 0
  if VRFW.param.has(KEY_SET) then
    set = Int(VRFW.param.get(KEY_SET))
    VRFW.param.clear(KEY_SET)
  end
  if VRFW.recruit == nil then
    Log("error", "VRFW.recruit missing (the menu part's lua\\_all\\062_recruit.lua did not run in this VM)")
    return
  end
  VRFW.recruit.refresh()                        -- the club counts of the element / position requirements, fresh
  VRFW_ContactMapPages.direct = nil
  VRFW_ContactMapPages.trail, VRFW_ContactMapPages.going, VRFW_ContactMapPages.all = {}, false, false
  if VRFW.param.has(@crc:vrfw_contact_game@) then
    VRFW_ContactMapPages.direct = Int(VRFW.param.get(@crc:vrfw_contact_game@))
    VRFW.param.clear(@crc:vrfw_contact_game@)
    if VRFW_ContactMapPages.direct == 0 then
      VRFW_ContactMapPages.direct = nil
    end
  end
  SET = LoadSet(set)
  if SET == nil then
    Log("open", "set", set, "not declared: closing")
    return
  end
  for _, m in ipairs(SET.maps) do
    m.signed = MapSigned(m)
  end
  Log("open", SET.key, "maps", #SET.maps, VIEW_ALL.on and "VIEW EVERYTHING ON ([debug] reveal_all): nothing is signed by it" or "")
end

-- The tile plates keep no engine mouse zone.
local function DropEngineZone(layer, idx)
  pcall(funcLuaMenuCommand, C.HIT_ZONE, layer, idx, false)
  pcall(funcLuaMenuCommand, C.HOVER_FOCUS, layer, idx, false)
end

local function OpenOwnLayers()
  if VRFW_ContactMapPages.open_form_layers ~= nil then
    VRFW_ContactMapPages.open_form_layers()           -- the team dock's lineup layers (a team page)
  end
  for i = 0, N.LINE - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_LINE, i)
  end
  for i = 0, N.TILE - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_TILE, i)
    DropEngineZone(L_TILE, i)
  end
  for i = 0, N.TAG - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_TAG, i)
  end
  for i = 0, N.FACE - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_FACE, i)
  end
  for i = 0, N.UI - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_UI, i)
  end
  for i = 0, N.TITLE - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_TITLE, i)
  end
  for i = 0, N.CARDTXT - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_CARDTXT, i)
  end
  funcLuaMenuCommand(C.OPEN_LAYER, L_BACK, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_ZONEART, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_CARD, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_ICON, 0)
  for i = 0, N.BUST - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_BUST, i)
  end
  funcLuaMenuCommand(C.OPEN_LAYER, L_BUSTICON, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_PANEL, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_PANEL, 1)
  funcLuaMenuCommand(C.OPEN_LAYER, L_MODEL, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_SHADOW, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_STATUS, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_SLANT, 0)
  funcLuaMenuCommand(C.OPEN_LAYER, L_PPROW, 0)
  for i = 0, N.REQ - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_REQ, i)
    funcLuaMenuCommand(C.OPEN_LAYER, L_REQOK, i)
  end
  funcLuaMenuCommand(C.OPEN_LAYER, L_REQ, REQ.CHECK.BOX_IX)    -- the team page's check box
  funcLuaMenuCommand(C.OPEN_LAYER, L_REQ, REQ.CHECK.MARK_IX)
  local P = INFO.PLATES                                           -- the requirement card's plates, bars, header
  for i = P.FILL_IX, P.FILL_IX + 3 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_REQ, i)
  end
  for i = 0, P.CHIP_IX do
    funcLuaMenuCommand(C.OPEN_LAYER, P.L_PLATE, i)
  end
  for i = 0, 3 do
    funcLuaMenuCommand(C.OPEN_LAYER, P.L_BAR, i)
  end
end

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if OT.f <= OT.FRAMES then
    OT.setup[a1] = (OT.setup[a1] or 0) + 1
  end
  if VRFW_ContactMapPages.FORM_LAYER[a1] then
    VRFW_ContactMapPages.setup_form_layer(a1, a2)
    return
  end
  if a1 == L_HEADER then
    VRFW.top_header.setup(a1, nil, VRFW.top_header.SAVE_SCREEN_TITLE)
    UpdateTitle()
    OpenOwnLayers()
  elseif a1 == L_ROW or a1 == L_TITLE or a1 == L_CARDTXT then
    funcLuaMenuCommand(C.TEXT, a1, TEXT_ON, "", a2)
    funcLuaMenuCommand(C.TEXT, a1, TEXT_OFF, "", a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, TEXT_ON, a1 ~= L_ROW, a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, TEXT_OFF, false, a2)
    for _, m in ipairs(ROW_MESHES) do
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, m, false, a2)
    end
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
    if a1 ~= L_ROW then
      Kit.hide_off_screen(a1, a2)
    end
  elseif a1 == L_RETAIL_BG then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
  elseif a1 == L_BACK or a1 == L_ZONEART or a1 == L_LINE or a1 == L_TILE or a1 == L_FACE or a1 == L_TAG or a1 == L_UI or a1 == L_CARD
      or a1 == L_ICON or a1 == L_REQ or a1 == L_REQOK or a1 == L_BUST or a1 == L_BUSTICON
      or a1 == INFO.PLATES.L_PLATE or a1 == INFO.PLATES.L_BAR then
    Kit.hide_off_screen(a1, a2)                -- DrawAll draws what is used when the anchor opens
    if a1 == L_TILE then
      DropEngineZone(a1, a2)
    end
  elseif a1 == L_PANEL then
    Kit.hide_off_screen(a1, a2)
  elseif a1 == L_MODEL then
    for _, m in ipairs({"_scr_line01", "_scr_obj01", "_dmy01"}) do   -- shop01_01's scroll bar / dummy: not used here
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, CRC32(m), false, a2)
    end
  elseif a1 == L_STATUS or a1 == L_PPROW or a1 == L_SLANT then
    if type(VRFW.ui_plates) == "table" then
      VRFW.ui_plates.header_row.bare(a1, a2)  -- no rarity banner, no level from the first draw
    end
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, a2, false)
  elseif a1 == L_GUIDE_LINE then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, 0, false)
  elseif a1 == L_BTN_GUIDE then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_ROW and a2 == 0 then
    Kit.open_list_anchor(a1, L_CURSOR, CUR)
    if SET == nil then
      Close(0)
      return
    end
    OtNote("anchor open")
    if VRFW_ContactMapPages.direct ~= nil and not VRFW_ContactMapPages.open_direct() then
      Close(0)
      return
    end
    UpdateTitle()
    DrawAll()
    UpdateButtonGuide()
    Ptr.reset()
    HubYield(true)
    KEYS.free_off = true
    KEYS.free(true)
    funcLuaMenuCommand(C.POS, L_MODEL, PANEL.MODEL_DX, 0, 0, 0)   -- the model over the plate's centre
    ready = true
    if funcLuaCommand(C.FADE_DONE) then
      funcLuaCommand(C.FADE, 0, 0.3)
    end
  elseif a1 == L_GUIDE_LINE then
    funcLuaMenuCommand(C.LAYER_VISIBLE, a1, 0, false)
  end
end

function OnDecideFocus(a1, a2)
  KEYS.cb.ENTER = KEYS.frame
  KEYS.note_seen("ENTER")
  if vrfw_co ~= nil or not ready or not open_guard:over() or Ptr.owns() then
    return
  end
  StartCo(Decide)
end

-- Handles X (FUNC2 "Items").
function KEYS.shop()
  if true then                      -- the shelf is not offered from the contact map
    return
  end
  if open_guard:over() and MAP ~= nil and (mode == "grid" or mode == "network" or mode == "zones") then
    funcLuaCommand(C.SE, SE_DECIDE)
    OpenShop()
  end
end

-- The repeat beat of key `name` (VRFW.key_repeat: real time, the pace REPEAT_FIRST / REPEAT frames gave at 60 fps).
function KEYS.beat(name)
  local beat = KEYS.beats[name]
  if beat == nil then
    local R = VRFW.key_repeat
    beat = R.new(R.frames_ms(KEYS.REPEAT_FIRST), R.frames_ms(KEYS.REPEAT))
    KEYS.beats[name] = beat
  end
  return beat
end

-- Polls the pad (Step).
function KEYS.poll(free)
  local stick = KEYS.free_off and KEYS.stick_dir() or nil    -- free cursor on: the stick drives the game's pointer
  for name, cmd in pairs(KEYS.NAV) do
    local on = Kit.key_pressed(cmd) or stick == name
    if on and not KEYS.held[name] then
      KEYS.press[name] = free and KEYS.frame or nil
      KEYS.owned[name] = false
    elseif not on then
      KEYS.press[name], KEYS.owned[name] = nil, false
    end
    KEYS.held[name] = on
    local beat = KEYS.beat(name):beat(on or nil, KEYS.DIR[name] ~= nil)
    local p = KEYS.press[name]
    local act = false
    if p ~= nil and not KEYS.owned[name] and KEYS.frame - p >= 2 then
      if (KEYS.cb[name] or -100) < p - 2 and free then
        KEYS.owned[name] = true
        act = true
        if KEYS.logs < 5 then
          KEYS.logs = KEYS.logs + 1
          Log("pad by poll (no callback)", name, mode)
        end
      else
        KEYS.press[name] = nil
      end
    elseif p ~= nil and KEYS.owned[name] and free and beat ~= nil and beat > 0 then
      act = true
    end
    if act then
      local d = KEYS.DIR[name]
      if d ~= nil then
        KEYS.move(d[1], d[2])
      elseif name == "ENTER" then
        KEYS.press[name] = nil
        StartCo(Decide)
      elseif name == "FUNC2" then
        KEYS.press[name] = nil
        KEYS.shop()
      elseif name == "FUNC3" or name == "FUNC4" then
        KEYS.press[name] = nil
        if vrfw_co == nil and ready then
          StartCo(name == "FUNC3" and VRFW_ContactMapPages.trial or VRFW_ContactMapPages.release)
        end
      end
    end
  end
end

function OnFunction(a1, a2)
  local id = a1
  if a1 ~= FN.UP and a1 ~= FN.DOWN and a1 ~= FN.LEFT and a1 ~= FN.RIGHT and a1 ~= FN.SHOP and a1 ~= FN.TRIAL
    and a1 ~= FN.RELEASE then
    id = a2
  end
  if id == FN.TRIAL or id == FN.RELEASE then
    KEYS.cb[id == FN.TRIAL and "FUNC3" or "FUNC4"] = KEYS.frame
    if vrfw_co == nil and ready then
      StartCo(id == FN.TRIAL and VRFW_ContactMapPages.trial or VRFW_ContactMapPages.release)
    end
    return 1
  end
  local name = (id == FN.UP and "UP") or (id == FN.DOWN and "DOWN") or (id == FN.LEFT and "LEFT")
    or (id == FN.RIGHT and "RIGHT") or (id == FN.SHOP and "FUNC2") or nil
  if name ~= nil then
    KEYS.cb[name] = KEYS.frame
    KEYS.note_seen(name)
  end
  if vrfw_co ~= nil or not ready then
    return 1
  end
  if id == FN.SHOP then
    KEYS.shop()
    return 1
  end
  local dx = id == FN.LEFT and -1 or (id == FN.RIGHT and 1 or 0)
  local dy = id == FN.UP and -1 or (id == FN.DOWN and 1 or 0)
  if dx == 0 and dy == 0 then
    return
  end
  KEYS.move(dx, dy)
  return 1
end

function OnEnter(a1, a2)
  KEYS.cb.ENTER = KEYS.frame
  if a1 == L_BTN or a1 == L_RET then
    return 1
  end
  OnDecideFocus(a1, a2)
end

function OnBack(a1)
  KEYS.back_cb = KEYS.frame
  if vrfw_co ~= nil or not ready or not open_guard:over() then
    return 1
  end
  funcLuaCommand(C.SE, SE_BACK)
  Back()
  return 1
end

local function OtStep()
  if OT.f > OT.FRAMES then
    return
  end
  if OT.names == nil then
    OT.names = {[L_LINE] = "line", [L_TILE] = "tile", [L_FACE] = "face", [L_TAG] = "tag", [L_UI] = "ui",
      [L_TITLE] = "title", [L_CARDTXT] = "cardtxt", [L_BUST] = "bust", [L_BUSTICON] = "busticon", [L_REQ] = "req",
      [L_REQOK] = "reqok", [L_BACK] = "back", [L_ZONEART] = "zoneart", [L_CARD] = "card", [L_ICON] = "icon",
      [L_PANEL] = "panel", [L_MODEL] = "model", [L_SHADOW] = "shadow", [L_STATUS] = "status", [L_SLANT] = "slant",
      [L_PPROW] = "pprow", [L_ROW] = "row", [L_HEADER] = "header", [INFO.PLATES.L_PLATE] = "reqplate",
      [INFO.PLATES.L_BAR] = "reqbar"}
  end
  local parts = {}
  for layer, n in pairs(OT.setup) do
    parts[#parts + 1] = "setup " .. (OT.names[layer] or tostring(layer)) .. " x" .. n
  end
  local counted = {}
  for _, e in ipairs(OT.ev) do
    counted[e] = (counted[e] or 0) + 1
  end
  for e, n in pairs(counted) do
    parts[#parts + 1] = n > 1 and (e .. " x" .. n) or e
  end
  if (#parts > 0 or OT.f % OT.EVERY == 0) and OT.lines < OT.MAX then
    OT.lines = OT.lines + 1
    Log("open trace f" .. OT.f, mode, table.concat(parts, ", "))
  end
  OT.setup, OT.ev = {}, {}
  OT.f = OT.f + 1
end

-- frame-calls: own screen: polls keys and pointer each Step (no engine input event yet); loop left: the 3D
-- model's turn lock and position read, and MSG_BUSY, run each Step too.
function Step()
  pcall(OtStep)
  if vrfw_co ~= nil then
    if coroutine.status(vrfw_co) == "dead" then
      vrfw_co = nil
    else
      local ok, err = coroutine.resume(vrfw_co)
      if not ok then
        PRINT("vrfw_contact_map_menu: " .. tostring(err))
        Log("error", tostring(err))
        vrfw_co = nil
        funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
      elseif coroutine.status(vrfw_co) == "dead" then
        vrfw_co = nil
      end
    end
  end
  if ready then
    open_guard:start()              -- the opening guard runs in real time (VRFW.key_repeat.wait)
  end
  if not ready and SET ~= nil then
    KEYS.wait = (KEYS.wait or 0) + 1
    if KEYS.wait == 300 then
      Log("STUCK: the input anchor never opened (layer instances past the menu's limit?)")
    end
  end
  -- Redraws when a texture came in, or when the last one finished loading.
  if ready and Kit.waiting then
    if tex_changed or not Kit.pending() then
      tex_changed = false
      DrawAll()
    end
  end
  if ready then
    PollPointer()
    BustStep()
    if Model ~= nil then
      Model.step()
      Model.no_turn()
      Model.place()
    end
    KEYS.frame = KEYS.frame + 1
    local free = vrfw_co == nil and open_guard:over() and funcLuaCommand(C.MSG_BUSY) ~= true
    if KEYS.co_was and vrfw_co == nil and not KEYS.free_off then
      KEYS.free(true, true)     -- a question / message window may have switched the free cursor off
    end
    KEYS.co_was = vrfw_co ~= nil
    KEYS.poll(free)
    NET.view_step(free)
    local l1, r1, back = KeyEdge("L1"), KeyEdge("R1"), KeyEdge("BACK")
    if free and (l1 or r1) then
      if not PageTurn(r1 and 1 or -1) then
        funcLuaCommand(C.SE, SE_NG)
      end
    end
    if back then
      KEYS.back_poll = KEYS.frame
    end
    if KEYS.back_poll ~= nil and KEYS.frame - KEYS.back_poll >= 2 then
      if KEYS.back_cb < KEYS.back_poll and free then
        if KEYS.logs < 5 then
          KEYS.logs = KEYS.logs + 1
          Log("back by poll (no OnBack)", mode)
        end
        funcLuaCommand(C.SE, SE_BACK)
        Back()
      end
      KEYS.back_poll = nil
    end
  end
end
