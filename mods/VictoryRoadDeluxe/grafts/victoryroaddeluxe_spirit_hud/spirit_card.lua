-- The Spirit card pieces shared by the match HUD plates and the Spirit page: the aura band, its type icon, the portrait
-- (the miximax or change partner, else the aura's own character), the PEG / SP pool look and the armour badge.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.spirit_card = VictoryRoadDeluxe.spirit_card or {}
VictoryRoadDeluxe.spirit_card.SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@       -- (skill, 13 aura type | 16 change skill | 11 cost)
VictoryRoadDeluxe.spirit_card.MC_TYPE = 6
VictoryRoadDeluxe.spirit_card.TEAM02 = VRFW.crc32("#/menu/102_team/team02/team02_02/<LG>/team02_02.g4tx")
VictoryRoadDeluxe.spirit_card.SP_RGB = {0.32, 0.72, 1.0}
VictoryRoadDeluxe.spirit_card.TENS_RGB = {0.99, 0.51, 0.0}
VictoryRoadDeluxe.spirit_card.PEG_RGB = {0.72, 0.42, 1.0}   -- the PEG gauge / label / number tint (the match HUD's PEG purple)

function VictoryRoadDeluxe.spirit_card.log(...)
  VictoryRoadDeluxe.spirit_card.logger = VictoryRoadDeluxe.spirit_card.logger or VRFW.logger.new("VictoryRoadDeluxe spirit card")
  VictoryRoadDeluxe.spirit_card.logger(...)
end

function VictoryRoadDeluxe.spirit_card.aura_type(skill)
  local ok, t = funcLuaCommand(VictoryRoadDeluxe.spirit_card.SKILL_INFO, skill or 0, 13)
  if ok and type(t) == "number" then
    return t
  end
  return nil
end

function VictoryRoadDeluxe.spirit_card.is_mode_change(skill)
  return VictoryRoadDeluxe.spirit_card.aura_type(skill) == VictoryRoadDeluxe.spirit_card.MC_TYPE
end

VictoryRoadDeluxe.spirit_card.BANDS = {
  [0] = {@crc:fs_base01@, @crc:fs_base02@, @crc:fs_base03@, @crc:fs_base04@, @crc:fs_base05@},   -- fs_base     keshin
  [1] = {@crc:fsa_base01@, @crc:fsa_base02@, @crc:fsa_base03@, @crc:fsa_base04@, @crc:fsa_base05@},   -- fsa_base    keshin armed
  [2] = {@crc:mixi_base01@, @crc:mixi_base02@, @crc:mixi_base03@, @crc:mixi_base04@, @crc:mixi_base05@},   -- mixi_base   miximax
  [3] = {@crc:soul_base01@, @crc:soul_base02@, @crc:soul_base03@, @crc:soul_base04@, @crc:soul_base05@},
  [4] = {@crc:kizuna_base01@, @crc:kizuna_base02@, @crc:kizuna_base03@, @crc:kizuna_base04@, @crc:kizuna_base05@},   -- kizuna_base kizuna trans
  [5] = {@crc:power_base01@, @crc:power_base02@, @crc:power_base03@, @crc:power_base04@, @crc:power_base05@},   -- power_base  awakening power
  [6] = {@crc:mode_base01@, @crc:mode_base02@, @crc:mode_base03@, @crc:mode_base04@, @crc:mode_base05@},   -- mode_base   mode change
}
-- Aura-type icon of the band's left slot (icon_common.g4tx onto icon_fs_area_dmy01).
VictoryRoadDeluxe.spirit_card.TYPE_ICON = {[0] = @crc:icon_sp_area05@, @crc:icon_sp_area06@, @crc:icon_sp_area07@, @crc:icon_sp_area08@, @crc:icon_sp_area09@, @crc:icon_sp_area10@, @crc:icon_sp_area11@}
VictoryRoadDeluxe.spirit_card.TEX_T30 = VRFW.crc32("#/menu/102_team/team00/team00_30/<LG>/team00_30.g4tx")

-- Returns the band sprite of an aura skill.
function VictoryRoadDeluxe.spirit_card.band(skill)
  local t = VictoryRoadDeluxe.spirit_card.aura_type(skill)
  local fam = t ~= nil and VictoryRoadDeluxe.spirit_card.BANDS[t] or nil
  if fam == nil then
    return nil
  end
  local ok, e = funcLuaCommand(VictoryRoadDeluxe.spirit_card.SKILL_INFO, skill, 7)
  if ok and e == 5 then
    local okc, common = funcLuaCommand(VRFW.commands.SKILL_IS_COMMON, skill)
    if okc and common then
      e = 6
    end
  end
  local band = ok and type(e) == "number" and fam[e] or nil
  return band or fam[1]
end

-- Sets band, type icon and name on a team00_30 aura window (or its clone) instance.
function VictoryRoadDeluxe.spirit_card.header(A, skill, name, inst)
  inst = inst or 0
  local band = VictoryRoadDeluxe.spirit_card.band(skill)
  if band ~= nil then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, A, VictoryRoadDeluxe.spirit_card.TEX_T30, band, @crc:fs_base01@, 0, inst)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, A, @crc:_fs_base01@, true, inst)
  local t = VictoryRoadDeluxe.spirit_card.aura_type(skill)
  local icon = t ~= nil and VictoryRoadDeluxe.spirit_card.TYPE_ICON[t] or nil
  if icon ~= nil then
    funcLuaMenuCommand(VRFW.commands.SET_SPRITE, A, VRFW.crc32(VRFW.atlases.ICON_COMMON), icon, @crc:icon_fs_area_dmy01@, 0, inst)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, A, @crc:_icon_fs_area_dmy01@, icon ~= nil, inst)
  if type(name) == "string" then
    funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, A, @crc:_text_fs01@, name, inst)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, A, @crc:_text_fs01@, true, inst)
  end
  return icon
end

function VictoryRoadDeluxe.spirit_card.desc(skill)
  local ok, id = funcLuaCommand(VictoryRoadDeluxe.spirit_card.SKILL_INFO, skill, 5)
  if not ok or id == nil then
    return ""
  end
  local okt, s = VRFW.host.try_command(VRFW.commands.SKILL_TEXT, id)
  return (okt and type(s) == "string") and s or ""
end

-- The mode change partner comes from the screen that draws the card: its `change_partner` function when it set one,
-- else the Spirit page's.
function VictoryRoadDeluxe.spirit_card.mc_ask(chara)
  local source = VictoryRoadDeluxe.spirit_card.change_partner
  if type(source) ~= "function" then
    local page = VictoryRoadDeluxe.spirit_page
    source = type(page) == "table" and page.mode_change_partner or nil
  end
  if type(source) ~= "function" then
    return false
  end
  local ok, pparam, pchara, phdl, label, in_team = pcall(source, chara)
  if ok and type(pparam) == "number" and pparam ~= 0 then
    return true, true, pparam, pchara, phdl, label, in_team
  end
  return false
end

function VictoryRoadDeluxe.spirit_card.mc_get(chara, skill)
  if chara == nil or chara == 0 or not VictoryRoadDeluxe.spirit_card.is_mode_change(skill) then
    return nil
  end
  local ok, exists, pparam, pchara, phdl, _, in_team = VictoryRoadDeluxe.spirit_card.mc_ask(chara)
  if not ok or not exists or type(pparam) ~= "number" or pparam == 0 then
    return nil
  end
  local m = {chara = pchara or 0, phdl = type(phdl) == "number" and phdl or 0}
  -- Keeps the text that says a change gives no swap while its partner is in the base's team (empty when the rule allows it).
  m.in_team_text = type(in_team) == "string" and in_team or ""
  local okk, face = VRFW.host.try_command(VRFW.commands.PARAM_TO_CHARA, pparam)
  m.face = (okk and type(face) == "number" and face ~= 0) and face or m.chara
  local okn, a, b = VRFW.host.try_command(@crc:CMND_GET_CHARA_INFO@, m.chara, 10)
  m.name = (okn and type(b) == "string" and b) or (okn and type(a) == "string" and a) or nil
  return m
end

function VictoryRoadDeluxe.spirit_card.title(name, fusion, mc)
  if fusion ~= nil then
    return name
  end
  if mc ~= nil and mc.name ~= nil then
    return name ~= nil and (name .. ": " .. mc.name) or mc.name
  end
  return name
end

VictoryRoadDeluxe.spirit_card.CHR_MESH, VictoryRoadDeluxe.spirit_card.CHR_SLOT = @crc:_icon_chr_dmy01@, @crc:icon_chr_dmy01@
VictoryRoadDeluxe.spirit_card.FS_MESH, VictoryRoadDeluxe.spirit_card.FS_SLOT = @crc:_icon_fs_dmy01@, @crc:icon_fs_dmy01@
-- The portrait meshes of a card layer: the team00_30 window's two faces (aura art, partner), or one `frame` = {mesh, slot}
-- for both (a plate's own portrait object).
local function portrait_meshes(frame)
  local C = VictoryRoadDeluxe.spirit_card
  if frame ~= nil then
    return {own = frame, partner = frame, all = {frame}}
  end
  local chr, fs = {mesh = C.CHR_MESH, slot = C.CHR_SLOT}, {mesh = C.FS_MESH, slot = C.FS_SLOT}
  return {own = nil, partner = chr, all = {fs, chr}}
end

function VictoryRoadDeluxe.spirit_card.partner(A, face, ctx, inst, frame)
  inst = inst or 0
  local meshes = portrait_meshes(frame)
  for _, m in ipairs(meshes.all) do
    funcLuaMenuCommand(VRFW.commands.MODEL_SLOT_RESET, A, inst, m.slot)
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, A, m.mesh, false, inst)
  end
  if face == nil or face == 0 then
    return false
  end
  local to = meshes.partner
  VRFW.host.try_command(@crc:CMND_VRFW_APPEARANCE@, ctx or "plate_page", face)
  local has = funcLuaMenuCommand(VRFW.commands.HAS_MIX_ART --[[has a miximax face icon]], face)
  -- VRFW.face_icon shows the mesh once the texture has loaded, so the cleared slot's white fill never shows.
  VRFW.face_icon.forget(A, inst, to.mesh)
  VRFW.face_icon.face(A, inst, face, to.mesh, to.slot, has and {art = 12} or nil)
  VictoryRoadDeluxe.spirit_card.log("partner", tostring(A), tostring(face), tostring(has))
  return true
end

VictoryRoadDeluxe.spirit_card.FACE_BY_TYPE = {[0] = {@crc:_icon_fs_dmy01@, @crc:icon_fs_dmy01@, 8}, [1] = {@crc:_icon_fs_dmy01@, @crc:icon_fs_dmy01@, 8},
  [2] = {@crc:_icon_chr_dmy01@, @crc:icon_chr_dmy01@, 12}, [3] = {@crc:_icon_fs_dmy01@, @crc:icon_fs_dmy01@, 14}}
-- Draws the portrait of an aura card; `rules.frame` = {mesh, slot} draws every face (aura art or partner) on that one mesh.
function VictoryRoadDeluxe.spirit_card.portrait(A, skill, fusion, mc, ctx, inst, rules)
  inst = inst or 0
  local frame = rules ~= nil and rules.frame or nil
  local meshes = portrait_meshes(frame)
  for _, m in ipairs(meshes.all) do
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, A, m.mesh, false, inst)
    funcLuaMenuCommand(VRFW.commands.MODEL_SLOT_RESET, A, inst, m.slot)
  end
  local partner = (fusion ~= nil and fusion.face) or (mc ~= nil and mc.face) or nil
  if fusion ~= nil or mc ~= nil then
    VictoryRoadDeluxe.spirit_card.partner(A, partner, ctx, inst, frame)
    return partner
  end
  local t = VictoryRoadDeluxe.spirit_card.aura_type(skill)
  local face = t ~= nil and VictoryRoadDeluxe.spirit_card.FACE_BY_TYPE[t] or nil
  local okc, cid = funcLuaCommand(VictoryRoadDeluxe.spirit_card.SKILL_INFO, skill, 17)
  if okc and cid ~= nil and cid ~= 0 and face ~= nil then
    local mesh, slot = face[1], face[2]
    if meshes.own ~= nil then
      mesh, slot = meshes.own.mesh, meshes.own.slot
    end
    -- VRFW.face_icon shows the mesh once the texture has loaded.
    VRFW.face_icon.forget(A, inst, mesh)
    VRFW.face_icon.face(A, inst, cid, mesh, slot, {art = face[3]})
    return cid
  end
  return nil
end

function VictoryRoadDeluxe.spirit_card.aura_move(skill)
  if VictoryRoadDeluxe.spirit_card.is_mode_change(skill) then
    return false, 0
  end
  local ok, move = funcLuaCommand(VictoryRoadDeluxe.spirit_card.SKILL_INFO, skill, 16)
  if ok and type(move) == "number" and move ~= 0 then
    return true, move
  end
  local okl, kind, keshin = VRFW.host.try_command(@crc:CMND_VICTORYROADDELUXE_SLOT_OF@, skill)
  if okl and kind == 2 and type(keshin) == "number" and keshin ~= 0 then
    local okk, km = funcLuaCommand(VictoryRoadDeluxe.spirit_card.SKILL_INFO, keshin, 16)
    if okk and type(km) == "number" and km ~= 0 then
      return true, km
    end
  end
  return false, 0
end

function VictoryRoadDeluxe.spirit_card.peg_info(aura)
  local ok, has, kind, pool, cost = VRFW.host.try_command(@crc:CMND_VICTORYROADDELUXE_POINTS_PEG_INFO@, aura or 0)
  if ok and has == true and type(pool) == "number" and pool > 0 then
    return {kind = kind, pool = pool, cost = cost or 0}
  end
  return nil
end

function VictoryRoadDeluxe.spirit_card.peg_look(L, inst, on, kind)
  local sp = on and kind == 2
  local c = on and (sp and VictoryRoadDeluxe.spirit_card.SP_RGB or VictoryRoadDeluxe.spirit_card.PEG_RGB) or VictoryRoadDeluxe.spirit_card.TENS_RGB
  local ok1, r1 = VRFW.host.try_menu_command(VRFW.commands.SET_SPRITE, L, VictoryRoadDeluxe.spirit_card.TEAM02, on and (sp and @crc:victoryroaddeluxe_spirit_points_square@ or @crc:victoryroaddeluxe_spirit_peg_square@) or CALC_CRC("tension_on01"),
    CALC_CRC("tension_on01"), 0, inst)
  local ok2, r2 = VRFW.host.try_menu_command(VRFW.commands.SET_SPRITE, L, VictoryRoadDeluxe.spirit_card.TEAM02, on and (sp and @crc:victoryroaddeluxe_spirit_points_label@ or @crc:victoryroaddeluxe_spirit_peg_label@) or CALC_CRC("gtxt_t01"),
    CALC_CRC("gtxt_t01"), 0, inst)
  VictoryRoadDeluxe.spirit_card.PEG_LOGS = (VictoryRoadDeluxe.spirit_card.PEG_LOGS or 0) + 1
  if on and VictoryRoadDeluxe.spirit_card.PEG_LOGS <= 8 then
    VictoryRoadDeluxe.spirit_card.log("peg look", string.format("layer %s inst %s kind %s squares %s/%s T %s/%s", tostring(L), tostring(inst),
      tostring(kind), tostring(ok1), tostring(r1), tostring(ok2), tostring(r2)))
  end
  VRFW.host.try_menu_command(VRFW.commands.SET_SPRITE, L, VictoryRoadDeluxe.spirit_card.TEAM02, CALC_CRC("gtxt_tension01"), CALC_CRC("gtxt_tension01"), 0, inst)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, CALC_CRC("_gtxt_tension01"), not on, inst)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, CALC_CRC("_tension_off01"), not on, inst)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, CALC_CRC("_gtxt_t01"), true, inst)
  -- Keep the obsolete label transparent even if a parent show restores mesh visibility.
  VRFW.host.try_menu_command(@crc:CMND_SET_PRIM_ALPHA@, L, inst, CALC_CRC("_gtxt_tension01"), on and 0 or 1)
  VRFW.host.try_menu_command(@crc:CMND_SET_PRIM_ALPHA@, L, inst, CALC_CRC("_tension_off01"), on and 0 or 1)
  VRFW.host.try_menu_command(@crc:CMND_SET_PRIM_COLOR@, L, inst, VRFW.card_prims.TENSION_NUMBER, c[1], c[2], c[3])
  -- the number field's placeholder _num_tension_dmy01 off after every show of _pos_tension01
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, L, CALC_CRC("_num_tension_dmy01"), false, inst)
end

function VictoryRoadDeluxe.spirit_card.peg_pool(L, peg)
  VRFW.host.try_menu_command(VRFW.commands.SET_SPRITE, L, VictoryRoadDeluxe.spirit_card.TEAM02, CALC_CRC("gtxt_cmd_at01"), CALC_CRC("gtxt_cmd_at01"), 0, 0)
  VRFW.host.try_menu_command(@crc:CMND_SET_PRIM_COLOR@, L, 0, VRFW.card_prims.PAGE1_NUMBER, 1, 1, 1)
end

function VictoryRoadDeluxe.spirit_card.steps(cost, scale)
  if type(cost) ~= "number" or scale == nil or scale <= 0 then
    return 0
  end
  return math.min(10, math.max(1, math.floor(cost / scale * 10 + 0.5)))
end
-- The armour badge of a keshin card: the retail framed badge _gtxt_cmd_armed01 on its own layer, centred on the
-- bottom edge of the card's band.
VictoryRoadDeluxe.spirit_card.ARMOUR_BADGE = @crc:_gtxt_cmd_armed01@              -- _gtxt_cmd_armed01
VictoryRoadDeluxe.spirit_card.ARMOUR_BADGE_K = 0.8                   -- size factor on the retail 120 x 48 badge
VictoryRoadDeluxe.spirit_card.EXIST_LAYER = @crc:CMND_IS_EXIST_LAYER@                -- (layer) -> layer declared on this menu

-- Returns the armour `chara` can wear with keshin `skill` (0 = none or not a keshin), from the mod's armour data.
function VictoryRoadDeluxe.spirit_card.keshin_armour(skill, chara)
  if VictoryRoadDeluxe.spirit_card.aura_type(skill) ~= 0 or chara == nil or chara == 0 then
    return 0
  end
  local ok, armour = VRFW.host.try_command(@crc:CMND_VRFW_FORM_ARMOUR@, skill, chara)
  return (ok and type(armour) == "number") and armour or 0
end

-- Shows the badge on rules.layer when `chara` can wear an armour with keshin `skill`, else hides it.
-- rules.band = {x, top, w, h} of the card's band in the badge layer's frame; rules.scale (default 1) and rules.prio
-- (draw priority, optional); rules.show(layer, inst, on) shows or hides the badge instance (the screen's own layer
-- state: the layer opens with its screen). Returns the badge point {x, y} when shown, else nil.
function VictoryRoadDeluxe.spirit_card.armour_mark(skill, chara, rules)
  local T = rules.layer
  if T == nil or funcLuaMenuCommand(VictoryRoadDeluxe.spirit_card.EXIST_LAYER, T) ~= true then
    return nil
  end
  local armour = VictoryRoadDeluxe.spirit_card.keshin_armour(skill, chara)
  if armour == 0 then
    rules.show(T, 0, false)
    return nil
  end
  local b, s = rules.band, rules.scale or 1
  local at = {b[1] + b[3] * s / 2, b[2] - b[4] * s}
  local k = s * VictoryRoadDeluxe.spirit_card.ARMOUR_BADGE_K
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, T, VictoryRoadDeluxe.spirit_card.ARMOUR_BADGE, true, 0)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, T, k, k, 1, 0)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, T, at[1], at[2], 0, 0)
  if rules.prio ~= nil then
    VRFW.host.try_menu_command(@crc:CMND_SET_DRAW_PRIORITY@, T, 0, rules.prio, true)
  end
  rules.show(T, 0, true)
  VictoryRoadDeluxe.spirit_card.log("armour badge", string.format("%08X", skill or 0), tostring(armour),
    string.format("%.1f", at[1]), string.format("%.1f", at[2]))
  return at
end
