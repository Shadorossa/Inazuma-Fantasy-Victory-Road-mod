-- The Draft screen's left panel (owner 2026-12-08, mockup draft_v2) and the loadout on it: an opaque panel with three
-- sections, each a header with a line under it - EQUIPACIÓN (a band with the retail kit unit's icon, team00_13 without
-- its box and label, and the kit's name; L1 / R1 change the kit among the kits the player owns), FORMACIÓN (a band with
-- the formation's name), SUPERTÁCTICAS n/count (the special tactic plates, soccer08_12, drafted after the players from
-- their own packs: Enter on the pitch, a click on the plates; «?» over an empty one). Beside the pitch: the BANQUILLO /
-- GERENTES headers with their counts and a role label under each pitch card. Everything is drawn on events (the
-- screen's open, a pick, a kit or formation change), each piece only when it changed.
VictoryRoadDeluxe.battle_bay_draft_side = {
  LOADOUT = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_LOADOUT@,
  KITS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_KITS@,
  SET_KIT = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SET_KIT@,
  TACTIC_CANDS = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_TACTIC_CANDIDATES@,
  TACTIC_PICK = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_TACTIC_PICK@,
  LAYOUT = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SIDE@,
  TACTIC_INFO = @crc:CMND_GET_SPECIAL_TACTICS_INFO@, TACTIC_NAME = 1, -- (tactic, 1) -> ok, name text id
  TEXT_OF = VRFW.commands.TEXT_OF_ID, -- (text id, 0) -> the text
  ITEM_NAME = 0, -- VRFW.commands.GET_ITEM_PARAM field: the item's name
  UNIFORM_ITEM = VRFW.commands.UNIFORM_ITEM, -- (uniform) -> its kit item, as the retail kit unit asks
  TEAM_UNIFORM = 4, -- VRFW.commands.TEAM_INFO field: the team's kit
  -- the kit unit's meshes (team00_13): the kit icon quads, its focus frame; the base box centre from the layer origin
  M_ICON = {@crc:_icon_uniform_dmy01@, @crc:_icon_uniform_dmy02@}, N_ICON = {@crc:icon_uniform_dmy01@, @crc:icon_uniform_dmy02@},
  M_FOCUS = @crc:_focus_uniform01@,
  -- the kit unit's box and EQUIPACIÓN label, hidden: the panel's band and header take their place
  M_UNIT_HIDDEN = {@crc:_base_uniform01@, @crc:_gtxt_uniform01@},
  BOX_DX = -64, BOX_DY = 95, BOX_HALF = 71,
  -- the side texts (side_text instances): the tactics' header, the kit's name, the kit and formation headers, the
  -- formation's name, the bench and managers headers, «?» over the empty tactic plates (4), the pitch labels (one per
  -- field place)
  T_HEADER = 0, T_KIT = 1, T_KIT_HEAD = 2, T_FORM_HEAD = 3, T_FORM = 4, T_BENCH = 5, T_MANAGERS = 6, T_Q = 7, T_LABEL = 11,
  NAME_SCALE = 0.9, HEADER_SCALE = 0.9, FORM_SCALE = 1.14, Q_SCALE = 1.2, LABEL_SCALE = 0.72,
  -- the panel's quads (side_quad instances): the panel, the three header lines, the kit and formation bands, the labels
  Q_PANEL = 0, Q_LINE = 1, Q_KIT_BAND = 4, Q_FORM_BAND = 5, Q_LABEL = 6,
  SPR_PANEL = @crc:victoryroaddeluxe_battle_bay_draft_side_panel@, SPR_BLACK = @crc:victoryroaddeluxe_battle_bay_draft_pack_dim@,
  SPR_WHITE = @crc:victoryroaddeluxe_battle_bay_draft_pack_flash@,
  LINE_H = 2, LINE_ALPHA = 0.35, BAND_ALPHA = 0.47, LABEL_ALPHA = 0.67, LABEL_PAD = 8,
  TXT_KIT_HEAD = @crc:VictoryRoadDeluxe.battle_bay_draft_side_kit@, TXT_FORM_HEAD = @crc:VictoryRoadDeluxe.battle_bay_draft_side_formation@,
  TXT_TACTICS_HEAD = @crc:VictoryRoadDeluxe.battle_bay_draft_side_tactics@, TXT_BENCH = @crc:VictoryRoadDeluxe.battle_bay_draft_side_bench@,
  TXT_MANAGERS = @crc:VictoryRoadDeluxe.battle_bay_draft_side_managers@, TXT_EMPTY = @crc:VictoryRoadDeluxe.battle_bay_draft_side_empty@,
  PRIO_PANEL = 700, PRIO_QUAD = 701,
  STYLE_HEADER = @crc:fs_32_w_lc_2d0_001@ --[[left aligned white]],
  PRIO = 702, PRIO_TEXT = 703, SE_MOVE = @crc:sy0005@,
  -- [config.draft.side] (asked once per menu; these are its defaults)
  kit_x = 86, kit_y = 206, kit_scale = 1.0, kit_name_y = 206, tactics_x = 232, tactics_y = 507, tactics_dy = 88,
  tactics_scale = 0.873, header_x = 38, header_y = 431,
  panel_w = 460, panel_top = 70, panel_bottom = 990, line_x1 = 432, line_dy = 20, band_x0 = 23, band_x1 = 442,
  kit_header_y = 124, kit_band_h = 100, kit_name_x = 154, form_header_y = 296, form_band_y = 359, form_band_h = 62,
  form_name_x = 46, staff_header_dy = 80, label_dy = 66, label_h = 29,
  -- state: the loadout read from the script, the owned kits (nil = not read this menu), the instances set up
  -- unavailable: a tactic pack could not open, so the rest of the tactic slots are not drafted (Start is offered)
  -- texts / quads: what each side_text / side_quad instance shows (skipped when unchanged); spr: their sprites
  asked = false, kit = 0, count = 0, tactics = {}, kits = nil, texts = {}, quads = {}, spr = {}, unavailable = false,
}

-- the two parts of CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SIDE ([config.draft.side]), in answer order
local SIDE_KEYS = {
  [0] = {"kit_x", "kit_y", "kit_scale", "kit_name_y", "tactics_x", "tactics_y", "tactics_dy", "tactics_scale", "header_x",
         "header_y"},
  {"panel_w", "panel_top", "panel_bottom", "line_x1", "line_dy", "band_x0", "band_x1", "kit_header_y", "kit_band_h",
   "kit_name_x", "form_header_y", "form_band_y", "form_band_h", "form_name_x", "staff_header_dy", "label_dy", "label_h"},
}

function VictoryRoadDeluxe.battle_bay_draft_side_look()
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  if S.asked then
    return
  end
  S.asked = true
  for part = 0, 1 do
    local r = table.pack(VRFW.host.command(S.LAYOUT, part))
    if r[1] ~= true then
      VictoryRoadDeluxe.battle_bay_draft_log("side look: defaults for part", part, "(no CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SIDE answer)")
    else
      for i, k in ipairs(SIDE_KEYS[part]) do
        if type(r[i + 1]) == "number" then
          S[k] = r[i + 1]
        end
      end
    end
  end
end

-- The draft's kit and tactics from the script.
function VictoryRoadDeluxe.battle_bay_draft_loadout_read()
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  local r = table.pack(VRFW.host.command(S.LOADOUT))
  S.kit, S.count, S.tactics, S.unavailable = 0, 0, {}, false
  if r[1] ~= true then
    return false
  end
  S.kit, S.count = r[2] or 0, math.min(r[3] or 0, VictoryRoadDeluxe.battle_bay_draft.TACTIC_PACK)
  for slot = 1, S.count do
    S.tactics[slot] = r[3 + slot] or 0
  end
  return true
end

-- The kits the player owns (every kit item of the game the bag holds), in the kit picker's order; read once per menu.
function VictoryRoadDeluxe.battle_bay_draft_kits()
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  if S.kits ~= nil then
    return S.kits
  end
  local kits, start, total = {}, 0, nil
  repeat
    local r = table.pack(VRFW.host.command(S.KITS, start))
    if r[1] ~= true or type(r[2]) ~= "number" then
      break
    end
    total = r[2]
    local got = math.floor((r.n - 2) / 2)
    for j = 0, got - 1 do
      local item, uniform = r[3 + 2 * j], r[4 + 2 * j]
      local okn, have = VRFW.host.command(VRFW.commands.GET_ITEM_NUM, item, false)
      local count = type(okn) == "number" and okn or have
      if type(count) == "number" and count > 0 then
        kits[#kits + 1] = {item = item, uniform = uniform}
      end
    end
    start = start + math.max(1, got)
  until got <= 0 or start >= total
  S.kits = kits
  VictoryRoadDeluxe.battle_bay_draft_log("kits owned", #kits, "of", tostring(total))
  return kits
end

-- The kit item of `uniform` (0 = the Draft team's own kit).
function VictoryRoadDeluxe.battle_bay_draft_kit_item(uniform)
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  if uniform == 0 then
    local ok, own = VRFW.host.command(VRFW.commands.TEAM_INFO, VictoryRoadDeluxe.battle_bay_draft_team(), S.TEAM_UNIFORM)
    uniform = (ok == true and type(own) == "number") and own or 0
  end
  for _, kit in ipairs(S.kits or {}) do
    if kit.uniform == uniform then
      return kit.item
    end
  end
  local item = uniform ~= 0 and VRFW.host.command(S.UNIFORM_ITEM, uniform) or 0
  return type(item) == "number" and item or 0
end

-- One side text instance (the pack's text object): `s` centred on (x, y), or from x with a left-aligned style; nothing
-- is sent when the instance already shows that.
local function side_text(i, s, x, y, scale, style)
  local S, P = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft_pack
  local B = VictoryRoadDeluxe.battle_bay_draft
  if i >= B.N_SIDE_TXT or not B.ready[B.SIDE_TXT .. ":" .. i] then
    return
  end
  if s == nil or s == "" then
    if S.texts[i] ~= false then
      funcLuaMenuCommand(P.VISIBLE, B.SIDE_TXT, i, false)
      S.texts[i] = false
    end
    return
  end
  style = style or P.STYLE
  local shown = table.concat({tostring(style), s, x, y, scale}, ":")
  if S.texts[i] == shown then
    return
  end
  funcLuaMenuCommand(P.VISIBLE, B.SIDE_TXT, i, true)
  funcLuaMenuCommand(P.POS, B.SIDE_TXT, x, -y, 0, i)
  funcLuaMenuCommand(P.SCALE, B.SIDE_TXT, scale, scale, 1, i)
  VictoryRoadDeluxe.battle_bay_draft_text_set(B.SIDE_TXT, i, s, style)
  funcLuaMenuCommand(P.TEXT_ALPHA, B.SIDE_TXT, i, P.TXT_ON, 1)
  S.texts[i] = shown
end

-- A left-aligned side text whose left edge is x.
local function side_text_left(i, s, x, y, scale)
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  side_text(i, s, x + VictoryRoadDeluxe.battle_bay_draft_pack.TEXT_HALF * scale, y, scale, S.STYLE_HEADER)
end

-- One side quad instance: the rectangle x0..x1, y0..y1 (screen px, y down) of swatch `spr` at alpha `a`; a = 0 hides it;
-- nothing is sent when the instance already shows that.
local function side_quad(i, x0, y0, x1, y1, spr, a)
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  if i >= B.N_SIDE_QUAD or not B.ready[B.SIDE_QUAD .. ":" .. i] then
    return
  end
  if a <= 0 then
    if S.quads[i] ~= false then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.SIDE_QUAD, i, false)
      S.quads[i] = false
    end
    return
  end
  local shown = table.concat({spr, x0, y0, x1, y1, a}, ":")
  if S.quads[i] == shown then
    return
  end
  VictoryRoadDeluxe.battle_bay_draft_quad_draw(B.SIDE_QUAD, S.spr, i, (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, spr, a)
  S.quads[i] = shown
end

-- A section header (left aligned at header_x) with its line under it.
local function side_header(t, line, s, y)
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  side_text_left(t, s, S.header_x, y, S.HEADER_SCALE)
  side_quad(S.Q_LINE + line, S.header_x, y + S.line_dy, S.line_x1, y + S.line_dy + S.LINE_H, S.SPR_WHITE, S.LINE_ALPHA)
end

-- The panel, the kit and formation sections (headers, lines, bands) and the formation's name.
function VictoryRoadDeluxe.battle_bay_draft_panel_render()
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  side_quad(S.Q_PANEL, 0, S.panel_top, S.panel_w, S.panel_bottom, S.SPR_PANEL, 1)
  side_header(S.T_KIT_HEAD, 0, VictoryRoadDeluxe.battle_bay_draft_text(S.TXT_KIT_HEAD), S.kit_header_y)
  side_quad(S.Q_KIT_BAND, S.band_x0, S.kit_y - S.kit_band_h / 2, S.band_x1, S.kit_y + S.kit_band_h / 2, S.SPR_BLACK, S.BAND_ALPHA)
  side_header(S.T_FORM_HEAD, 1, VictoryRoadDeluxe.battle_bay_draft_text(S.TXT_FORM_HEAD), S.form_header_y)
  side_quad(S.Q_FORM_BAND, S.band_x0, S.form_band_y - S.form_band_h / 2, S.band_x1, S.form_band_y + S.form_band_h / 2,
            S.SPR_BLACK, S.BAND_ALPHA)
  local name = B.formation ~= 0 and VictoryRoadDeluxe.battle_bay_draft_formation_name(B.formation) or ""
  side_text_left(S.T_FORM, name, S.form_name_x, S.form_band_y, S.FORM_SCALE)
end

-- The role label under pitch place k (its formation role, the side it stands on), nothing for the bench and the staff.
local function side_label(k)
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  local rec, at = B.slots[k + 1], B.pos[k]
  if S.T_LABEL + k >= B.N_SIDE_TXT or S.Q_LABEL + k >= B.N_SIDE_QUAD then
    return
  end
  local id = 0
  if rec and rec.field and at and rec.role then
    id = at[1] > B.PITCH_CX and rec.role[2] or rec.role[1]
  end
  local s = id ~= 0 and VictoryRoadDeluxe.battle_bay_draft_text(id) or ""
  if s == "" then
    side_text(S.T_LABEL + k, "")
    side_quad(S.Q_LABEL + k, 0, 0, 0, 0, S.SPR_BLACK, 0)
    return
  end
  local x, y = at[1], -at[2] + S.label_dy
  local half = VictoryRoadDeluxe.battle_bay_draft_pack_name_width(s) * S.LABEL_SCALE / 2 + S.LABEL_PAD
  side_quad(S.Q_LABEL + k, x - half, y - S.label_h / 2, x + half, y + S.label_h / 2, S.SPR_BLACK, S.LABEL_ALPHA)
  side_text(S.T_LABEL + k, s, x, y, S.LABEL_SCALE)
end

-- The BANQUILLO and GERENTES headers with their counts (drafted of places), over the first bench card and the managers.
local function staff_headers()
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  local half = B.HALF_SLOT[1]
  local bench, benchFull, managers, managersFull, first = 0, 0, 0, 0, nil
  for k = 0, #B.slots - 1 do
    local rec = B.slots[k + 1]
    if rec.pos == B.POS_MANAGER then
      managers = managers + 1
      managersFull = managersFull + (rec.param ~= 0 and 1 or 0)
    elseif not rec.field and not rec.staff then
      bench = bench + 1
      benchFull = benchFull + (rec.param ~= 0 and 1 or 0)
      first = first or B.pos[k]
    end
  end
  if first and bench > 0 then
    side_text_left(S.T_BENCH, VRFW.text_fold.fill_template(VictoryRoadDeluxe.battle_bay_draft_text(S.TXT_BENCH), benchFull, bench),
                   first[1] - half, -first[2] - S.staff_header_dy, S.HEADER_SCALE)
  else
    side_text(S.T_BENCH, "")
  end
  local places = B.MANAGER_PLACES
  if managers > 0 and places and places[1] then
    local left, top = places[1][1], places[1][2]
    for _, p in ipairs(places) do
      left, top = math.min(left, p[1]), math.max(top, p[2])
    end
    side_text_left(S.T_MANAGERS, VRFW.text_fold.fill_template(VictoryRoadDeluxe.battle_bay_draft_text(S.TXT_MANAGERS),
                   managersFull, managers), left - half, -top - S.staff_header_dy, S.HEADER_SCALE)
  else
    side_text(S.T_MANAGERS, "")
  end
end

-- Whether the panel is drawn now (every mode but the formation step, whose strip covers it, and its quit question).
local function side_shown()
  local B = VictoryRoadDeluxe.battle_bay_draft
  return not (B.mode == nil or B.mode == "formation" or (B.mode == "quit" and B.quitTo == "formation"))
end

-- After place k was drawn (a pick, the screen's draw): its label and the counts.
function VictoryRoadDeluxe.battle_bay_draft_side_marks(k)
  if not side_shown() then
    return
  end
  VictoryRoadDeluxe.battle_bay_draft_side_look()
  side_label(k)
  staff_headers()
end

-- The kit unit at its place with the drafted kit's icon (the retail SetItemIcon of team00_13) and its name under it.
function VictoryRoadDeluxe.battle_bay_draft_kit_render()
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  if not B.ready[B.KIT .. ":0"] then
    return
  end
  local k = S.kit_scale
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.KIT, 0, true)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, B.KIT, S.kit_x - S.BOX_DX * k, -(S.kit_y - S.BOX_DY * k), 0, 0)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_INDEX_LOCAL_SCALE@, B.KIT, 0, k, k)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.KIT, S.M_FOCUS, false, 0)
  for _, mesh in ipairs(S.M_UNIT_HIDDEN) do
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.KIT, mesh, false, 0)
  end
  local item = VictoryRoadDeluxe.battle_bay_draft_kit_item(S.kit)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.KIT, S.M_ICON[1], item ~= 0, 0)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, B.KIT, S.M_ICON[2], false, 0)
  if item ~= 0 then
    for j = 1, 2 do
      funcLuaMenuCommand(VRFW.commands.SET_ITEM_ICON, B.KIT, 0, S.M_ICON[1], S.N_ICON[j], item)
    end
  end
  local name = VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_KIT_OWN)
  if S.kit ~= 0 and item ~= 0 then
    local n = VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, item, S.ITEM_NAME)
    name = type(n) == "string" and n ~= "" and n or name
  end
  side_text_left(S.T_KIT, name, S.kit_name_x, S.kit_name_y, S.NAME_SCALE)
end

-- Tactic plate instance i of the screen showing special tactic `id` (0 = the empty plate), as the retail team panel.
function VictoryRoadDeluxe.battle_bay_draft_tactic_plate(i, id)
  local B = VictoryRoadDeluxe.battle_bay_draft
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.TACTIC, i, true)
  if type(UpdateTacticsCmdLayerInfo) ~= "function" then
    VictoryRoadDeluxe.battle_bay_draft_logger().once("tactic_plate", "the retail UpdateTacticsCmdLayerInfo is not in this script: no plates")
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.TACTIC, i, false)
    return
  end
  local ok, err = pcall(UpdateTacticsCmdLayerInfo, B.TACTIC, i, id or 0, true)
  if not ok then
    VictoryRoadDeluxe.battle_bay_draft_logger().once("tactic_plate_error", "tactic plate error", tostring(err))
  end
end

-- The place of side plate `slot` (0-based): its centre in screen px.
function VictoryRoadDeluxe.battle_bay_draft_tactic_spot(slot)
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  return S.tactics_x, S.tactics_y + slot * S.tactics_dy
end

function VictoryRoadDeluxe.battle_bay_draft_tactics_render()
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  local flying = B.pk ~= nil and B.pk.kind == "tactic" and B.pk.phase == "outro"
  local drafted = 0
  for slot = 0, B.TACTIC_PACK - 1 do
    local shown = slot < S.count and not (flying and slot == B.tslot)
    local x, y = VictoryRoadDeluxe.battle_bay_draft_tactic_spot(slot)
    if B.ready[B.TACTIC .. ":" .. slot] then
      if shown then
        VictoryRoadDeluxe.battle_bay_draft_tactic_plate(slot, S.tactics[slot + 1])
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, B.TACTIC, x, -y, 0, slot)
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_INDEX_LOCAL_SCALE@, B.TACTIC, slot, S.tactics_scale, S.tactics_scale)
      else
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.TACTIC, slot, false)
      end
    end
    local empty = (S.tactics[slot + 1] or 0) == 0
    if slot < S.count and not empty then
      drafted = drafted + 1
    end
    side_text(S.T_Q + slot, shown and empty and VictoryRoadDeluxe.battle_bay_draft_text(S.TXT_EMPTY) or "", x, y, S.Q_SCALE)
  end
  if S.count > 0 then
    side_header(S.T_HEADER, 2, VRFW.text_fold.fill_template(VictoryRoadDeluxe.battle_bay_draft_text(S.TXT_TACTICS_HEAD),
                drafted, S.count), S.header_y)
  else
    side_text(S.T_HEADER, "")
    side_quad(S.Q_LINE + 2, 0, 0, 0, 0, S.SPR_WHITE, 0)
  end
end

-- The loadout read again and the side drawn (the screen opens, a draft is restored).
function VictoryRoadDeluxe.battle_bay_draft_side_refresh()
  VictoryRoadDeluxe.battle_bay_draft_loadout_read()
  VictoryRoadDeluxe.battle_bay_draft_side_render()
end

-- The whole side (the screen's modes but the formation step, whose strip covers it, and its quit question).
function VictoryRoadDeluxe.battle_bay_draft_side_render()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if not side_shown() then
    VictoryRoadDeluxe.battle_bay_draft_side_hide()
    return
  end
  VictoryRoadDeluxe.battle_bay_draft_side_look()
  VictoryRoadDeluxe.battle_bay_draft_panel_render()
  VictoryRoadDeluxe.battle_bay_draft_kit_render()
  VictoryRoadDeluxe.battle_bay_draft_tactics_render()
  for k = 0, #B.slots - 1 do
    side_label(k)
  end
  staff_headers()
end

function VictoryRoadDeluxe.battle_bay_draft_side_hide()
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  if B.ready[B.KIT .. ":0"] then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.KIT, 0, false)
  end
  for slot = 0, B.TACTIC_PACK - 1 do
    if B.ready[B.TACTIC .. ":" .. slot] then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.TACTIC, slot, false)
    end
  end
  for i = 0, B.N_SIDE_TXT - 1 do
    side_text(i, "")
  end
  for i = 0, B.N_SIDE_QUAD - 1 do
    side_quad(i, 0, 0, 0, 0, S.SPR_BLACK, 0)
  end
end

-- Whether `layer` is one of the side's layers (the tactic plates, the kit unit, the side texts and quads).
function VictoryRoadDeluxe.battle_bay_draft_side_layer(layer)
  local B = VictoryRoadDeluxe.battle_bay_draft
  return layer == B.TACTIC or layer == B.KIT or layer == B.SIDE_TXT or layer == B.SIDE_QUAD
end

-- An instance of the side's layers is set up: its draw priority, hidden until the side draws it.
function VictoryRoadDeluxe.battle_bay_draft_side_setup(layer, i)
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  local prio = S.PRIO
  if layer == B.SIDE_TXT then
    prio = S.PRIO_TEXT
    S.texts[i] = nil
  elseif layer == B.SIDE_QUAD then
    prio = i == S.Q_PANEL and S.PRIO_PANEL or S.PRIO_QUAD
    S.quads[i], S.spr[i] = nil, nil
  elseif layer == B.TACTIC and i >= B.TACTIC_PACK then
    prio = VictoryRoadDeluxe.battle_bay_draft_pack.CARD_PRIO
  end
  funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, layer, i, prio, true)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, i, false)
end

-- An instance of the side's layers is open: the side draws it from now on (a pack's plate waits for the pack).
function VictoryRoadDeluxe.battle_bay_draft_side_opened(layer, i)
  local B = VictoryRoadDeluxe.battle_bay_draft
  B.ready[layer .. ":" .. i] = true
  if not (layer == B.TACTIC and i >= B.TACTIC_PACK) then
    VictoryRoadDeluxe.battle_bay_draft_side_render()
  end
end

-- The side's layers open with the Draft's (and close with them: their state is forgotten).
function VictoryRoadDeluxe.battle_bay_draft_side_layers(open)
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  if open then
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, B.TACTIC)
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, B.SIDE_TXT)
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER_ARRAY@, B.SIDE_QUAD)
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, B.KIT)
  else
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, B.TACTIC)
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, B.SIDE_TXT)
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER_ARRAY@, B.SIDE_QUAD)
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, B.KIT)
    S.texts, S.quads, S.spr, S.kits, S.asked = {}, {}, {}, nil, false
  end
end

-- L1 / R1: the next owned kit (d = -1 / 1); the Draft team's own kit sits before the first owned one.
function VictoryRoadDeluxe.battle_bay_draft_kit_cycle(d)
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  local kits = VictoryRoadDeluxe.battle_bay_draft_kits()
  if #kits == 0 then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, B.SE_NG)
    return
  end
  local at = 0
  for j, kit in ipairs(kits) do
    if kit.uniform == S.kit then
      at = j
    end
  end
  at = (at + d) % (#kits + 1)
  local want = at == 0 and 0 or kits[at].uniform
  if VRFW.host.command(S.SET_KIT, want) ~= true then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, B.SE_NG)
    VictoryRoadDeluxe.battle_bay_draft_log("kit refused", want)
    return
  end
  S.kit = want
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, S.SE_MOVE)
  VictoryRoadDeluxe.battle_bay_draft_kit_render()
end

-- The first tactic slot without a tactic (0-based); nil when every slot holds one.
function VictoryRoadDeluxe.battle_bay_draft_tactic_next()
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  if S.unavailable then
    return nil
  end
  for slot = 1, S.count do
    if (S.tactics[slot] or 0) == 0 then
      return slot - 1
    end
  end
  return nil
end

-- the name of special tactic `id`, as the retail plate shows it
function VictoryRoadDeluxe.battle_bay_draft_tactic_name(id)
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  local ok, text = VRFW.host.command(S.TACTIC_INFO, id, S.TACTIC_NAME)
  if ok ~= true or type(text) ~= "number" then
    return ""
  end
  local s = VRFW.host.command(S.TEXT_OF, text, 0)
  return type(s) == "string" and s or ""
end

-- Opens the pack of tactic slot `slot` (0-based) -> true when it opened.
function VictoryRoadDeluxe.battle_bay_draft_tactic_open(slot)
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  local r = table.pack(VRFW.host.command(S.TACTIC_CANDS, slot))
  if r[1] ~= true or type(r[3]) ~= "number" or r[3] <= 0 then
    VictoryRoadDeluxe.battle_bay_draft_log("no tactic candidates for slot", slot)
    return false
  end
  local cards = {}
  for j = 0, math.min(r[3], B.N_CANDS) - 1 do
    local id, rarity = r[4 + 2 * j], r[5 + 2 * j]
    cards[j + 1] = {param = id, rarity = rarity or 0, name = VictoryRoadDeluxe.battle_bay_draft_tactic_name(id)}
  end
  for i = #cards, B.N_CANDS - 1 do
    if B.ready[B.TACTIC .. ":" .. (B.TACTIC_PACK + i)] then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, B.TACTIC, B.TACTIC_PACK + i, false)
    end
  end
  B.mode, B.tslot, B.csel = "tactics", slot, 0
  B.cands = cards
  VictoryRoadDeluxe.battle_bay_draft_pack_open("tactic", cards,
    VictoryRoadDeluxe.battle_bay_draft_round_title(B.TXT_PICK_TACTIC, slot + 1, S.count))
  VictoryRoadDeluxe.battle_bay_draft_cursor()
  VictoryRoadDeluxe.battle_bay_draft_show_guide()
  return true
end

-- A click on the tactic plates: the next tactic slot's pack, once every player is drafted (Enter on the pitch does the same).
function VictoryRoadDeluxe.battle_bay_draft_tactic_key()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.mode ~= "pitch" and B.mode ~= "start" then
    return
  end
  local slot = VictoryRoadDeluxe.battle_bay_draft_tactic_next()
  if slot == nil or VictoryRoadDeluxe.battle_bay_draft_filled() < #B.slots then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, B.SE_NG)
    if slot ~= nil then
      VictoryRoadDeluxe.battle_bay_draft_guide(VictoryRoadDeluxe.battle_bay_draft_text(B.TXT_TACTICS_LATER))
    end
    return
  end
  if VictoryRoadDeluxe.battle_bay_draft_tactic_open(slot) then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0010@ --[[decide]])
  else
    VictoryRoadDeluxe.battle_bay_draft_tactics_unavailable(slot)
    B.mode = "start"
    VictoryRoadDeluxe.battle_bay_draft_cursor()
    VictoryRoadDeluxe.battle_bay_draft_show_guide()
  end
end

-- No pack opens for tactic slot `slot` (no candidates): the remaining slots are not drafted, so Start is offered.
function VictoryRoadDeluxe.battle_bay_draft_tactics_unavailable(slot)
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  VictoryRoadDeluxe.battle_bay_draft_log("no tactic pack for slot", slot, ": the draft starts with", slot, "drafted tactic(s)")
  S.unavailable = true
  VictoryRoadDeluxe.battle_bay_draft.nextTactic = false
end

-- Enter on the tactic pack: the focused tactic taken; it flies to its plate, then the next slot's pack opens.
function VictoryRoadDeluxe.battle_bay_draft_tactic_decide()
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  local ok, id = VRFW.host.command(S.TACTIC_PICK, B.tslot, B.csel)
  if ok ~= true then
    VictoryRoadDeluxe.battle_bay_draft_log("tactic pick refused", B.tslot, B.csel)
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, B.SE_NG)
    return
  end
  S.tactics[B.tslot + 1] = id
  local x, y = VictoryRoadDeluxe.battle_bay_draft_tactic_spot(B.tslot)
  VictoryRoadDeluxe.battle_bay_draft_pack_outro(B.csel, x, y, S.tactics_scale)
  B.nextTactic = VictoryRoadDeluxe.battle_bay_draft_tactic_next() ~= nil
  B.mode = B.nextTactic and "pitch" or "start"
  B.cands = {}
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0010@ --[[decide]])
  VictoryRoadDeluxe.battle_bay_draft_cursor()
  VictoryRoadDeluxe.battle_bay_draft_show_guide()
end

-- Step: the captain's pack opens after the first formation, the next tactic pack once the last one's card has landed.
function VictoryRoadDeluxe.battle_bay_draft_side_step()
  local B = VictoryRoadDeluxe.battle_bay_draft
  if B.nextCaptain and B.pk == nil and B.mode == "pitch" and B.quitCo == nil and B.autoCo == nil then
    B.nextCaptain = false
    if VictoryRoadDeluxe.battle_bay_draft_captain_open() then
      VictoryRoadDeluxe.battle_bay_draft_cursor()
      VictoryRoadDeluxe.battle_bay_draft_show_guide()
    end
  end
  if B.nextTactic and B.pk == nil and B.mode == "pitch" and B.quitCo == nil and B.autoCo == nil then
    B.nextTactic = false
    local slot = VictoryRoadDeluxe.battle_bay_draft_tactic_next()
    if slot ~= nil and VictoryRoadDeluxe.battle_bay_draft_filled() >= #B.slots
        and not VictoryRoadDeluxe.battle_bay_draft_tactic_open(slot) then
      VictoryRoadDeluxe.battle_bay_draft_tactics_unavailable(slot)
      B.mode = "start"
      VictoryRoadDeluxe.battle_bay_draft_cursor()
      VictoryRoadDeluxe.battle_bay_draft_show_guide()
    end
  end
end

-- The pointer zones of the kit unit and the tactic plates (pitch and start).
function VictoryRoadDeluxe.battle_bay_draft_side_zones(Ptr)
  local S, B = VictoryRoadDeluxe.battle_bay_draft_side, VictoryRoadDeluxe.battle_bay_draft
  if B.ready[B.KIT .. ":0"] then
    local half = S.BOX_HALF * S.kit_scale
    Ptr.box(S.kit_x, S.kit_y, half, half, B.ZONE_KIT)
  end
  if S.count > 0 then
    local x, y = VictoryRoadDeluxe.battle_bay_draft_tactic_spot(0)
    local hw = VictoryRoadDeluxe.battle_bay_draft_pack.TACTIC_W * S.tactics_scale / 2
    local hh = VictoryRoadDeluxe.battle_bay_draft_pack.TACTIC_H * S.tactics_scale / 2
    Ptr.box(x, y + (S.count - 1) * S.tactics_dy / 2, hw, hh + (S.count - 1) * S.tactics_dy / 2, B.ZONE_TACTICS)
  end
end

-- A click on a side zone: the kit unit = the next kit, the tactic plates = the next tactic's pack.
function VictoryRoadDeluxe.battle_bay_draft_side_click(zone)
  local B = VictoryRoadDeluxe.battle_bay_draft
  if zone == B.ZONE_KIT then
    VictoryRoadDeluxe.battle_bay_draft_kit_cycle(1)
  elseif zone == B.ZONE_TACTICS then
    VictoryRoadDeluxe.battle_bay_draft_tactic_key()
  end
end

-- The team panel's tactics of the Draft team: the drafted ones over the team's own (after the retail UpdateTacticsLayer;
-- the drafted tactics are picked in slot order, so a first one means a drafted set).
function VictoryRoadDeluxe.battle_bay_draft_panel_tactics(team, left)
  local S = VictoryRoadDeluxe.battle_bay_draft_side
  if team ~= VictoryRoadDeluxe.battle_bay_draft_team() or type(UpdateTacticsCmdLayerInfo) ~= "function"
      or not VictoryRoadDeluxe.battle_bay_draft_loadout_read() or (S.tactics[1] or 0) == 0 then
    return
  end
  local layer = left and @crc:soccer08_12_tactics_cmd_left@ or @crc:soccer08_12_tactics_cmd_right@
  local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, layer)
  for i = 0, (type(n) == "number" and n or 0) - 1 do
    pcall(UpdateTacticsCmdLayerInfo, layer, i, S.tactics[i + 1] or 0)
  end
end
