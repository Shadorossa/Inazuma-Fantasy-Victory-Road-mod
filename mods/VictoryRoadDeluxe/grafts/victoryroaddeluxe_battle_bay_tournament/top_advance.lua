-- Top menu part
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

function VictoryRoadDeluxe.battle_bay_tournament_tree_show(page, animate)
  VRFW.bracket.show(page, { host = VictoryRoadDeluxe.battle_bay_tournament_host.menu, view = VictoryRoadDeluxe.battle_bay_tournament.VIEW,
    animate = animate == true })
end

function VictoryRoadDeluxe.battle_bay_tournament_tree_hide(why)
  VRFW.bracket.hide(why)
end

-- Round results, every match on one page as scoreboard rows
VictoryRoadDeluxe.battle_bay_tournament.RES = { GAP = 20, BOX_W = 64, BOX_W_PEN = 128, BOX_H = 0.74, PITCH_MAX = 84, FILL = 0.84, DIGIT_PRIO = 553 }
function VictoryRoadDeluxe.battle_bay_tournament_draw_results(v)
  local G, Rr = VictoryRoadDeluxe.battle_bay_tournament.G, VictoryRoadDeluxe.battle_bay_tournament.RES
  local rows = v.rows or {}
  local n = #rows
  if n == 0 then
    return
  end
  local pitch = math.min(Rr.PITCH_MAX, (G.BOTTOM - G.TOP) / n)
  local s = math.min(G.SCALE_MAX, pitch * Rr.FILL / G.PLATE_H)
  local top = (G.TOP + G.BOTTOM) / 2 - pitch * n / 2
  local pw = G.PLATE_W * s
  local bh = G.PLATE_H * s * Rr.BOX_H
  local scores = {}
  for t, r in ipairs(rows) do
    local y = top + pitch * (t - 0.5)
    local xa = G.CX - Rr.GAP / 2 - pw
    local xb = G.CX + Rr.GAP / 2
    if r.a and (r.a.team or 0) ~= 0 then
      VictoryRoadDeluxe.battle_bay_tournament_plate(r.a, xa, y, s, false, false)
    end
    if r.b and (r.b.team or 0) ~= 0 then
      VictoryRoadDeluxe.battle_bay_tournament_plate(r.b, xb, y, s, true, false)
    end
    -- Shows the league calendar and results.
    if v.fmt == "league" then
      if r.a and r.a.me then
        VictoryRoadDeluxe.battle_bay_tournament_focus(xa, y, s, false)
      elseif r.b and r.b.me then
        VictoryRoadDeluxe.battle_bay_tournament_focus(xb, y, s, true)
      end
    end
    scores[#scores + 1] = r.done and (VictoryRoadDeluxe.battle_bay_tournament_score({ ga = r.ga, gb = r.gb, pa = r.pa, pb = r.pb }) .. (r.et and "*" or ""))
      or "-"
    if r.done then
      for side = 1, 2 do
        local g = side == 1 and r.ga or r.gb
        local pk = side == 1 and r.pa or r.pb
        local txt = tostring(g or 0)
        local bw = Rr.BOX_W * s
        if (r.pa or 0) + (r.pb or 0) > 0 then
          txt = string.format("%d (%d)", g or 0, pk or 0)
          bw = Rr.BOX_W_PEN * s
        elseif r.et then
          txt = txt .. "*"
        end
        local look = "even"
        if r.w ~= 0 then
          look = r.w == side and "win" or "lose"
        end
        local bx = side == 1 and (G.CX - Rr.GAP / 2 - bw / 2 - 4) or (G.CX + Rr.GAP / 2 + bw / 2 + 4)
        -- Digit sprites (draw white, winner yellow-orange, loser light blue)
        local N = VictoryRoadDeluxe.battle_bay_tournament.NUM
        local style = look == "win" and "gold" or (look == "lose" and "blue" or "white")
        local h = bh * N.BOX_FILL
        local T = VictoryRoadDeluxe.battle_bay_tournament
        T.font = T.font or VRFW.number_sprites.font({ prefix = "vrfw_bracket_d_", width = N.W, height = N.H, advance = N.ADV })
        local parts = VRFW.number_sprites.parts(T.font, {}, g or 0, style, h)
        if (r.pa or 0) + (r.pb or 0) > 0 then
          VRFW.number_sprites.parts(T.font, parts, pk or 0, style, h * N.PEN_S, true)
        elseif r.et then
          VRFW.number_sprites.mark(T.font, parts, "et", h * N.PEN_S)
        end
        VictoryRoadDeluxe.battle_bay_tournament_glyphs(parts, bx, y, Rr.DIGIT_PRIO)
      end
    end
  end
  -- Log the scores this page shows, once per draw.
  VictoryRoadDeluxe.battle_bay_tournament_log("results page: " .. #rows .. " match(es): " .. table.concat(scores, "  "))
end

-- Group and league tables are drawn on one page by the display-only child menu victoryroaddeluxe_battle_bay_groups_menu
VictoryRoadDeluxe.battle_bay_tournament.GM = {
  MENU = @crc:victoryroaddeluxe_battle_bay_groups_menu@,
  child = nil,
}

function VictoryRoadDeluxe.battle_bay_tournament_groups_child()
  local GM = VictoryRoadDeluxe.battle_bay_tournament.GM
  GM.child = GM.child or VRFW.child_menu.host(GM.MENU, { prefix = "victoryroaddeluxe_battle_bay_groups_", label = "groups menu",
    log = function(...) VictoryRoadDeluxe.battle_bay_tournament_log("groups menu:", ...) end })
  return GM.child
end

-- Shows the group page.
function VictoryRoadDeluxe.battle_bay_tournament_groups_show(page)
  VictoryRoadDeluxe.battle_bay_tournament_groups_child().show(page, VictoryRoadDeluxe.battle_bay_tournament_host.menu)
end

-- Closes the child menu (another page shown, or the overlay closed).
function VictoryRoadDeluxe.battle_bay_tournament_groups_hide()
  VictoryRoadDeluxe.battle_bay_tournament_groups_child().hide("the overlay left the group page")
end

-- Every Step of this host
function VictoryRoadDeluxe.battle_bay_tournament_groups_step()
  VictoryRoadDeluxe.battle_bay_tournament_groups_child().step()
end

function VictoryRoadDeluxe.battle_bay_tournament_title(v)
  local t = v.title or {}
  local key = t.key or ""
  if key == "md" or key == "groups" or key == "groups_md" then
    return VictoryRoadDeluxe.battle_bay_tournament_text_value(key, t.n or 0)
  end
  if v.kind == "league" or v.kind == "hub" or v.kind == "scorers" or v.kind == "squad" or v.kind == "fixtures"
    or v.calendar then
    -- League page titles carry the matchday
    local s = t.m and VRFW.bracket.text_value2(VictoryRoadDeluxe.battle_bay_tournament_text(key), t.n or 0, t.m) or ((t.n or 0) > 0 and VictoryRoadDeluxe.battle_bay_tournament_text_value(key, t.n) or VictoryRoadDeluxe.battle_bay_tournament_text(key))
    if (v.page_count or 1) > 1 then
      s = string.format("%s  (%d/%d)", s, v.page_n or 1, v.page_count)
    end
    return s
  end
  if key == "" then
    return VictoryRoadDeluxe.battle_bay_tournament_text("mode_tournament")
  end
  return VictoryRoadDeluxe.battle_bay_tournament_text(key)
end

-- Text key for the run's format
function VictoryRoadDeluxe.battle_bay_tournament_run_key(key, league)
  return league and (key .. "_league") or key
end

function VictoryRoadDeluxe.battle_bay_tournament_outcome(v)
  if v.outcome == "champion" then
    return VictoryRoadDeluxe.battle_bay_tournament_text(VictoryRoadDeluxe.battle_bay_tournament_run_key("champion", v.fmt == "league"))
  end
  if v.outcome == "out" and v.place and v.place.stage == "league" then
    return VictoryRoadDeluxe.battle_bay_tournament_text_value("out_league", v.place.pos or 0)
  end
  if v.outcome == "out" and v.place then
    if v.place.stage == "groups" then
      return VictoryRoadDeluxe.battle_bay_tournament_text("out_groups")
    end
    return VictoryRoadDeluxe.battle_bay_tournament_text("out_ko_" .. tostring(v.place.from_end or 1))
  end
  return ""
end

-- Champion screen, first page of an ended run
VictoryRoadDeluxe.battle_bay_tournament.CH = { EMB_S = 3.4, EMB_Y = 520, NAME_Y = 760, NAME_S = 1.3, BANNER_Y = 230, BANNER_S = 2.2, CROWN_Y = 330,
  CROWN_S = 2.2, DUR = 0.6, SLIDE = 700, TXT_BANNER = 0, TXT_NAME = 1 }
function VictoryRoadDeluxe.battle_bay_tournament_champion_layout(p)
  local G, C, L, H = VictoryRoadDeluxe.battle_bay_tournament.G, VictoryRoadDeluxe.battle_bay_tournament.C, VictoryRoadDeluxe.battle_bay_tournament.L, VictoryRoadDeluxe.battle_bay_tournament.CH
  local e = 1 - (1 - math.min(1, p)) ^ 3
  -- The plate's crest slot sits 22 ..
  local s = math.max(0.05, H.EMB_S * e)
  local i = VictoryRoadDeluxe.battle_bay_tournament.ROW_CHAMP
  funcLuaMenuCommand(C.SCALE, L.row_l, s, s, 1, i)
  funcLuaMenuCommand(C.POS, L.row_l, G.CX - 56 * s, -H.EMB_Y, 0, i)
  -- The banner slides in from the left
  local bx = G.CX - H.SLIDE * (1 - e)
  funcLuaMenuCommand(C.POS, L.txt, bx, -H.BANNER_Y, 0, H.TXT_BANNER)
  funcLuaMenuCommand(C.SCALE, L.txt, H.NAME_S * e, H.NAME_S * e, 1, H.TXT_NAME)
  local cs = H.CROWN_S * e
  funcLuaMenuCommand(C.SCALE, L.icon, G.CROWN_W * cs / G.Q, G.CROWN_H * cs / G.Q, 1, 0)
end

function VictoryRoadDeluxe.battle_bay_tournament_champion_text(i, str, x, y, scale)
  local C, L = VictoryRoadDeluxe.battle_bay_tournament.C, VictoryRoadDeluxe.battle_bay_tournament.L
  VRFW.bracket.take(VictoryRoadDeluxe.battle_bay_tournament_state, L.txt, i)
  funcLuaMenuCommand(C.VISIBLE, L.txt, i, true)
  funcLuaMenuCommand(C.POS, L.txt, x, -y, 0, i)
  funcLuaMenuCommand(C.SCALE, L.txt, scale, scale, 1, i)
  funcLuaMenuCommand(C.TEXT_STYLE, L.txt, i, VictoryRoadDeluxe.battle_bay_tournament.TXT_ON, VictoryRoadDeluxe.battle_bay_tournament.STYLE_TXT)
  funcLuaMenuCommand(C.TEXT, L.txt, VictoryRoadDeluxe.battle_bay_tournament.TXT_ON, str, i)
  funcLuaMenuCommand(C.TEXT, L.txt, VictoryRoadDeluxe.battle_bay_tournament.TXT_OFF, "", i)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L.txt, VictoryRoadDeluxe.battle_bay_tournament.TXT_ON, true, i)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L.txt, VictoryRoadDeluxe.battle_bay_tournament.TXT_OFF, false, i)
end

function VictoryRoadDeluxe.battle_bay_tournament_champion_open(v)
  local C, L, H, G = VictoryRoadDeluxe.battle_bay_tournament.C, VictoryRoadDeluxe.battle_bay_tournament.L, VictoryRoadDeluxe.battle_bay_tournament.CH, VictoryRoadDeluxe.battle_bay_tournament.G
  VictoryRoadDeluxe.battle_bay_tournament_state.view, VictoryRoadDeluxe.battle_bay_tournament_state.page = v, v.page
  VictoryRoadDeluxe.battle_bay_tournament_state.champ = { t = 0, team = v.champion }
  VictoryRoadDeluxe.battle_bay_tournament_state.champ_done = true
  pcall(VictoryRoadDeluxe.battle_bay_tournament_tree_hide, "the champion screen")
  pcall(VictoryRoadDeluxe.battle_bay_tournament_groups_hide)
  VictoryRoadDeluxe.battle_bay_tournament_begin()
  -- Shows the crest.
  local i = VRFW.bracket.take(VictoryRoadDeluxe.battle_bay_tournament_state, L.row_l, VictoryRoadDeluxe.battle_bay_tournament.ROW_CHAMP)
  funcLuaMenuCommand(C.VISIBLE, L.row_l, i, true)
  for _, m in pairs(VictoryRoadDeluxe.battle_bay_tournament.PLATE) do
    funcLuaMenuCommand(C.MESH_VISIBLE, L.row_l, m, false, i)
  end
  funcLuaMenuCommand(C.TEXT_VISIBLE, L.row_l, VictoryRoadDeluxe.battle_bay_tournament.TXT_ON, false, i)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L.row_l, VictoryRoadDeluxe.battle_bay_tournament.TXT_OFF, false, i)
  funcLuaMenuCommand(C.PRIM_COLOR, L.row_l, i, VictoryRoadDeluxe.battle_bay_tournament.MESH_EMBLEM, 1, 1, 1)
  VictoryRoadDeluxe.battle_bay_tournament_alpha(L.row_l, i, 1)
  VRFW.team.emblem(L.row_l, i, v.champion, VictoryRoadDeluxe.battle_bay_tournament_state.emb)
  VictoryRoadDeluxe.battle_bay_tournament_champion_text(H.TXT_BANNER, VictoryRoadDeluxe.battle_bay_tournament_text("champion_banner"), G.CX, H.BANNER_Y, H.BANNER_S)
  VictoryRoadDeluxe.battle_bay_tournament_champion_text(H.TXT_NAME, VRFW.team.name(v.champion), G.CX, H.NAME_Y, H.NAME_S)
  VictoryRoadDeluxe.battle_bay_tournament_quad(L.icon, VictoryRoadDeluxe.battle_bay_tournament.SPR_CROWN, G.CX, H.CROWN_Y, G.CROWN_W * H.CROWN_S, G.CROWN_H * H.CROWN_S, { 1, 1, 1 })
  VictoryRoadDeluxe.battle_bay_tournament_end()
  VictoryRoadDeluxe.battle_bay_tournament_champion_layout(0)
  pcall(VictoryRoadDeluxe.battle_bay_tournament_host.title, VictoryRoadDeluxe.battle_bay_tournament_text(VictoryRoadDeluxe.battle_bay_tournament_run_key("champion", v.fmt == "league")))
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
  VictoryRoadDeluxe.battle_bay_tournament_log(string.format("champion screen: team %s (%s)", VRFW.ids.hex_text(v.champion),
    v.outcome == "champion" and "the player" or "a CPU team"))
  return true
end

-- Entrance animation from Step, timed by frame time (Step runs faster than 60 / s in menus).
function VictoryRoadDeluxe.battle_bay_tournament_champion_step()
  local ch = VictoryRoadDeluxe.battle_bay_tournament_state.champ
  if not ch or ch.t >= VictoryRoadDeluxe.battle_bay_tournament.CH.DUR then
    return
  end
  local dt = VRFW.host.command(VRFW.commands.FRAME_SECONDS)
  if type(dt) ~= "number" or dt <= 0 or dt > 0.5 then
    dt = 1 / 60
  end
  ch.t = ch.t + dt
  VictoryRoadDeluxe.battle_bay_tournament_champion_layout(ch.t / VictoryRoadDeluxe.battle_bay_tournament.CH.DUR)
end

-- View kinds drawn by the group-stage child menu.
VictoryRoadDeluxe.battle_bay_tournament_group_page_kinds = { groups = true, league = true, hub = true, scorers = true, squad = true, fixtures = true }
function VictoryRoadDeluxe.battle_bay_tournament_group_page_kind(kind)
  return VictoryRoadDeluxe.battle_bay_tournament_group_page_kinds[kind] == true
end

function VictoryRoadDeluxe.battle_bay_tournament_draw(page, animate)
  local v = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.VIEW, page or -1)
  if type(v) ~= "table" or v.kind == "none" then
    VictoryRoadDeluxe.battle_bay_tournament_log("view unavailable", tostring(v))
    return false
  end
  VRFW.team.plays_sets(v.team_sets)
  -- A finished tournament opens on its champion first (once per overlay opening).
  VictoryRoadDeluxe.battle_bay_tournament_state.champ = nil
  if (v.champion or 0) ~= 0 and (v.outcome or "") ~= "" and not VictoryRoadDeluxe.battle_bay_tournament_state.champ_done and (page == nil or page < 0) then
    local shown = VictoryRoadDeluxe.battle_bay_tournament_champion_open(v)
    pcall(VictoryRoadDeluxe.battle_bay_tournament_host.guide, true)
    return shown
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.view, VictoryRoadDeluxe.battle_bay_tournament_state.page = v, v.page
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_zones = nil
  VictoryRoadDeluxe.battle_bay_tournament_begin()
  local ok, err = pcall(function()
    if v.kind == "results" then
      VictoryRoadDeluxe.battle_bay_tournament_draw_results(v)
    end
  end)
  if not ok then
    VictoryRoadDeluxe.battle_bay_tournament_log("draw error", tostring(err))
  end
  VictoryRoadDeluxe.battle_bay_tournament_end()
  -- Group and league standings pages draw in the child menu, the tree page in the bracket screen.
  if VictoryRoadDeluxe.battle_bay_tournament_group_page_kind(v.kind) then
    VictoryRoadDeluxe.battle_bay_tournament_groups_show(v.page)
  else
    VictoryRoadDeluxe.battle_bay_tournament_groups_hide()
  end
  if v.kind == "tree" then
    VictoryRoadDeluxe.battle_bay_tournament_tree_show(v.page, animate)
  else
    VictoryRoadDeluxe.battle_bay_tournament_tree_hide("the overlay left the tree page")
  end
  -- Log what this draw placed, and the view's fields when it placed nothing.
  local u = VictoryRoadDeluxe.battle_bay_tournament_state.used or {}
  local L = VictoryRoadDeluxe.battle_bay_tournament.L
  local placed = (u[L.row_l] or 0) + (u[L.row_r] or 0) + (u[L.line] or 0) + (u[L.txt] or 0)
  local keys = {}
  if placed == 0 then
    for k, x in pairs(v) do
      keys[#keys + 1] = tostring(k) .. ":" .. type(x) .. (type(x) == "table" and ("#" .. #x) or "")
    end
  end
  if VictoryRoadDeluxe.battle_bay_tournament_group_page_kind(v.kind) or v.kind == "tree" then
    keys = {}
  end
  VictoryRoadDeluxe.battle_bay_tournament_log(string.format("bracket drawn n=%d on %s (kind %s, rounds %s; plates %d+%d, lines %d, texts %d)%s%s",
    placed, VictoryRoadDeluxe.battle_bay_tournament_host.name, tostring(v.kind), tostring(v.rounds), u[L.row_l] or 0, u[L.row_r] or 0, u[L.line] or 0,
    u[L.txt] or 0, v.kind == "groups" and (" groups " .. #(v.groups or {}) .. " in victoryroaddeluxe_battle_bay_groups_menu")
      or (v.kind == "league" and (" standings " .. #(v.standings or {}) .. " rows in victoryroaddeluxe_battle_bay_groups_menu")
      or (v.kind == "tree" and " in vrfw_bracket_menu" or "")),
    #keys > 0 and (" view: " .. table.concat(keys, " ")) or ""))
  -- Sets the header title.
  local title = VictoryRoadDeluxe.battle_bay_tournament_title(v)
  local tail = VictoryRoadDeluxe.battle_bay_tournament_outcome(v)
  if tail ~= "" then
    title = title .. "  ·  " .. tail
  end
  pcall(VictoryRoadDeluxe.battle_bay_tournament_host.title, title)
  pcall(VictoryRoadDeluxe.battle_bay_tournament_host.guide, true)
  return true
end

-- Hides the background's character-art logo under the bracket (the stadium picture stays)
VictoryRoadDeluxe.battle_bay_tournament.BG_BB = @crc:vs01_00_p2_background_bb_stadium@
VictoryRoadDeluxe.battle_bay_tournament.BG_BB_LOGO = @crc:_bg_logo_bb01@
function VictoryRoadDeluxe.battle_bay_tournament_bg_logo(show)
  if VictoryRoadDeluxe.battle_bay_tournament_host.menu == VictoryRoadDeluxe.battle_bay_tournament.TOP then
    VRFW.host.menu_command(VictoryRoadDeluxe.battle_bay_tournament.C.MESH_VISIBLE, VictoryRoadDeluxe.battle_bay_tournament.BG_BB, VictoryRoadDeluxe.battle_bay_tournament.BG_BB_LOGO, show, 0)
  end
end

function VictoryRoadDeluxe.battle_bay_tournament_open(page)
  if VictoryRoadDeluxe.battle_bay_tournament_state.open then
    return VictoryRoadDeluxe.battle_bay_tournament_draw(page)
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.open = true
  VictoryRoadDeluxe.battle_bay_tournament_state.emb = {}
  VictoryRoadDeluxe.battle_bay_tournament_state.prio = {}
  local H = VictoryRoadDeluxe.battle_bay_tournament_host
  VictoryRoadDeluxe.battle_bay_tournament_switch_layers(H.close, false)
  VictoryRoadDeluxe.battle_bay_tournament_show_layers(H.hide, false)
  VictoryRoadDeluxe.battle_bay_tournament_bg_logo(false)
  for _, l in ipairs(H.lists or {}) do
    funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, l, false)
  end
  -- The bracket keeps the menu's own background (not closed, no band, no stadium).
  local G = VictoryRoadDeluxe.battle_bay_tournament.G
  local sy = (G.BG_BOTTOM - G.BG_TOP) / G.BG_H
  funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.C.SCALE, VictoryRoadDeluxe.battle_bay_tournament.L.bg, 1, sy, 1, 0)
  funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.C.POS, VictoryRoadDeluxe.battle_bay_tournament.L.bg, 0, -(G.BG_TOP - G.BG_Y * sy), 0, 0)
  VictoryRoadDeluxe.battle_bay_tournament_state.strip = {}
  -- Every pool instance (open with the menu, hidden at its setup) stays hidden until a page draws it.
  VictoryRoadDeluxe.battle_bay_tournament_each_instance(VictoryRoadDeluxe.battle_bay_tournament_hide)
  -- The input anchor is a button object
  funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.C.POS, VictoryRoadDeluxe.battle_bay_tournament.ANCHOR, -4000, 4000, 0, 0)
  funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.C.VISIBLE, VictoryRoadDeluxe.battle_bay_tournament.ANCHOR, 0, false)
  VictoryRoadDeluxe.battle_bay_tournament_focus_anchor()
  VictoryRoadDeluxe.battle_bay_tournament_state.focus_watch = 0
  if not VictoryRoadDeluxe.battle_bay_tournament_draw(page) then
    VictoryRoadDeluxe.battle_bay_tournament_close()
    return false
  end
  pcall(VictoryRoadDeluxe.battle_bay_tournament_diag, "open")
  return true
end

-- Logs diagnostics.
function VictoryRoadDeluxe.battle_bay_tournament_diag(when)
  local parts = {}
  for k, l in pairs(VictoryRoadDeluxe.battle_bay_tournament.L) do
    local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, l)
    local open = funcLuaMenuCommand(@crc:CMND_IS_OPEN_LAYER@, l, 0, VictoryRoadDeluxe.battle_bay_tournament_host.menu)
    local vis = VRFW.host.menu_command(@crc:CMND_IS_LAYER_VISIBLE@ --[[is visible]], l, 0)
    local gx, gy = VRFW.host.menu_command(@crc:CMND_GET_LAYER_GLOBAL_POS@ --[[global pos]], l, 0)
    parts[#parts + 1] = string.format("%s n=%s open0=%s vis0=%s pos0=%s,%s used=%s", k, tostring(n), tostring(open),
      tostring(vis), tostring(gx), tostring(gy), tostring(VictoryRoadDeluxe.battle_bay_tournament_state.used and VictoryRoadDeluxe.battle_bay_tournament_state.used[l]))
  end
  local v = VictoryRoadDeluxe.battle_bay_tournament_state.view or {}
  VictoryRoadDeluxe.battle_bay_tournament_log(string.format("bracket %s on %s: kind %s page %s | %s", when, VictoryRoadDeluxe.battle_bay_tournament_host.name, tostring(v.kind),
    tostring(v.page), table.concat(parts, "; ")))
end

function VictoryRoadDeluxe.battle_bay_tournament_close()
  -- Log the view's open / close state.
  VictoryRoadDeluxe.battle_bay_tournament_log("overlay closing on " .. tostring(VictoryRoadDeluxe.battle_bay_tournament_host.name) .. ": page " .. tostring(VictoryRoadDeluxe.battle_bay_tournament_state.page) .. ", group page menu " ..
    (VictoryRoadDeluxe.battle_bay_tournament_groups_child().open() and "open" or "not open"))
  VictoryRoadDeluxe.battle_bay_tournament_state.champ, VictoryRoadDeluxe.battle_bay_tournament_state.champ_done = nil, false
  VictoryRoadDeluxe.battle_bay_tournament_groups_hide()   -- the group-stage child menu
  VictoryRoadDeluxe.battle_bay_tournament_tree_hide("the overlay closed")
  VictoryRoadDeluxe.battle_bay_tournament_each_instance(function(l, i)
    funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.C.VISIBLE, l, i, false)
  end)
  VictoryRoadDeluxe.battle_bay_tournament_state.emb = {}
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, VictoryRoadDeluxe.battle_bay_tournament.ANCHOR, false)
  VictoryRoadDeluxe.battle_bay_tournament_state.open = false
  local H = VictoryRoadDeluxe.battle_bay_tournament_host
  VictoryRoadDeluxe.battle_bay_tournament_switch_layers(H.close, true)
  VictoryRoadDeluxe.battle_bay_tournament_show_layers(H.hide, true)
  VictoryRoadDeluxe.battle_bay_tournament_bg_logo(true)
  H.header()
  -- Refreshes the badge.
  if H.name == "bb_stadium_top_menu" then
    pcall(OnSetupLayer, VictoryRoadDeluxe.battle_bay_tournament.BADGE, 0)
  end
  H.refocus()
  VictoryRoadDeluxe.battle_bay_tournament_state.focus_watch = nil
  pcall(H.guide, false)
end

-- The input anchor takes the keys.
VictoryRoadDeluxe.battle_bay_tournament.FOCUS_SETTLE = 120
function VictoryRoadDeluxe.battle_bay_tournament_focus_anchor()
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, VictoryRoadDeluxe.battle_bay_tournament.ANCHOR, true)
  funcLuaMenuCommand(VRFW.commands.FOCUS_SET, VictoryRoadDeluxe.battle_bay_tournament.ANCHOR, 0, true)
end

-- From Step after an opening
function VictoryRoadDeluxe.battle_bay_tournament_focus_watch()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  S.focus_watch = S.focus_watch + 1
  local has = funcLuaMenuCommand(@crc:CMND_IS_CTRL_FOCUS_ACTIVE@, VictoryRoadDeluxe.battle_bay_tournament.ANCHOR) == true
  if has then
    if S.focus_watch > 1 then
      VictoryRoadDeluxe.battle_bay_tournament_log("overlay keys: the anchor holds the focus after " .. S.focus_watch .. " Step(s)")
    end
    S.focus_watch = nil
    return
  end
  if S.focus_watch >= VictoryRoadDeluxe.battle_bay_tournament.FOCUS_SETTLE then
    VictoryRoadDeluxe.battle_bay_tournament_log("overlay keys: the anchor never reported its focus in " .. VictoryRoadDeluxe.battle_bay_tournament.FOCUS_SETTLE ..
      " Steps (a decide on any layer is still the overlay's Enter)")
    S.focus_watch = nil
    return
  end
  VictoryRoadDeluxe.battle_bay_tournament_focus_anchor()
end

-- Round results show once, right after the match
VictoryRoadDeluxe.battle_bay_tournament_results_page = 20

-- Bracket page of a view
function VictoryRoadDeluxe.battle_bay_tournament_bracket_page_of(v)
  if v.home_page ~= nil then
    return v.home_page
  end
  local first
  for _, p in ipairs(v.pages or {}) do
    if p < VictoryRoadDeluxe.battle_bay_tournament_results_page then
      if p == 0 then
        return 0
      end
      first = first or p
    end
  end
  return first
end

function VictoryRoadDeluxe.battle_bay_tournament_entry_page()
  local v = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.VIEW, -1)
  if type(v) ~= "table" or v.kind ~= "results" then
    return -1
  end
  if (v.champion or 0) ~= 0 and (v.outcome or "") ~= "" then
    return -1
  end
  return VictoryRoadDeluxe.battle_bay_tournament_bracket_page_of(v) or -1
end

function VictoryRoadDeluxe.battle_bay_tournament_turn(d)
  local v = VictoryRoadDeluxe.battle_bay_tournament_state.view
  if not v or not v.pages then
    return
  end
  -- From a bracket page the results page is skipped when turning pages.
  local pages = {}
  for _, p in ipairs(v.pages) do
    if p < VictoryRoadDeluxe.battle_bay_tournament_results_page or (VictoryRoadDeluxe.battle_bay_tournament_state.page or 0) >= VictoryRoadDeluxe.battle_bay_tournament_results_page then
      pages[#pages + 1] = p
    end
  end
  if #pages < 2 then
    return
  end
  local k = 1
  for i, p in ipairs(pages) do
    if p == VictoryRoadDeluxe.battle_bay_tournament_state.page then
      k = i
    end
  end
  k = (k - 1 + d) % #pages + 1
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
  VictoryRoadDeluxe.battle_bay_tournament_draw(pages[k])
end

-- The rounds that have a name, counted from the final (VictoryRoadDeluxe.battle_bay_tournament_round_<n> texts).
local NAMED_ROUNDS = 6

-- Shows the next match's round on Discord: a knockout round by its name, else the matchday.
local function ShowRoundOnDiscord()
  local info = VictoryRoadDeluxe.battle_bay_tournament_info()
  local round = tonumber(info.next_round) or 0
  if info.next_stage == "ko" and round >= 1 and round <= NAMED_ROUNDS then
    local ok, name = pcall(funcLuaCommand, VRFW.commands.VRFW_TEXT_GET, "VictoryRoadDeluxe.battle_bay_tournament_round_" .. round)
    if ok and type(name) == "string" and name ~= "" then
      VRFW.discord.status("battle_bay", "battle_bay_round", name)
      return
    end
  end
  if round >= 1 then
    VRFW.discord.status("battle_bay", "battle_bay_matchday", round)
  end
end

-- The player's next match simulated (the League hub's «Simulate», a walkover): the screen a played match opens on shows it.
-- Answers whether it was.
function VictoryRoadDeluxe.battle_bay_tournament_sim_next()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  local r = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.SIM)
  if type(r) ~= "table" or not r.ok then
    VictoryRoadDeluxe.battle_bay_tournament_log("match not simulated:", type(r) == "table" and tostring(r.why) or "no answer")
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
    return false
  end
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
  VictoryRoadDeluxe.battle_bay_tournament_log("match simulated:", r.gf, r.ga, r.event)
  S.hub, S.hub_focus = nil, nil
  VictoryRoadDeluxe.battle_bay_tournament_groups_hide()
  if not VictoryRoadDeluxe.battle_bay_tournament_draw(-1) then
    VictoryRoadDeluxe.battle_bay_tournament_close()
  end
  return true
end

-- What the player is told about a match PREPARE refused, by its `why`.
local REFUSED_TEXT = { lineup = "lineup_missing", walkover = "walkover" }

-- A match PREPARE refused: the player is told why, and the match of a rival that is no team of the game now is recorded.
-- Answers whether its results show now.
local function refused(prep)
  local why = type(prep) == "table" and prep.why or nil
  VictoryRoadDeluxe.battle_bay_tournament_log("next match: not prepared:", type(prep) == "table" and tostring(why) or "busy")
  if REFUSED_TEXT[why] == nil then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
    return false
  end
  VictoryRoadDeluxe.battle_bay_tournament_window(VictoryRoadDeluxe.battle_bay_tournament_id(REFUSED_TEXT[why]))
  return why == "walkover" and VictoryRoadDeluxe.battle_bay_tournament_sim_next()
end

-- Enter on the next match: `play_next` in the menu's coroutine, once however often Enter comes while it runs.
function VictoryRoadDeluxe.battle_bay_tournament_play_start()
  if not VictoryRoadDeluxe.battle_bay_tournament_state.playing then
    VictoryRoadDeluxe.battle_bay_tournament_state.co = coroutine.create(VictoryRoadDeluxe.battle_bay_tournament_play_next)
  end
end

-- Gives the lent match back: the game did not take it.
local function not_started()
  VictoryRoadDeluxe.battle_bay_tournament_state.lent = nil
  VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.UNLOAD)
  VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT, "")
  VictoryRoadDeluxe.battle_bay_play_run_sets("a run's match not started")
end

-- Starts the player's next match, or with `watched` (a row of the view's `watch`) that match of other teams to watch.
-- Answers true when no match starts and its results show instead (a walkover).
local function start_match(watched)
  -- Write the tournament's match into the campaign block (CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_PREPARE).
  local place = watched and { watched.group, watched.index } or {}
  local prep = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.PREPARE, table.unpack(place))
  if type(prep) ~= "table" or not prep.ok then
    return refused(prep)
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.lent = true
  ShowRoundOnDiscord()
  VictoryRoadDeluxe.battle_bay_play_run_sets("a run's match")
  VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT, prep.rules or "")
  -- the run's settings for this match (graft victoryroaddeluxe_battle_bay_draft, run_match.lua; none for an older run)
  VictoryRoadDeluxe.battle_bay_run_match(prep.settings)
  VictoryRoadDeluxe.battle_bay_tournament_close()
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
  local ret = funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_run_match_ids.NEXT_MATCH)
  VictoryRoadDeluxe.battle_bay_tournament_log("next match requested", tostring(ret), prep.rules or "")
  if not ret then
    not_started()
  else
    VictoryRoadDeluxe.battle_bay_tournament_state.lent = nil
    -- The host's mark for the way back.
    pcall(VictoryRoadDeluxe.battle_bay_tournament_host.before_match)
    if type(BrightFadeAllMenu) == "function" then
      BrightFadeAllMenu(@crc:fade_menu_encount_campaign@, true)
    end
    funcLuaCommand(VRFW.commands.SCENE_END_WAIT --[[the scene end wait, seconds]], 0.5)
    if VictoryRoadDeluxe.battle_bay_tournament_host.menu ~= @crc:soccer_top_menu@ then
      funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament_host.menu, true)
    end
    funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, @crc:soccer_top_menu@)
  end
end

-- `start_match`, one at a time (the League hub's Play and Enter on a page may both ask).
function VictoryRoadDeluxe.battle_bay_tournament_play_next(watched)
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  if S.playing then
    return false
  end
  S.playing = true
  local ok, answer = pcall(start_match, watched)
  S.playing = false
  if not ok then
    if S.lent then
      not_started()
    end
    error(answer, 0)
  end
  return answer
end

-- The open matches of other teams the shown view lists (scripts: view_model.lua V.watchable).
local function watch_list()
  local v = VictoryRoadDeluxe.battle_bay_tournament_state.view
  return v and v.watch or {}
end

-- Whether «Watch a match» works on the shown page: not over the champion screen, nor inside the League hub, whose
-- dashboard has its own prompt and action.
function VictoryRoadDeluxe.battle_bay_tournament_can_watch()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  return not S.hub and not S.champ and #watch_list() > 0
end

-- The footer prompt of «Watch a match».
function VictoryRoadDeluxe.battle_bay_tournament_watch_prompt()
  return { text = VictoryRoadDeluxe.battle_bay_tournament_id("hub_watch"), icon = VictoryRoadDeluxe.battle_bay_tournament_id("key_watch"),
    command = @crc:CMD_FUNC1@, offset = 0 }
end

-- The window that lists the open matches of the round, in a coroutine. Answers the picked one; nil on Back or when the
-- round has none.
function VictoryRoadDeluxe.battle_bay_tournament_watch_pick()
  local list, rows = watch_list(), {}
  for i, match in ipairs(list) do
    rows[i] = { label = tostring(VRFW.team.name(match.a)) .. " - " .. tostring(VRFW.team.name(match.b)) }
  end
  if #rows == 0 then
    return nil
  end
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
  local pick = VRFW.list_panel.show({ frame = "message", title = VictoryRoadDeluxe.battle_bay_tournament_text("watch_title"), rows = rows,
    focus = 1, marked = 0, buttons = { VictoryRoadDeluxe.battle_bay_tournament_id("hub_watch"), VRFW.menu_keys.TEXT_BACK } })
  return pick ~= nil and list[pick] or nil
end

-- «Watch a match» on a page outside the League hub: the list and the picked match, in the menu's coroutine.
function VictoryRoadDeluxe.battle_bay_tournament_watch_start()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  if S.co ~= nil or S.playing or VRFW.bracket.busy() or not VictoryRoadDeluxe.battle_bay_tournament_can_watch() then
    return
  end
  S.co = coroutine.create(function()
    local match = VictoryRoadDeluxe.battle_bay_tournament_watch_pick()
    if match ~= nil then
      VictoryRoadDeluxe.battle_bay_tournament_play_next(match)
    end
  end)
end

function VictoryRoadDeluxe.battle_bay_tournament_on_enter()
  -- Enter during the bracket advance ends it at once.
  if VRFW.bracket.busy() then
    VRFW.bracket.skip()
    VictoryRoadDeluxe.battle_bay_tournament_log("bracket advance: skipped")
    return
  end
  -- The league hub dashboard waits for its side menu action.
  if VictoryRoadDeluxe.battle_bay_tournament_hub_key("enter") or VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_key("enter") then
    return
  end
  -- A league hub section page
  if VictoryRoadDeluxe.battle_bay_tournament_state.section then
    VictoryRoadDeluxe.battle_bay_tournament_state.section = false
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@)
    return
  end
  if VictoryRoadDeluxe.battle_bay_tournament_state.champ then
    -- Shows the champion screen.
    VictoryRoadDeluxe.battle_bay_tournament_state.champ = nil
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
    local v = VictoryRoadDeluxe.battle_bay_tournament_state.view or {}
    VictoryRoadDeluxe.battle_bay_tournament_draw(v.home_page or (v.pages and v.pages[#v.pages]) or 0, true)
    return
  end
  local v = VictoryRoadDeluxe.battle_bay_tournament_state.view or {}
  -- A running league's results after a match
  if v.fmt == "league" and (v.outcome or "") == "" and not VictoryRoadDeluxe.battle_bay_tournament_state.hub and VictoryRoadDeluxe.battle_bay_tournament_state.co == nil then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
    VictoryRoadDeluxe.battle_bay_tournament_state.co = coroutine.create(VictoryRoadDeluxe.battle_bay_tournament_league_hub)
    return
  end
  -- Results page after a match
  if v.kind == "results" then
    local p = VictoryRoadDeluxe.battle_bay_tournament_bracket_page_of(v)
    if p ~= nil then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      VictoryRoadDeluxe.battle_bay_tournament_draw(p, true)
      VictoryRoadDeluxe.battle_bay_tournament_log("results -> bracket page", p)
      return
    end
  end
  if v.watching then
    -- Handles an eliminated player.
    local r = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.STEP)
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
    if type(r) == "table" and r.event == "step" then
      VictoryRoadDeluxe.battle_bay_tournament_draw(-1)
      return
    end
  end
  if v.outcome ~= nil and v.outcome ~= "" then
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.CLOSE)
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
    VictoryRoadDeluxe.battle_bay_tournament_close()
    return
  end
  if (v.next or 0) ~= 0 then
    VictoryRoadDeluxe.battle_bay_tournament_play_start()
    return
  end
  VictoryRoadDeluxe.battle_bay_tournament_close()
end
