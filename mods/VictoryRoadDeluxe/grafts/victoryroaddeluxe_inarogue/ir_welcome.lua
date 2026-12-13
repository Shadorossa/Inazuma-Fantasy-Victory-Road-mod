--@lib vrfw_menu_kit.lua#Pointer
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
VictoryRoadDeluxe.InaRogue.welcome = {
  DRAW = @crc:CMND_VICTORYROADDELUXE_INAROGUE_WELCOME_DRAW@,
  INFO = @crc:CMND_VICTORYROADDELUXE_INAROGUE_WELCOME_INFO@,
  STATE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_WELCOME_STATE@,
  LAYOUT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_WELCOME_LAYOUT@,
  RUN = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SCENE_RUN@,
  TICK = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SCENE_TICK@,
  RESERVE = @crc:CMND_RESERVE_EVENT@,        -- CMND_RESERVE_EVENT (event) -> id, refused
  FADE_BUSY = @crc:CMND_BRIGHT_IS_FADE@,     -- CMND_BRIGHT_IS_FADE
  TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,  -- CMND_SET_MENU_TEXT_VISIBLE (layer, text, visible, idx)
  TILE = @crc:soccer11_04_formation_chara_status@,          -- soccer11_04_formation_chara_status (11 instances on this screen)
  TILE_FACE = @crc:_icon_chr_status_dmy01@,
  TILE_FACE_SLOT = @crc:icon_chr_status_dmy01@,   -- icon_chr_status_dmy01
  TILE_NAME = @crc:_text_name01@,
  TILE_STARS = @crc:_text_name02@,
  HEADER_TEXT = @crc:_text_sub_title02@,
  GUIDE_TEXT = @crc:_text_guide01@,
  TXT = {
    MSG = {@crc:inarogue_ir_welcome_msg@},
    TITLE = {@crc:inarogue_ir_welcome_title@},
    SUB = {@crc:inarogue_ir_welcome_sub@},
    STAR_ON = {@crc:inarogue_ir_star_on@ --[[`inarogue_ir_star_on`]]},
    STAR_OFF = {@crc:inarogue_ir_star_off@},
  },
  open = false,
  pointer = nil,
  accepted = false,
  shown = 0,                  -- tiles in use
}

function VictoryRoadDeluxe.InaRogue.welcome.wait_fade()
  local k = 0
  while funcLuaCommand(VictoryRoadDeluxe.InaRogue.welcome.FADE_BUSY) and k < 120 do
    k = k + 1
    coroutine.yield()
  end
end

-- Plays the gold scene over the menus.
function VictoryRoadDeluxe.InaRogue.welcome.scene(event, max_s)
  if type(event) ~= "number" or event == 0 then
    return
  end
  Call(VictoryRoadDeluxe.InaRogue.welcome.STATE, 1)
  VRFW.menu_input.set(MENU, false)
  funcLuaCommand(VRFW.commands.FADE, 1, 0.3)
  VictoryRoadDeluxe.InaRogue.welcome.wait_fade()
  local id, refused = Call(VictoryRoadDeluxe.InaRogue.welcome.RESERVE, event)
  Log("welcome gacha: scene reserved", tostring(id), tostring(refused))
  if type(id) == "number" and id ~= 0 then
    ShowOwnLayers(false)
    funcLuaMenuCommand(VRFW.commands.MENU_HIDE, 1, MENU)
    local ok, why = Call(VictoryRoadDeluxe.InaRogue.welcome.RUN, id)
    Log("welcome gacha: scene run", tostring(ok), tostring(why))
    if ok == true then
      funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
      local frames, limit = 0, Int(max_s) * 60
      local phase = "starting"
      while frames < limit do
        phase = Call(VictoryRoadDeluxe.InaRogue.welcome.TICK)
        if phase ~= "starting" and phase ~= "running" then
          break
        end
        frames = frames + 1
        coroutine.yield()
      end
      Log("welcome gacha: scene", tostring(phase), "after", frames, "frame(s)")
      funcLuaCommand(VRFW.commands.FADE, 1, 0)
    end
    funcLuaMenuCommand(VRFW.commands.MENU_SHOW, MENU)
  end
  Call(VictoryRoadDeluxe.InaRogue.welcome.STATE, 0)
  VRFW.menu_input.set(MENU, true)
end

function VictoryRoadDeluxe.InaRogue.welcome.reveal(n)
  VRFW.menu_input.set(MENU, false)
  local players = {}
  for index = 0, n - 1 do
    local found, card, _, rarity = Call(VictoryRoadDeluxe.InaRogue.welcome.INFO, index)
    if found == true then
      players[#players + 1] = {card = card, rarity = rarity}
    end
  end
  Log("welcome gacha: reveal of", #players, "player(s)")
  VRFW.summon_presentation.play({players = players, takes_input = true})
  VRFW.menu_input.set(MENU, true)
end

-- n stars as text (the glyphs are menu_text rows)
function VictoryRoadDeluxe.InaRogue.welcome.stars(n)
  local on, off = T(VictoryRoadDeluxe.InaRogue.welcome.TXT.STAR_ON), T(VictoryRoadDeluxe.InaRogue.welcome.TXT.STAR_OFF)
  return string.rep(on, n) .. string.rep(off, 5 - n)
end

-- Draws tile k (0-based) of the summary.
function VictoryRoadDeluxe.InaRogue.welcome.tile(k, g, meshes, texts)
  local ok, param, stars = Call(VictoryRoadDeluxe.InaRogue.welcome.INFO, k)
  if ok ~= true then
    return false
  end
  local tile, gap, scale, dx, dy, nrows = g[1], g[2], g[3], g[4], g[5], Int(g[6])
  local row, col = 1, k
  while row <= nrows and col >= Int(g[6 + row]) do
    col = col - Int(g[6 + row])
    row = row + 1
  end
  if row > nrows then
    return false
  end
  local count = Int(g[6 + row])
  local x = 960 + (col - (count - 1) / 2) * (tile + gap) + dx
  local y = -Int(g[6 + nrows + row]) + dy
  funcLuaMenuCommand(C.OPEN_LAYER, VictoryRoadDeluxe.InaRogue.welcome.TILE, k)
  funcLuaMenuCommand(C.LAYER_VISIBLE, VictoryRoadDeluxe.InaRogue.welcome.TILE, k, true)
  funcLuaMenuCommand(LAYOUT.POS, VictoryRoadDeluxe.InaRogue.welcome.TILE, x, y, 0, k)
  funcLuaMenuCommand(ARC.SCALE, VictoryRoadDeluxe.InaRogue.welcome.TILE, scale, scale, 1, k)
  for _, m in ipairs(meshes) do
    funcLuaMenuCommand(C.MESH_VISIBLE, VictoryRoadDeluxe.InaRogue.welcome.TILE, m, false, k)
  end
  for _, t in ipairs(texts) do
    funcLuaMenuCommand(VictoryRoadDeluxe.InaRogue.welcome.TEXT_VISIBLE, VictoryRoadDeluxe.InaRogue.welcome.TILE, t, false, k)
  end
  local id = Call(VRFW.commands.PARAM_TO_CHARA, param)
  if type(id) == "number" and id ~= 0 then
    VRFW.face_icon.request(VictoryRoadDeluxe.InaRogue.welcome.TILE, k, {chara = id}, VictoryRoadDeluxe.InaRogue.welcome.TILE_FACE, VictoryRoadDeluxe.InaRogue.welcome.TILE_FACE_SLOT)   -- the tile shows its mesh itself
    local name = Call(VRFW.commands.CHARA_NAME, id)
    funcLuaMenuCommand(C.TEXT, VictoryRoadDeluxe.InaRogue.welcome.TILE, VictoryRoadDeluxe.InaRogue.welcome.TILE_NAME, type(name) == "string" and name or "", k)
  end
  funcLuaMenuCommand(C.TEXT, VictoryRoadDeluxe.InaRogue.welcome.TILE, VictoryRoadDeluxe.InaRogue.welcome.TILE_STARS, VictoryRoadDeluxe.InaRogue.welcome.stars(Int(stars)), k)
  return true
end

-- Draws the summary.
function VictoryRoadDeluxe.InaRogue.welcome.summary(n, g, meshes, texts)
  if type(g) ~= "table" then
    return
  end
  ShowOwnLayers(false)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_BG, 0, true)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_HEADER, 0, true)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_GUIDE_LINE, 0, true)
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_BTN_GUIDE, 0, true)
  funcLuaMenuCommand(C.TEXT, L_HEADER, VictoryRoadDeluxe.InaRogue.welcome.HEADER_TEXT, T(VictoryRoadDeluxe.InaRogue.welcome.TXT.TITLE))
  funcLuaMenuCommand(C.TEXT, L_GUIDE_LINE, VictoryRoadDeluxe.InaRogue.welcome.GUIDE_TEXT, T(VictoryRoadDeluxe.InaRogue.welcome.TXT.SUB, n), 0)
  VictoryRoadDeluxe.InaRogue.welcome.shown = 0
  VictoryRoadDeluxe.InaRogue.welcome.accepted = false
  VictoryRoadDeluxe.InaRogue.welcome.open = true
  for k = 0, n - 1 do
    if VictoryRoadDeluxe.InaRogue.welcome.tile(k, g, type(meshes) == "table" and meshes or {}, type(texts) == "table" and texts or {}) then
      VictoryRoadDeluxe.InaRogue.welcome.shown = k + 1
    end
  end
  Log("welcome gacha: summary of", VictoryRoadDeluxe.InaRogue.welcome.shown, "player(s)")
  funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
  VictoryRoadDeluxe.InaRogue.welcome.pointer = VictoryRoadDeluxe.InaRogue.welcome.pointer or VRFW.pointer.new()
  VictoryRoadDeluxe.InaRogue.welcome.pointer.reset()             -- the press that ended the reveal is no click here
  while not VictoryRoadDeluxe.InaRogue.welcome.accepted do
    local ev = VictoryRoadDeluxe.InaRogue.welcome.pointer.poll()
    if ev.click ~= nil or ev.miss then
      VictoryRoadDeluxe.InaRogue.welcome.accepted = true
    end
    coroutine.yield()
  end
  VictoryRoadDeluxe.InaRogue.welcome.open = false
  funcLuaCommand(C.SE, SE_DECIDE)
  for k = 0, VictoryRoadDeluxe.InaRogue.welcome.shown - 1 do
    funcLuaMenuCommand(C.LAYER_VISIBLE, VictoryRoadDeluxe.InaRogue.welcome.TILE, k, false)
  end
  funcLuaMenuCommand(C.TEXT, L_HEADER, VictoryRoadDeluxe.InaRogue.welcome.HEADER_TEXT, TXT.HEADER)
  RestoreOwnLayers()
  UpdateGuideLine()
  SyncNativeFocus()
end

-- Accept / Back while the summary is open
function VictoryRoadDeluxe.InaRogue.welcome.input()
  if VictoryRoadDeluxe.InaRogue.welcome.open then
    VictoryRoadDeluxe.InaRogue.welcome.accepted = true
    return true
  end
  return false
end

-- Enters the named step of the whole welcome.
function VictoryRoadDeluxe.InaRogue.welcome.enter_step(name)
  if VictoryRoadDeluxe.InaRogue.welcome.step ~= name then
    VictoryRoadDeluxe.InaRogue.welcome.step = name
    Log("welcome gacha step:", name)
  end
end

function VictoryRoadDeluxe.InaRogue.welcome.steps()
  VictoryRoadDeluxe.InaRogue.welcome.enter_step("draw")
  local n = Int(Call(VictoryRoadDeluxe.InaRogue.welcome.DRAW))
  Log("welcome gacha: players drawn", n)
  if n <= 0 then
    return
  end
  VictoryRoadDeluxe.InaRogue.welcome.enter_step("message")
  Message(T(VictoryRoadDeluxe.InaRogue.welcome.TXT.MSG, n))
  local event, _, g, meshes, texts, max_s = Call(VictoryRoadDeluxe.InaRogue.welcome.LAYOUT)
  VictoryRoadDeluxe.InaRogue.welcome.enter_step("scene")
  VictoryRoadDeluxe.InaRogue.welcome.scene(event, max_s)
  VictoryRoadDeluxe.InaRogue.welcome.enter_step("reveal")
  VictoryRoadDeluxe.InaRogue.welcome.reveal(n)
  VictoryRoadDeluxe.InaRogue.welcome.enter_step("summary")
  VictoryRoadDeluxe.InaRogue.welcome.summary(n, g, meshes, texts)
end

-- Runs the whole welcome.
function VictoryRoadDeluxe.InaRogue.welcome.run()
  local ok, err = pcall(VictoryRoadDeluxe.InaRogue.welcome.steps)
  if not ok then
    Log("welcome gacha: error at step", tostring(VictoryRoadDeluxe.InaRogue.welcome.step), "- the plain menu comes back:", tostring(err))
    VictoryRoadDeluxe.InaRogue.welcome.open = false
    for k = 0, 10 do
      funcLuaMenuCommand(C.LAYER_VISIBLE, VictoryRoadDeluxe.InaRogue.welcome.TILE, k, false)
    end
    Call(VictoryRoadDeluxe.InaRogue.welcome.STATE, 0)
    funcLuaMenuCommand(VRFW.commands.MENU_SHOW, MENU)
    funcLuaMenuCommand(C.TEXT, L_HEADER, VictoryRoadDeluxe.InaRogue.welcome.HEADER_TEXT, TXT.HEADER)
    RestoreOwnLayers()
    UpdateGuideLine()
    funcLuaCommand(VRFW.commands.FADE, 0, 0.3)
    VRFW.menu_input.set(MENU, true)
  end
  VictoryRoadDeluxe.InaRogue.welcome.enter_step("done")
  VictoryRoadDeluxe.InaRogue.welcome.step = nil
end
