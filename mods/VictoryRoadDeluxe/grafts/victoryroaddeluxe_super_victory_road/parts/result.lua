-- Super Victory Road screen, the result page (spliced into victoryroaddeluxe_super_victory_road_menu.lua at
-- @PART_RESULT@, with the screen's locals), once after a cleared run (shown.result = SVR.outcome of that run): the level
-- and difficulty, «¡SUPERADO!», the matches won, goals, goals let in and the boss's score, each mission (tokens won now,
-- already had, or still pending); beside it the Challenge Shop: the tokens before and after, its entries (icon, name,
-- price) and its free slots. Accept opens the shop, Back goes to the levels.
do
  local P = {keys = {}}
  Pages[PAGE.result] = P

  -- the name of item `item` (ITEM_PARAM field 0), "" when the game has none
  local function ItemName(item)
    local name = VRFW.host.command(VRFW.commands.ITEM_PARAM, item, 0)
    return type(name) == "string" and name or ""
  end

  -- the run's three numbers, each a big value over its label in a box
  local function DrawStats(r)
    local stats = {{tostring(r.scored), T.stat_goals}, {tostring(r.conceded), T.stat_conceded},
      {Kit.format(T.score, r.boss_for, r.boss_against), T.stat_boss}}
    for k, s in ipairs(stats) do
      local box = Draw.at(layout.stat_box, (k - 1) * layout.stat_pitch, 0)
      Draw.box(L.plate, layout.chip_off, box)
      Line(s[1], box[1] + box[3] / 2, box[2] + layout.stat_value_drop, layout.text_huge, box[3], true)
      Line(Kit.text(s[2]), box[1] + box[3] / 2, box[2] + layout.stat_label_drop, layout.text_small, box[3], true)
    end
  end

  -- each mission of the level: its line, then what this clear did for it
  local function DrawGains(level, r)
    local paid_now = {}
    for _, m in ipairs(r.paid or {}) do
      paid_now[m.id] = true
    end
    for k, mission in ipairs(level.missions) do
      local box = Draw.at(layout.gain_box, 0, (k - 1) * layout.gain_pitch)
      Draw.box(L.plate, paid_now[mission.id] and layout.chip_on or layout.chip_off, box)
      Line(Draw.mission_text(mission), box[1] + layout.text_margin, box[2] + box[4] / 2, layout.text_small,
        box[3] - layout.gain_room)
      local right = box[1] + box[3] - layout.gain_room + layout.text_margin
      if paid_now[mission.id] then
        Draw.coin(right + layout.token_size / 2, box[2] + box[4] / 2, layout.token_size)
        Line(Kit.format(T.plus, mission.tokens), right + layout.token_size * 1.2, box[2] + box[4] / 2,
          layout.text_large)
      else
        Line(Kit.text(SVR.paid(level, mission) and T.had or T.pending), right, box[2] + box[4] / 2, layout.text_small,
          layout.gain_room - layout.text_margin * 2)
      end
    end
  end

  -- the shop's entries and free slots, in a grid
  local function DrawShop(r)
    Draw.box(L.plate, layout.sheet, layout.shop_panel)
    Line(Kit.text(T.spend), layout.shop_label[1], layout.shop_label[2], layout.text_small)
    Line(Kit.text(T.shop), layout.shop_title[1], layout.shop_title[2], layout.text_huge, layout.shop_panel[3])
    Draw.coin(layout.shop_tokens[1], layout.shop_tokens[2], layout.token_size)
    Line(Kit.format(T.tokens_move, r.tokens_before, r.tokens_after), layout.shop_tokens[1] + layout.token_size,
      layout.shop_tokens[2], layout.text_large)
    local entries = SVR.screen().shop_entries
    for k = 1, layout.shop_slots do
      local col, line = (k - 1) % layout.shop_columns, math.floor((k - 1) / layout.shop_columns)
      local box = Draw.at(layout.shop_slot, col * layout.shop_pitch[1], line * layout.shop_pitch[2])
      local cx, e = box[1] + box[3] / 2, entries[k]
      Draw.box(L.plate, e ~= nil and layout.card or layout.chip_off, box)
      if e ~= nil then
        local idx = Kit.slot(L.item)
        if idx ~= nil then
          Kit.item_icon(L.item, idx, e.item, cx, box[2] + layout.shop_icon_drop, layout.shop_icon, layout.shop_icon)
        end
        Line(ItemName(e.item), cx, box[2] + layout.shop_name_drop, layout.text_small, box[3] - layout.text_margin * 2,
          true)
        Draw.tokens(e.price, cx - layout.token_size, box[2] + layout.shop_price_drop, layout.token_size,
          layout.text_large)
      else
        Line(Kit.text(T.free_slot), cx, box[2] + box[4] / 2, layout.text_small, box[3] - layout.text_margin * 2, true)
      end
    end
  end

  function P.draw()
    local r, level = shown.result, ShownLevel()
    if r == nil or level == nil then
      return
    end
    Line(Kit.format(T.result_line, LevelNumber(level), LevelTitle(level), DifficultyTitle(r.difficulty)),
      layout.result_line[1], layout.result_line[2], layout.text_title)
    Line(Kit.text(T.cleared), layout.result_title[1], layout.result_title[2], layout.text_giant)
    Line(Kit.format(T.won_line, r.matches, r.matches), layout.result_won[1], layout.result_won[2], layout.text_large)
    DrawStats(r)
    DrawGains(level, r)
    DrawShop(r)
  end

  P.keys.accept = function() Act.open_shop() end

  function P.back()
    Act.show_page(PAGE.levels)
    return true
  end

  function P.footer()
    return {{"accept", T.buy}}
  end

  function P.guide()
    return Kit.text(T.back_levels)
  end
end
