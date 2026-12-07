-- Top menu part
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}


-- The overlay layers open and close with the top menu (their layer group, default flags) and stay hidden until the
-- overlay draws them: a layer opened by hand outside the group was outside the menu's close too, and an open one held
-- the closing menu for ever (docs/framework/paint.md §5).
VRFW.paint.hidden({ VictoryRoadDeluxe.battle_bay_tournament.L.bg, VictoryRoadDeluxe.battle_bay_tournament.L.stadium,
  VictoryRoadDeluxe.battle_bay_tournament.L.line, VictoryRoadDeluxe.battle_bay_tournament.L.row_l,
  VictoryRoadDeluxe.battle_bay_tournament.L.row_r, VictoryRoadDeluxe.battle_bay_tournament.L.txt,
  VictoryRoadDeluxe.battle_bay_tournament.L.icon, VictoryRoadDeluxe.battle_bay_tournament.L.box,
  VictoryRoadDeluxe.battle_bay_tournament.ANCHOR })

-- Every instance of the overlay layers (names in VictoryRoadDeluxe.battle_bay_tournament.L / N).
function VictoryRoadDeluxe.battle_bay_tournament_each_instance(f)
  for k, n in pairs(VictoryRoadDeluxe.battle_bay_tournament.N) do
    for i = 0, n - 1 do
      f(VictoryRoadDeluxe.battle_bay_tournament.L[k], i)
    end
  end
end

function VictoryRoadDeluxe.battle_bay_tournament_hide(layer, i)
  local C = VictoryRoadDeluxe.battle_bay_tournament.C
  funcLuaMenuCommand(C.VISIBLE, layer, i, false)
  funcLuaMenuCommand(C.POS, layer, -4000, 4000, 0, i)
end

-- Pieces drawn by one VictoryRoadDeluxe.battle_bay_tournament_draw
function VictoryRoadDeluxe.battle_bay_tournament_begin()
  VictoryRoadDeluxe.battle_bay_tournament_state.used = {}
  for _, l in pairs(VictoryRoadDeluxe.battle_bay_tournament.L) do
    VictoryRoadDeluxe.battle_bay_tournament_state.used[l] = 0
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.taken = {}
end

function VictoryRoadDeluxe.battle_bay_tournament_end()
  VictoryRoadDeluxe.battle_bay_tournament_each_instance(function(l, i)
    if not VictoryRoadDeluxe.battle_bay_tournament_state.taken[tostring(l) .. ":" .. i] then
      VictoryRoadDeluxe.battle_bay_tournament_hide(l, i)
    end
  end)
end

-- A tinted quad of the mod's drawings centred on (x, y), w x h px
function VictoryRoadDeluxe.battle_bay_tournament_quad(layer, spr, x, y, w, h, col, prio, atlas)
  local C, G = VictoryRoadDeluxe.battle_bay_tournament.C, VictoryRoadDeluxe.battle_bay_tournament.G
  local nk = "icon"
  for k, l in pairs(VictoryRoadDeluxe.battle_bay_tournament.L) do
    if l == layer and VictoryRoadDeluxe.battle_bay_tournament.N[k] then
      nk = k
    end
  end
  -- A pool drawn on another one (VictoryRoadDeluxe.battle_bay_tournament.SHARE) when the menu has none of its own.
  local to = VictoryRoadDeluxe.battle_bay_tournament.N[nk] <= 0 and VictoryRoadDeluxe.battle_bay_tournament.SHARE[nk] or nil
  if to ~= nil and VictoryRoadDeluxe.battle_bay_tournament.L[to] ~= nil and VictoryRoadDeluxe.battle_bay_tournament.N[to] then
    layer, nk, prio = VictoryRoadDeluxe.battle_bay_tournament.L[to], to, prio or VictoryRoadDeluxe.battle_bay_tournament.PRIO[nk]
  end
  local i = VRFW.bracket.take(VictoryRoadDeluxe.battle_bay_tournament_state, layer)
  if i >= VictoryRoadDeluxe.battle_bay_tournament.N[nk] then
    return
  end
  -- Connector and box pools carry quads at several depths
  if layer == VictoryRoadDeluxe.battle_bay_tournament.L.line or layer == VictoryRoadDeluxe.battle_bay_tournament.L.box then
    local want = prio or VictoryRoadDeluxe.battle_bay_tournament.PRIO[nk] or VictoryRoadDeluxe.battle_bay_tournament.PRIO.line
    local key = tostring(layer) .. ":" .. i
    VictoryRoadDeluxe.battle_bay_tournament_state.prio = VictoryRoadDeluxe.battle_bay_tournament_state.prio or {}
    if VictoryRoadDeluxe.battle_bay_tournament_state.prio[key] ~= want then
      VictoryRoadDeluxe.battle_bay_tournament_state.prio[key] = want
      funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, layer, i, want, true)
    end
  end
  funcLuaMenuCommand(C.VISIBLE, layer, i, true)
  funcLuaMenuCommand(C.SCALE, layer, w / G.Q, h / G.Q, 1, i)
  funcLuaMenuCommand(C.SPRITE, layer, atlas or VictoryRoadDeluxe.battle_bay_tournament.ART, spr, VictoryRoadDeluxe.battle_bay_tournament.NODE_QUAD, 0, i)
  funcLuaMenuCommand(C.POS, layer, x, -y, 0, i)
  funcLuaMenuCommand(C.PRIM_COLOR, layer, i, VictoryRoadDeluxe.battle_bay_tournament.MESH_QUAD, col[1], col[2], col[3])
  return i
end

-- Draws a team plate.
function VictoryRoadDeluxe.battle_bay_tournament_plate(p, x, y, s, right, champ, fixed)
  local C, L = VictoryRoadDeluxe.battle_bay_tournament.C, VictoryRoadDeluxe.battle_bay_tournament.L
  local l = right and L.row_r or L.row_l
  local i = VRFW.bracket.take(VictoryRoadDeluxe.battle_bay_tournament_state, l, fixed)
  if i >= VictoryRoadDeluxe.battle_bay_tournament.N[right and "row_r" or "row_l"] then
    return
  end
  local look = champ and "ok" or (p.me and "on" or "off")
  -- A team plate is the team's strip with the name in white.
  local strip = not champ and VictoryRoadDeluxe.battle_bay_tournament.SPR_STRIP[tonumber(p.strip) or 0] or nil
  if strip then
    look = "off"
  end
  VictoryRoadDeluxe.battle_bay_tournament_plate_strip(l, i, look == "off" and strip or nil)
  local white = look ~= "off" or strip ~= nil
  funcLuaMenuCommand(C.VISIBLE, l, i, true)
  funcLuaMenuCommand(C.SCALE, l, s, s, 1, i)
  funcLuaMenuCommand(C.POS, l, x, -y, 0, i)
  for k, m in pairs(VictoryRoadDeluxe.battle_bay_tournament.PLATE) do
    funcLuaMenuCommand(C.MESH_VISIBLE, l, m, k == look, i)
  end
  local name = VRFW.team.name(p.team)
  funcLuaMenuCommand(C.TEXT, l, VictoryRoadDeluxe.battle_bay_tournament.TXT_ON, white and name or "", i)
  funcLuaMenuCommand(C.TEXT, l, VictoryRoadDeluxe.battle_bay_tournament.TXT_OFF, white and "" or name, i)
  funcLuaMenuCommand(C.TEXT_VISIBLE, l, VictoryRoadDeluxe.battle_bay_tournament.TXT_ON, white, i)
  funcLuaMenuCommand(C.TEXT_VISIBLE, l, VictoryRoadDeluxe.battle_bay_tournament.TXT_OFF, not white, i)
  local c = (p.out and not champ) and VictoryRoadDeluxe.battle_bay_tournament.G.DIM or 1
  funcLuaMenuCommand(C.PRIM_COLOR, l, i, VictoryRoadDeluxe.battle_bay_tournament.PLATE[look], c, c, c)
  funcLuaMenuCommand(C.PRIM_COLOR, l, i, VictoryRoadDeluxe.battle_bay_tournament.MESH_EMBLEM, c, c, c)
  -- A team that is out is drawn faded (the retail locked-dock alpha).
  VictoryRoadDeluxe.battle_bay_tournament_alpha(l, i, (p.out and not champ) and VictoryRoadDeluxe.battle_bay_tournament.ADV.OUT_ALPHA or 1)
  VRFW.team.emblem(l, i, p.team, VictoryRoadDeluxe.battle_bay_tournament_state.emb)
end

-- Swaps the plate sprite for a team strip (spr nil = back to the list plate)
function VictoryRoadDeluxe.battle_bay_tournament_plate_strip(l, i, spr)
  VictoryRoadDeluxe.battle_bay_tournament_state.strip = VictoryRoadDeluxe.battle_bay_tournament_state.strip or {}
  local k = tostring(l) .. ":" .. i
  local want = spr or false
  if VictoryRoadDeluxe.battle_bay_tournament_state.strip[k] == want then
    return
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.strip[k] = want
  if spr then
    VRFW.host.menu_command(VictoryRoadDeluxe.battle_bay_tournament.C.SPRITE, l, VictoryRoadDeluxe.battle_bay_tournament.ART, spr, VictoryRoadDeluxe.battle_bay_tournament.PLATE_SPRITE, 0, i)
  else
    VRFW.host.menu_command(VictoryRoadDeluxe.battle_bay_tournament.C.SPRITE, l, VictoryRoadDeluxe.battle_bay_tournament.PLATE_ATLAS, VictoryRoadDeluxe.battle_bay_tournament.PLATE_SPRITE, VictoryRoadDeluxe.battle_bay_tournament.PLATE_SPRITE, 0, i)
  end
end

-- The player's frame around his plate (left edge x, centre y, scale s) on the box pool
VictoryRoadDeluxe.battle_bay_tournament.SPR_FRAME = { l = @crc:victoryroaddeluxe_battle_bay_bracket_frame_l@, r = @crc:victoryroaddeluxe_battle_bay_bracket_frame_r@ }
VictoryRoadDeluxe.battle_bay_tournament.FRAME_GROW = { w = 408 / 392, h = 88 / 72 }
function VictoryRoadDeluxe.battle_bay_tournament_focus(x, y, s, right)
  local G = VictoryRoadDeluxe.battle_bay_tournament.G
  -- The player's plate gets a gold frame.
  local w, h = G.PLATE_W * s, G.PLATE_H * s
  -- The mirrored plate keeps the left slant
  VictoryRoadDeluxe.battle_bay_tournament_quad(VictoryRoadDeluxe.battle_bay_tournament.L.box, VictoryRoadDeluxe.battle_bay_tournament.SPR_FRAME.l, x + w / 2, y, w * VictoryRoadDeluxe.battle_bay_tournament.FRAME_GROW.w,
    h * VictoryRoadDeluxe.battle_bay_tournament.FRAME_GROW.h, VictoryRoadDeluxe.battle_bay_tournament.WHITE, G.PRIO_BACK)
end

-- An instance's model and name alpha, as the retail team dock does
function VictoryRoadDeluxe.battle_bay_tournament_alpha(l, i, a)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_MODEL_ALPHA@, l, i, 0, a)
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_ALPHA@, l, i, VictoryRoadDeluxe.battle_bay_tournament.TXT_ON, a)
  VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_ALPHA@, l, i, VictoryRoadDeluxe.battle_bay_tournament.TXT_OFF, a)
end

-- Cached crc32 of a digit sprite name.
function VictoryRoadDeluxe.battle_bay_tournament_sprite_crc(name)
  VictoryRoadDeluxe.battle_bay_tournament_state.spr_crc = VictoryRoadDeluxe.battle_bay_tournament_state.spr_crc or {}
  local c = VictoryRoadDeluxe.battle_bay_tournament_state.spr_crc[name]
  if c == nil then
    c = VictoryRoadDeluxe.battle_bay_tournament_crc(name)
    VictoryRoadDeluxe.battle_bay_tournament_state.spr_crc[name] = c
  end
  return c
end

-- A row of digit sprites (VRFW.number_sprites parts) centred on (x, y), drawn from the VRFW bracket digits.
function VictoryRoadDeluxe.battle_bay_tournament_glyphs(parts, x, y, prio)
  local T = VictoryRoadDeluxe.battle_bay_tournament
  local N = T.NUM
  T.font = T.font or VRFW.number_sprites.font({ prefix = "vrfw_bracket_d_", width = N.W, height = N.H, advance = N.ADV })
  return VRFW.number_sprites.draw(T.font, parts, x, y, function(sprite, gx, gy, w, h)
    VictoryRoadDeluxe.battle_bay_tournament_quad(T.L.line, VictoryRoadDeluxe.battle_bay_tournament_sprite_crc(sprite), gx, gy, w, h,
      T.WHITE, prio or N.PRIO, T.ART_NUM)
  end)
end

-- A match score, the upper entrant first
function VictoryRoadDeluxe.battle_bay_tournament_score(sc)
  if not sc then
    return ""
  end
  local s = string.format("%d-%d", sc.ga or 0, sc.gb or 0)
  if (sc.pa or 0) + (sc.pb or 0) > 0 then
    s = s .. string.format(" (%d-%d)", sc.pa or 0, sc.pb or 0)
  end
  return s
end

-- The knockout tree is drawn by the framework's bracket screen (VictoryRoadDeluxe.battle_bay_tournament_tree_show).
VictoryRoadDeluxe.battle_bay_tournament.ADV = { OUT_ALPHA = 0.45 }
