-- Super Victory Road screen, the levels page (spliced into victoryroaddeluxe_super_victory_road_menu.lua at @PART_LEVELS@,
-- with the screen's locals): the focused level's boss side, the level rows, the focused level's missions. Accept on a
-- level with a run enters its route; on one without a run the difficulty medals are picked (Left / Right, Accept starts
-- the run; Back cancels). Y opens the Challenge Shop.
do
  local P = {keys = {}}
  Pages[PAGE.levels] = P

  local function Difficulties()
    return SVR.screen().difficulties
  end

  -- the boss side: its back (background pass), the boss tag, the level's name and line, the boss team's crest
  local function DrawBoss(level)
    local view = SVR.order(level)
    Draw.box(L.back, layout.boss_back_art, layout.boss_back)
    Draw.tab(layout.tab_red, layout.boss_tag, Kit.format(T.boss_tag, LevelNumber(level)), layout.text_small)
    Line(LevelTitle(level), layout.boss_name[1], layout.boss_name[2], layout.text_huge, layout.boss_room)
    Line(Kit.format(T.boss_line, #view.matches, SVR.rival_level(level)), layout.boss_info[1], layout.boss_info[2],
      layout.text_small, layout.boss_room)
    local boss = view.matches[#view.matches]
    if boss ~= nil and boss.boss then
      Draw.crest(boss.emblem, layout.boss_crest[1], layout.boss_crest[2], layout.boss_crest_size)
    end
  end

  -- the difficulty medals of row `i` (its box `box`): lit once cleared there, or while picked; their pointer boxes on
  -- the focused row
  local function DrawMedals(i, level, box)
    for k, d in ipairs(Difficulties()) do
      local x = box[1] + layout.row_medal[1] + (k - 1) * layout.medal_pitch
      local y = box[2] + layout.row_medal[2]
      local picked = i == shown.card and shown.pick == k
      if picked then
        Art(L.glow, layout.ring, x, y, layout.medal_size * layout.ring_share, layout.medal_size * layout.ring_share)
      end
      Draw.medal(d, x, y, layout.medal_size, picked or SVR.cleared(level, d.id))
      Line(TextOf(d.title), x, y + layout.medal_size * layout.medal_title_drop, layout.text_tiny,
        layout.medal_pitch, true)
      if i == shown.card then
        Draw.zone("medal:" .. k, x - layout.medal_size / 2, y - layout.medal_size / 2, layout.medal_size,
          layout.medal_size)
      end
    end
  end

  -- row `i`: its plate (focused or not), its number tab, its title and line, a level's run progress and medals
  local function DrawRow(i, box)
    local row, focused = rows[i], i == shown.card
    Draw.box(L.plate, focused and layout.card_focus or layout.card, box)
    local tab = Draw.at(layout.row_tab, box[1], box[2])
    Draw.box(L.plate, row.level == nil and layout.tab_grey or focused and layout.tab_orange or layout.tab_cyan, tab)
    Line(Kit.text(T.level_label), tab[1] + layout.row_tab_label[1], tab[2] + layout.row_tab_label[2], layout.text_tiny)
    Line(string.format("%02d", i), tab[1] + layout.row_tab_number[1], tab[2] + layout.row_tab_number[2],
      layout.text_huge)
    local tx, ty = box[1] + layout.row_title[1], box[2] + layout.row_title[2]
    if row.level == nil then
      Line(Kit.text(T.locked), tx, ty, layout.text_large, layout.row_room)
      Line(TextOf(row.upcoming.title), tx, box[2] + layout.row_line[2], layout.text_small, layout.row_room)
    else
      local level = row.level
      Line(LevelTitle(level), tx, ty, layout.text_large, layout.row_room)
      if level.subtitle ~= "" then
        Line(Kit.format(VRFW.ids.crc32(level.subtitle), #level.rivals, SVR.rival_level(level)), tx,
          box[2] + layout.row_line[2], layout.text_small, layout.row_room)
      end
      local won, total = SVR.progress(level)
      local bar = Draw.at(layout.row_bar, box[1], box[2])
      Draw.bar(bar[1], bar[2], bar[3], bar[4], total > 0 and won / total or 0)
      Line(Kit.format(T.count, won, total), bar[1] + bar[3] + layout.text_margin, bar[2] + bar[4] / 2,
        layout.text_tiny)
      DrawMedals(i, level, box)
    end
    Draw.zone("row:" .. i, box[1], box[2], box[3], box[4])
  end

  -- the focused level's missions: its title line, then one card each (the reward, or «Conseguida» once paid)
  local function DrawMissions(level)
    local _, total = SVR.rewards(level)
    Line(Kit.format(T.missions_header, LevelNumber(level), total), layout.missions_title[1], layout.missions_title[2],
      layout.text_small)
    for k, mission in ipairs(level.missions) do
      if k > layout.missions_limit then
        break
      end
      local box = Draw.at(layout.mission_box, (k - 1) * layout.mission_pitch, 0)
      local paid = SVR.paid(level, mission)
      Draw.box(L.plate, paid and layout.chip_on or layout.chip_off, box)
      Line(Draw.mission_text(mission), box[1] + layout.text_margin, box[2] + layout.mission_text_drop,
        layout.text_small, box[3] - layout.text_margin * 2)
      local y = box[2] + box[4] - layout.mission_reward_rise
      if paid then
        Art(L.mark, layout.done_mark, box[1] + layout.text_margin + layout.token_size / 2, y, layout.token_size,
          layout.token_size)
        Line(Kit.text(T.done), box[1] + layout.text_margin + layout.token_size * 1.2, y, layout.text_small)
      else
        Draw.tokens(mission.tokens, box[1] + layout.text_margin + layout.token_size / 2, y, layout.token_size,
          layout.text_large)
      end
    end
  end

  function P.draw()
    local level = ShownLevel()
    if level ~= nil then
      DrawBoss(level)
      DrawMissions(level)
    end
    for i = shown.top, math.min(#rows, shown.top + layout.row_limit - 1) do
      DrawRow(i, Draw.at(layout.row_box, 0, (i - shown.top) * layout.row_pitch))
    end
    Draw.held()
  end

  -- the focus moves to row `i` (kept on screen); the boss model follows
  local function Focus(i)
    i = math.max(1, math.min(#rows, i))
    if i == shown.card then
      return
    end
    shown.card = i
    shown.top = math.max(math.min(shown.top, i), i - layout.row_limit + 1)
    Act.sound("move")
    Act.show_models()
    Act.redraw()
  end

  -- the medal picked moves by `step`
  local function Pick(step)
    local k = math.max(1, math.min(#Difficulties(), shown.pick + step))
    if k ~= shown.pick then
      shown.pick = k
      Act.sound("move")
      Act.redraw()
    end
  end

  -- Accept: a coming level refuses; a picked medal starts the run at it; a level with a run enters its route; one
  -- without a run opens the medals (the hardest one cleared picked, else the first)
  function P.keys.accept()
    local level = ShownLevel()
    if level == nil or #Difficulties() == 0 then
      Act.sound("buzzer")
      return
    end
    if shown.pick > 0 then
      SVR.start_run(level, Difficulties()[shown.pick].id)
      Act.sound("decide")
      Act.show_page(PAGE.route)
    elseif SVR.run(level).next > 0 then
      Act.sound("decide")
      Act.show_page(PAGE.route)
    else
      shown.pick = 1
      Act.sound("decide")
      Act.redraw()
    end
  end

  function P.keys.up()
    if shown.pick == 0 then
      Focus(shown.card - 1)
    end
  end

  function P.keys.down()
    if shown.pick == 0 then
      Focus(shown.card + 1)
    end
  end

  function P.keys.left()
    if shown.pick > 0 then
      Pick(-1)
    end
  end

  function P.keys.right()
    if shown.pick > 0 then
      Pick(1)
    end
  end

  P.keys.y = function() Act.open_shop() end

  -- Back closes the medals; otherwise the mode is left
  function P.back()
    if shown.pick > 0 then
      shown.pick = 0
      Act.redraw()
      return true
    end
    return false
  end

  function P.footer()
    if shown.pick > 0 then
      return {{"accept", T.start}}
    end
    return {{"accept", T.enter}, {"y", T.shop}}
  end

  -- the picked difficulty's hint, else what Accept does
  function P.guide()
    local d = shown.pick > 0 and Difficulties()[shown.pick] or nil
    if d ~= nil then
      return TextOf(d.hint)
    end
    return Kit.text(T.pick)
  end

  function P.enter()
    shown.pick = 0
  end

  function P.hover(id)
    local i = tonumber(id:match("^row:(%d+)$"))
    local k = tonumber(id:match("^medal:(%d+)$"))
    if i ~= nil and shown.pick == 0 then
      Focus(i)
    elseif k ~= nil and shown.pick > 0 then
      Pick(k - shown.pick)
    end
  end

  -- a click on the focused row or a medal is its Accept; on another row it focuses it
  function P.click(id)
    local i = tonumber(id:match("^row:(%d+)$"))
    local k = tonumber(id:match("^medal:(%d+)$"))
    if k ~= nil then
      shown.pick = k
      P.keys.accept()
    elseif i ~= nil and i == shown.card then
      P.keys.accept()
    elseif i ~= nil and shown.pick == 0 then
      Focus(i)
    end
  end

  function P.wheel(n)
    if shown.pick == 0 then
      Focus(shown.card - n)
    end
  end
end
