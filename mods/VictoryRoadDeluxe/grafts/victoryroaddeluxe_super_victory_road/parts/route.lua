-- Super Victory Road screen, the route page (spliced into victoryroaddeluxe_super_victory_road_menu.lua at @PART_ROUTE@,
-- with the screen's locals): the run's matches as hexagons on a rising road, the camera on the match `shown.view`
-- (the current one when the page opens; Left / Right and the wheel look back at the matches already played), the road
-- fading out at both ends; the title with the 12-dot strip of the level (the boss last); the rival panel with the
-- run's difficulty, its missions so far and «¡A JUGAR!» (Accept: «Preparar equipo»). X picks another difficulty (asked:
-- the run goes back to match 1), Y opens the team dock, Select gives the run up.
do
  local P = {keys = {}}
  Pages[PAGE.route] = P

  local function Difficulties()
    return SVR.screen().difficulties
  end

  -- the art of match `k`'s hexagon and of its dot on the strip
  local function NodeArt(level, k, match)
    local state = SVR.node(level, k)
    if match.boss then
      return layout.hex_boss, layout.disc_boss
    elseif state == SVR.NODE.cleared then
      return layout.hex_won, layout.disc_won
    elseif state == SVR.NODE.current then
      return layout.hex_current, layout.disc_current
    end
    return layout.hex_locked, layout.disc_hidden
  end

  -- the title, the match line and the strip of the level's matches (the current one larger)
  local function DrawTitle(level, current, count)
    Line(Kit.format(T.route_title, LevelNumber(level), LevelTitle(level)), layout.route_title[1],
      layout.route_title[2], layout.text_large, layout.route_title_room)
    Line(Kit.format(T.match_of, current, count), layout.route_match[1], layout.route_match[2], layout.text_small)
    for k, match in ipairs(SVR.order(level).matches) do
      local _, dot = NodeArt(level, k, match)
      local size = (k == current or match.boss) and layout.strip_big or layout.strip_dot
      Art(L.mark, dot, layout.strip[1] + (k - 1) * layout.strip_pitch, layout.strip[2], size, size)
    end
  end

  -- where match `k` stands on the road (the camera's match at road_origin) and its alpha (the road fades out past
  -- road_clear matches from the camera)
  local function NodeAt(k)
    local d = k - shown.view
    local alpha = math.max(0, 1 - math.max(0, math.abs(d) - layout.road_clear) * layout.road_fade)
    return layout.road_origin[1] + d * layout.road_step[1], layout.road_origin[2] + d * layout.road_step[2], alpha
  end

  -- the dotted link from match k to match k + 1: bright once k was won
  local function DrawLink(level, k)
    local x1, y1, a1 = NodeAt(k)
    local x2, y2, a2 = NodeAt(k + 1)
    local colour = SVR.node(level, k) == SVR.NODE.cleared and layout.colour_link or layout.colour_link_dim
    for s = 1, layout.link_dots do
      local t = s / (layout.link_dots + 1)
      local x, y = x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
      Draw.fill(x - layout.link_dot / 2, y - layout.link_dot / 2, layout.link_dot, layout.link_dot, colour,
        a1 + (a2 - a1) * t)
    end
  end

  -- match `k`'s hexagon: its crest once revealed (the boss's crown, else «?», while hidden), its number above, its
  -- rival's name and won score under it (only on the fully shown part of the road)
  local function DrawNode(level, k, match)
    local x, y, alpha = NodeAt(k)
    local size = match.boss and layout.hex_boss_size or k == shown.view and layout.hex_big or layout.hex_size
    local hex = NodeArt(level, k, match)
    if k == shown.view then
      Art(L.glow, layout.hex_ring, x, y, size * layout.ring_share, size * layout.ring_share * layout.hex_tall, nil,
        alpha)
    end
    Art(L.node, hex, x, y, size, size * layout.hex_tall, nil, alpha)
    local revealed = SVR.revealed(level, k)
    if revealed then
      Draw.crest(match.emblem, x, y, size * layout.crest_share, alpha)
    elseif match.boss then
      Art(L.mark, layout.crown, x, y, size * layout.crest_share, size * layout.crest_share, nil, alpha)
    end
    Draw.zone("node:" .. k, x - size / 2, y - size / 2, size, size)
    if alpha < 1 then
      return
    end
    if not revealed and not match.boss then
      Line(Kit.text(T.unknown), x, y, layout.text_huge, nil, true)
    end
    Line(tostring(k), x - size / 2, y - size * layout.node_number_rise, layout.text_title)
    if revealed then
      local name, goals_for, goals_against = VRFW.team.name(match.team), SVR.score(level, k)
      local caption = goals_for ~= nil and Kit.format(T.name_score, name, goals_for, goals_against) or name
      Line(caption, x, y + size * layout.node_label_drop, k == shown.view and layout.text_title or layout.text_small,
        layout.road_step[1] * layout.label_room_share, true)
    end
  end

  -- the road round the camera: links first, then the hexagons
  local function DrawRoad(level)
    local matches = SVR.order(level).matches
    local first = math.max(1, shown.view - layout.road_reach)
    local last = math.min(#matches, shown.view + layout.road_reach)
    for k = first, last - 1 do
      DrawLink(level, k)
    end
    for k = first, last do
      DrawNode(level, k, matches[k])
    end
  end

  -- the rival chips: strength, element (icon and name), formation
  local function DrawChips(match, dossier)
    local e = dossier ~= nil and dossier.element or 0
    local element = VRFW.match_challenge.T.ELEMENT[e]
    local chips = {
      {T.strength, tostring(math.floor((match.strength or 0) + 0.5))},
      {T.element, element ~= nil and Kit.text(element) or "", e > 0 and string.format(layout.element_icon, e) or nil},
      {T.formation, dossier ~= nil and FormationName(dossier.formation) or ""},
    }
    for k, chip in ipairs(chips) do
      local box = Draw.at(layout.chip_box, (k - 1) * layout.chip_pitch, 0)
      Draw.box(L.plate, layout.chip_off, box)
      Line(Kit.text(chip[1]), box[1] + layout.text_margin, box[2] + layout.chip_label_drop, layout.text_tiny,
        box[3] - layout.text_margin * 2)
      local x = box[1] + layout.text_margin
      if chip[3] ~= nil then
        Art(L.icon, chip[3], x + layout.element_size / 2, box[2] + layout.chip_value_drop, layout.element_size,
          layout.element_size)
        x = x + layout.element_size + layout.text_margin / 2
      end
      Line(chip[2], x, box[2] + layout.chip_value_drop, layout.text_title, box[1] + box[3] - layout.text_margin - x)
    end
  end

  -- the difficulty tabs: the run's lit (the picked one while X picks), their pointer boxes
  local function DrawDifficulty(run)
    Line(Kit.text(T.difficulty), layout.difficulty_title[1], layout.difficulty_title[2], layout.text_small)
    for k, d in ipairs(Difficulties()) do
      local box = Draw.at(layout.difficulty_box, (k - 1) * layout.difficulty_pitch, 0)
      local lit = shown.pick > 0 and shown.pick == k or shown.pick == 0 and d.id == run.difficulty
      Draw.tab(lit and layout.tab_orange or layout.tab_grey, box, TextOf(d.title), layout.text_title)
      Draw.zone("difficulty:" .. k, box[1], box[2], box[3], box[4])
    end
  end

  -- the missions as the run stands: done, out of reach or going, how far, their reward
  local function DrawMissions(level)
    Line(Kit.text(T.so_far), layout.missions_so_far[1], layout.missions_so_far[2], layout.text_small)
    for k, mission in ipairs(level.missions) do
      if k > layout.route_missions_limit then
        break
      end
      local x, y = layout.route_mission[1], layout.route_mission[2] + (k - 1) * layout.route_mission_pitch
      local p = SVR.mission_progress(level, mission)
      local mark = p.done and layout.done_mark or p.failed and layout.disc_boss or layout.disc_hidden
      Art(L.mark, mark, x + layout.mission_mark / 2, y, layout.mission_mark, layout.mission_mark)
      local tx = x + layout.mission_mark + layout.text_margin
      Line(Draw.mission_text(mission), tx, y - layout.mission_line_rise, layout.text_small, layout.route_mission_room)
      if not p.done and p.target > 0 then
        Draw.bar(tx, y + layout.mission_bar[1], layout.mission_bar[2], layout.mission_bar[3], p.now / p.target,
          p.failed and layout.colour_bar_failed or nil)
        Line(p.failed and Kit.text(T.failed) or Kit.format(T.progress, p.now), tx + layout.mission_bar[2] +
          layout.text_margin, y + layout.mission_bar[1], layout.text_tiny)
      end
      Draw.tokens(mission.tokens, layout.route_mission_tokens, y, layout.token_size, layout.text_title)
    end
  end

  -- the panel of the current match's rival
  local function DrawPanel(level, current)
    local match = SVR.order(level).matches[current]
    Draw.box(L.plate, layout.sheet, layout.route_panel)
    if match ~= nil then
      local dossier = SVR.dossier(level, layout.key_players)[current]
      Line(Kit.text(match.boss and T.boss_next or T.next_rival), layout.rival_label[1], layout.rival_label[2],
        layout.text_small)
      Draw.crest(match.emblem, layout.rival_crest[1], layout.rival_crest[2], layout.rival_crest_size)
      Line(VRFW.team.name(match.team), layout.rival_name[1], layout.rival_name[2], layout.text_large,
        layout.rival_room)
      Line(Kit.format(T.strongest, match.level), layout.rival_line[1], layout.rival_line[2], layout.text_small,
        layout.rival_room)
      DrawChips(match, dossier)
    end
    DrawDifficulty(SVR.run(level))
    DrawMissions(level)
    Line(Kit.text(T.lose_rule), layout.lose_rule[1], layout.lose_rule[2], layout.text_tiny, layout.route_panel[3])
    Draw.button(layout.play_button, true, Kit.text(T.play), "play")
  end

  function P.draw()
    local level = ShownLevel()
    local current = CurrentNode(level)
    DrawTitle(level, current, #SVR.order(level).matches)
    DrawRoad(level)
    DrawPanel(level, current)
    Draw.held()
  end

  -- the camera looks at match `k` (only matches already reached)
  local function Look(k)
    k = math.max(1, math.min(CurrentNode(ShownLevel()), k))
    if k ~= shown.view then
      shown.view = k
      Act.sound("move")
      Act.redraw()
    end
  end

  local function Pick(k)
    k = math.max(1, math.min(#Difficulties(), k))
    if k ~= shown.pick then
      shown.pick = k
      Act.sound("move")
      Act.redraw()
    end
  end

  -- the picked difficulty: the run's own closes the pick; another is asked (the run goes back to match 1)
  local function ChangeDifficulty()
    local level, d = ShownLevel(), Difficulties()[shown.pick]
    shown.pick = 0
    if d == nil or d.id == SVR.run(level).difficulty then
      Act.redraw()
      return
    end
    Act.ask(Kit.format(T.change_ask, TextOf(d.title)), function()
      SVR.start_run(level, d.id)
      shown.view = 1
    end)
  end

  function P.keys.accept()
    if shown.pick > 0 then
      ChangeDifficulty()
    else
      Act.sound("decide")
      Act.show_page(PAGE.team)
    end
  end

  function P.keys.left()
    if shown.pick > 0 then
      Pick(shown.pick - 1)
    else
      Look(shown.view - 1)
    end
  end

  function P.keys.right()
    if shown.pick > 0 then
      Pick(shown.pick + 1)
    else
      Look(shown.view + 1)
    end
  end

  -- X: the difficulty tabs take the focus (the run's own first)
  function P.keys.x()
    local run = SVR.run(ShownLevel())
    for k, d in ipairs(Difficulties()) do
      if d.id == run.difficulty then
        shown.pick = k
      end
    end
    shown.pick = math.max(1, shown.pick)
    Act.sound("decide")
    Act.redraw()
  end

  P.keys.y = function() Act.open_dock() end

  -- Select: the run is given up (asked), back to the levels
  function P.keys.select()
    local level = ShownLevel()
    Act.ask(Kit.text(T.abandon_ask), function()
      SVR.abandon(level)
      shown.page, shown.pick = PAGE.levels, 0
    end)
  end

  function P.back()
    if shown.pick > 0 then
      shown.pick = 0
      Act.redraw()
    else
      Act.show_page(PAGE.levels)
    end
    return true
  end

  function P.footer()
    if shown.pick > 0 then
      return {{"accept", T.change}}
    end
    return {{"accept", T.prepare}, {"y", T.team}, {"x", T.change}, {"select", T.abandon}, {"r2", T.shop}}
  end

  function P.guide()
    local d = shown.pick > 0 and Difficulties()[shown.pick] or nil
    if d ~= nil then
      return TextOf(d.hint)
    end
    return Kit.text(T.look_back)
  end

  function P.enter()
    shown.view = CurrentNode(ShownLevel())
  end

  function P.click(id)
    local k = tonumber(id:match("^node:(%d+)$"))
    local d = tonumber(id:match("^difficulty:(%d+)$"))
    if id == "play" and shown.pick == 0 then
      P.keys.accept()
    elseif k ~= nil and shown.pick == 0 then
      Look(k)
    elseif d ~= nil and shown.pick > 0 then
      shown.pick = d
      ChangeDifficulty()
    end
  end

  function P.wheel(n)
    if shown.pick == 0 then
      Look(shown.view - n)
    end
  end
end
