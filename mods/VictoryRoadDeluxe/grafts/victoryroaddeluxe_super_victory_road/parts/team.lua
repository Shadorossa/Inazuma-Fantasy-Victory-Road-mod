-- Super Victory Road screen, «Preparar equipo» (spliced into victoryroaddeluxe_super_victory_road_menu.lua at
-- @PART_TEAM@, with the screen's locals), always shown before a match: the active team drawn as the team dock draws it
-- (VRFW.lineup: the pitch with the starters, the bench beside it), the players the next match's squad rule refuses
-- greyed; the panel: both teams' strength, the crests the level's rule lets play, the refusal, the club's cards (only
-- those that may play, or all with X; L1 / R1 their pages) and «¡A JUGAR!», lit only for a valid team. Accept picks a
-- player of the team, then the club card that takes his place (the game's own swap, kept); Y fills every refused place
-- automatically (SVR.auto_fill).
do
  local P = {keys = {}}
  Pages[PAGE.team] = P
  local AREA = {team = "team", bank = "bank", play = "play"}
  -- the page's state: the judged team (SVR.team), the club's cards shown (SVR.bank), the team's strength, whether all
  -- cards are shown, the bank page, the focus (area, index), the team member picked for a swap (his dock place)
  local tm = {team = nil, bank = {}, strength = 0, all = false, page = 1, area = AREA.team, i = 1, picked = nil}

  -- the team's members the page draws, in dock order: the starters, then the bench the lineup shows
  local function Members()
    local out = {}
    for _, m in ipairs(tm.team ~= nil and tm.team.members or {}) do
      if m.place ~= nil or (m.position >= layout.bench_first and m.position < layout.bench_first + layout.bench_count) then
        out[#out + 1] = m
      end
    end
    table.sort(out, function(a, z) return a.position < z.position end)
    return out
  end

  local function BankPages()
    return math.max(1, math.ceil(#tm.bank / layout.bank_count))
  end

  -- the club card at slot `j` of the shown bank page, or nil
  local function BankCard(j)
    return tm.bank[(tm.page - 1) * layout.bank_count + j]
  end

  -- the team and the club read again (a swap, the dock, the filter)
  local function Refresh()
    local level = ShownLevel()
    tm.team = SVR.team(level)
    tm.bank = tm.team ~= nil and SVR.bank(level, tm.team, tm.all) or {}
    tm.strength = tm.team ~= nil and SVR.strength(tm.team) or 0
    tm.page = math.max(1, math.min(BankPages(), tm.page))
  end

  -- where card instance `inst` stands on the screen (its root, screen px), or nil
  local function CardAt(inst)
    local x, y = VRFW.host.menu_command(VRFW.commands.LAYER_GLOBAL_POSITION, VRFW.lineup.CARD, inst)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    return x, -y
  end

  -- a focus ring round card `inst` (tinted `colour`), with its pointer box under `id`
  local function Ring(inst, size, colour, id)
    local x, y = CardAt(inst)
    if x == nil then
      return
    end
    if colour ~= nil then
      Art(L.glow, layout.ring, x, y, size * layout.ring_share, size * layout.ring_share, colour)
    end
    if id ~= nil then
      Draw.zone(id, x - size / 2, y - size / 2, size, size)
    end
  end

  -- the lineup: the starters on the pitch, the bench beside it, the refused players greyed
  local function DrawLineup(team)
    local starters, bench = {}, {}
    for _, m in ipairs(team.members) do
      local p = {handle = m.handle, position = m.position, level = m.level, captain = m.handle == team.captain_handle}
      if m.place ~= nil then
        starters[#starters + 1] = p
      elseif m.position >= layout.bench_first and m.position < layout.bench_first + layout.bench_count then
        bench[#bench + 1] = p
      end
    end
    VRFW.lineup.show({formation = team.formation, uniform = team.uniform, starters = starters,
      x = layout.team_pitch[1], y = -layout.team_pitch[2], scale = layout.team_pitch_scale,
      card_scale = layout.team_card_scale, priority = layout.team_priority, formation_name = FormationName(team.formation),
      bench = {members = bench, x = layout.team_bench[1], y = -layout.team_bench[2], step = layout.team_bench_step,
        scale = layout.team_bench_scale}})
    for k, m in ipairs(Members()) do
      VRFW.player_card.grey(VRFW.lineup.CARD, m.position, m.offender)
      local focused = tm.area == AREA.team and tm.i == k
      local colour = m.position == tm.picked and layout.colour_picked or focused and WHITE or nil
      Ring(m.position, layout.team_card_size, colour, "member:" .. k)
    end
  end

  -- the club's cards of the shown page (instances bank_first..), greyed when they may not play; a page without cards
  -- says so
  local function DrawBank()
    Line(Kit.text(tm.all and T.bench_all or T.bench_valid), layout.bank_title[1], layout.bank_title[2],
      layout.text_small)
    Line(Kit.format(T.count, tm.page, BankPages()), layout.bank_page[1], layout.bank_page[2], layout.text_small)
    for j = 1, layout.bank_count do
      local inst, p = layout.bank_first + j - 1, BankCard(j)
      local x, y = layout.bank_card[1] + (j - 1) * layout.bank_pitch, layout.bank_card[2]
      if p ~= nil and VRFW.player_card.draw_owned(VRFW.lineup.CARD, inst, p.handle, x, y, layout.bank_size, {main_member = false}) then
        VRFW.player_card.grey(VRFW.lineup.CARD, inst, not p.valid)
        if tm.area == AREA.bank and tm.i == j then
          Art(L.glow, layout.ring, x, y, layout.bank_size * layout.ring_share, layout.bank_size * layout.ring_share)
        end
        Draw.zone("bank:" .. j, x - layout.bank_size / 2, y - layout.bank_size / 2, layout.bank_size, layout.bank_size)
      else
        VRFW.paint.show(VRFW.lineup.CARD, inst, false)
      end
    end
    if #tm.bank == 0 then
      Line(Kit.text(T.bench_empty), layout.bank_card[1], layout.bank_card[2], layout.text_small, layout.team_room)
    end
  end

  -- both strengths and the bar between them
  local function DrawStrength(match)
    local own, rival = tm.strength, match ~= nil and match.strength or 0
    Line(Kit.text(T.strength), layout.strength_title[1], layout.strength_title[2], layout.text_small)
    local bar = layout.strength_bar
    Line(tostring(math.floor(own + 0.5)), bar[1], bar[2] - layout.strength_number_rise, layout.text_large)
    Line(tostring(math.floor(rival + 0.5)), bar[1] + bar[3] - layout.strength_number_room, bar[2] -
      layout.strength_number_rise, layout.text_large)
    Draw.bar(bar[1], bar[2], bar[3], bar[4], own + rival > 0 and own / (own + rival) or 0.5, layout.colour_own)
  end

  -- the crests of the teams whose players the level's squad rule lets the player field (any version)
  local function DrawAllowed(level)
    Line(Kit.text(T.allowed), layout.allowed_title[1], layout.allowed_title[2], layout.text_small, layout.team_room)
    for k, emblem in ipairs(level.allowed or {}) do
      local col, line = (k - 1) % layout.allowed_columns, math.floor((k - 1) / layout.allowed_columns)
      Draw.crest(emblem, layout.allowed_first[1] + col * layout.allowed_pitch[1],
        layout.allowed_first[2] + line * layout.allowed_pitch[2], layout.allowed_size)
    end
  end

  function P.draw()
    local level = ShownLevel()
    local run, match = SVR.run(level), SVR.next_match(level)
    Draw.tab(layout.tab_blue, layout.team_title_tab, Kit.text(T.team_title), layout.text_large)
    Line(Kit.format(T.team_line, LevelNumber(level), CurrentNode(level), DifficultyTitle(run.difficulty)),
      layout.team_line[1], layout.team_line[2], layout.text_small)
    Draw.box(L.plate, layout.sheet, layout.team_panel)
    DrawStrength(match)
    DrawAllowed(level)
    local team = tm.team
    if team ~= nil then
      DrawLineup(team)
      if team.offenders > 0 then
        Line(Kit.format(team.offenders == 1 and T.offender_one or T.offender_many, team.offenders), layout.alert[1],
          layout.alert[2], layout.text_small, layout.team_room)
      end
    end
    DrawBank()
    local ok = team ~= nil and team.ok
    local text = ok and Kit.text(T.play) or Kit.format((team ~= nil and team.offenders == 1) and T.change_one or
      T.change_many, team ~= nil and team.offenders or 0)
    Draw.button(layout.team_play, ok, text, "play")
    if tm.area == AREA.play then
      local b = layout.team_play
      Art(L.glow, layout.ring, b[1] + b[3] / 2, b[2] + b[4] / 2, b[3] * layout.button_ring_share, b[4] *
        layout.button_ring_share)
    end
  end

  -- the focus moves to (area, i); an area without anything to focus is skipped in the direction `step`
  local function Focus(area, i)
    local counts = {[AREA.team] = #Members(), [AREA.bank] = math.min(layout.bank_count, #tm.bank -
      (tm.page - 1) * layout.bank_count), [AREA.play] = 1}
    if counts[area] <= 0 then
      return false
    end
    tm.area, tm.i = area, math.max(1, math.min(counts[area], i))
    Act.sound("move")
    Act.redraw()
    return true
  end

  local ORDER = {AREA.team, AREA.bank, AREA.play}

  -- up / down: the next area that has something to focus
  local function Step(step)
    local at = 1
    for k, area in ipairs(ORDER) do
      if area == tm.area then
        at = k
      end
    end
    local k = at + step
    while ORDER[k] ~= nil do
      if Focus(ORDER[k], tm.i) then
        return
      end
      k = k + step
    end
  end

  -- turns the bank's page by `step` (wrapping)
  local function Turn(step)
    local pages = BankPages()
    if pages <= 1 then
      return
    end
    tm.page = (tm.page - 1 + step) % pages + 1
    if tm.area == AREA.bank then
      tm.i = 1
    end
    Act.sound("move")
    Act.redraw()
  end

  -- a team member picked, then a club card: the swap (refused by the game: a notice)
  local function Choose()
    if tm.area == AREA.team then
      local m = Members()[tm.i]
      tm.picked = m ~= nil and m.position or nil
      Act.sound("decide")
      if not Focus(AREA.bank, 1) then
        Act.redraw()
      end
    elseif tm.area == AREA.bank then
      local p = BankCard(tm.i)
      if tm.picked == nil or p == nil then
        Act.sound("buzzer")
        return
      end
      local ok = SVR.swap(tm.team, tm.picked, p.handle)
      tm.picked = nil
      if not ok then
        Act.notice(Kit.text(T.swap_refused))
        return
      end
      Act.sound("decide")
      Refresh()
      tm.area, tm.i = AREA.team, 1
      Act.redraw()
    elseif tm.team ~= nil and tm.team.ok then
      Act.play()
    else
      Act.sound("buzzer")
    end
  end

  P.keys.accept = Choose
  P.keys.up = function() Step(-1) end
  P.keys.down = function() Step(1) end

  function P.keys.left()
    if tm.area == AREA.bank and tm.i == 1 then
      Turn(-1)
    else
      Focus(tm.area, tm.i - 1)
    end
  end

  function P.keys.right()
    local last = math.min(layout.bank_count, #tm.bank - (tm.page - 1) * layout.bank_count)
    if tm.area == AREA.bank and tm.i >= last then
      Turn(1)
    else
      Focus(tm.area, tm.i + 1)
    end
  end

  -- X: all the club's cards, or only those that may play
  function P.keys.x()
    tm.all, tm.page = not tm.all, 1
    Refresh()
    Act.sound("decide")
    Act.redraw()
  end

  -- Y: every refused place takes the best valid card of its position
  function P.keys.y()
    if tm.team == nil or SVR.auto_fill(ShownLevel(), tm.team) == 0 then
      Act.sound("buzzer")
      return
    end
    Act.sound("decide")
    Refresh()
    Act.redraw()
  end

  P.keys.l1 = function() Turn(-1) end
  P.keys.r1 = function() Turn(1) end

  -- Back drops a pick; otherwise back to the route
  function P.back()
    if tm.picked ~= nil then
      tm.picked = nil
      Act.redraw()
    else
      Act.show_page(PAGE.route)
    end
    return true
  end

  function P.footer()
    local accept = tm.area == AREA.play and T.play or T.swap
    return {{"accept", accept}, {"x", tm.all and T.show_valid or T.show_all}, {"y", T.auto_fill}, {"l1", T.pages}}
  end

  function P.guide()
    return Kit.text(tm.picked ~= nil and T.pick_card or T.pick_player)
  end

  function P.enter()
    tm.all, tm.page, tm.area, tm.i, tm.picked = false, 1, AREA.team, 1, nil
    Refresh()
  end

  P.resume = Refresh

  -- a lineup layer that opens lost its placement: the next Step draws the page again
  function P.lineup_opened(layer)
    if layer == VRFW.lineup.FRAME or layer == VRFW.lineup.CARD then
      state.dirty = true
    end
  end

  function P.hover(id)
    local k = tonumber(id:match("^member:(%d+)$"))
    local j = tonumber(id:match("^bank:(%d+)$"))
    if k ~= nil and not (tm.area == AREA.team and tm.i == k) then
      Focus(AREA.team, k)
    elseif j ~= nil and not (tm.area == AREA.bank and tm.i == j) then
      Focus(AREA.bank, j)
    elseif id == "play" and tm.area ~= AREA.play then
      Focus(AREA.play, 1)
    end
  end

  function P.click(id)
    P.hover(id)
    Choose()
  end

  function P.wheel(n)
    Turn(-n)
  end
end
