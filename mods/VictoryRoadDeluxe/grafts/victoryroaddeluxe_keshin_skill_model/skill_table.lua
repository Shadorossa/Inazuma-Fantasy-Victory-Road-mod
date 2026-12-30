-- ability_list_menu: what a move with levels gives at each one, a table over the level row of the move panel (owner
-- 2026-12-28, mockup F:/IEVR/Guias/boceto_pasivas_tecnica_A2.png), [panel.table]. At the top when the move's passive
-- acts, with a mark in the menus' contrast colour, and under it the sentences of what the move does the same at every
-- level; then a column over each level's box: the level's mark and each thing it gives, its number big and what it
-- changes small under it. The column of the player's level has a lighter background and a line in the menus' contrast
-- colour at its foot. Under the columns, in the same box, a lighter strip with what each level takes (owner 2026-12-30,
-- mockup F:/IEVR/Guias/boceto_mejoras_y_precio_juntos.png, A; the icons and numbers are level_box.lua's).
-- What it says comes from CMND_VICTORYROADDELUXE_HISSATSU_LEVEL_EFFECTS (level_box.lua reads it). Nothing is cut: the
-- texts of the top, and those of each column, get smaller together until they fit (VictoryRoadDeluxe.panel_draw.whole).
-- Drawn with panel_draw.lua over the band's plate (skill_panel.lua) when the card shows a move, never per frame.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_table = VictoryRoadDeluxe.skill_table or {}
do
  local T = VictoryRoadDeluxe.skill_table
  local G = @TABLE@
  local D = VictoryRoadDeluxe.panel_draw
  local OWNER = "table"

  -- The top: the condition and the sentences, down from y `top`; answers where it ends.
  local function draw_top(list, left, top, width)
    local room = width - 2 * G.pad - G.mark - G.mark_gap
    local blocks, said = {}, { list.title }
    for _, line in ipairs(list.lines) do
      said[#said + 1] = line
    end
    for i, text in ipairs(said) do
      blocks[i] = { text = text, px = (i == 1 and list.title ~= nil) and G.title_px or G.line_px, room = room }
    end
    local y = top + G.pad_top
    if #blocks == 0 then
      return y
    end
    local fitted, tall = D.whole(blocks, G.top_height)
    D.quad(D.contrast(G.mark_role), left + G.pad, y, G.mark, tall)
    for i, block in ipairs(fitted) do
      y = D.lines(block, left + G.pad + G.mark + G.mark_gap, y, 0, i == 1 and G.role or G.role_dim)
    end
    return y + G.gap
  end

  -- What level `row` gives, in the column `width` px wide from `x`, between y `top` and `bottom`.
  local function draw_column(row, x, width, top, bottom)
    local middle = (top + bottom) / 2
    local logo = D.width_of(row.logo, G.logo_px)
    local logo_px = G.logo_px * math.min(1, G.logo / math.max(1, logo))
    D.text(row.logo, x + G.column_pad + G.logo / 2, middle, logo_px, 0.5, G.role)
    if #row.values == 0 then
      return
    end
    -- the things it gives side by side, `columns` a row
    local columns = math.min(#row.values, G.columns)
    local rows = math.ceil(#row.values / columns)
    local left = x + G.column_pad + G.logo + G.logo_gap
    local room = (x + width - G.column_pad - left - (columns - 1) * G.value_gap) / columns
    local height = (bottom - top) / rows
    local function blocks_of(value, share)
      local blocks = {}
      if value.amount ~= "" then
        blocks[1] = { text = value.amount, px = G.amount_px * share, room = room }
      end
      if value.name ~= "" then
        blocks[#blocks + 1] = { text = value.name, px = G.name_px * share, room = room }
      end
      return blocks
    end
    -- one size for the whole column: the one its longest thing needs
    local share = 1
    for _, value in ipairs(row.values) do
      local blocks = blocks_of(value, 1)
      local fitted = D.whole(blocks, height)
      share = math.min(share, #blocks > 0 and fitted[1].size / blocks[1].px or 1)
    end
    for i, value in ipairs(row.values) do
      local column, line = (i - 1) % columns, math.floor((i - 1) / columns)
      local fitted, tall = D.whole(blocks_of(value, share), height)
      local y = top + (line + 0.5) * height - tall / 2
      for k, block in ipairs(fitted) do
        y = D.lines(block, left + column * (room + G.value_gap), y, 0,
          k == 1 and value.amount ~= "" and G.role or G.role_dim)
      end
    end
  end

  --- Where level_box.lua writes what a level takes: `at` px right of its column's left, under what it gives, in role `role`.
  T.strip = { at = G.column_pad + G.logo + G.logo_gap, role = G.role }

  -- The strip under the columns, from y `top` to `bottom`, in one piece per column so that the lines between them, at
  -- `lines`, stay free; the player's column `shown` ends in a line of the contrast colour.
  local function draw_strip(count, lines, left, right, top, bottom, shown)
    for i = 1, count do
      local x = i > 1 and lines[i] + G.separator or left
      local wide = (lines[i + 1] or right) - x
      local foot = i == shown and G.strip.line or 0
      D.quad(G.strip.role, x, top, wide, bottom - top - foot)
      if foot > 0 then
        D.quad(D.contrast(G.mark_role), x, bottom - foot, wide, foot)
      end
    end
  end

  --- Shows table `list` ({ title, lines, [i] = { logo, values } }) on the plate of layer `plate`, its top left at `left`,
  --- `top` (px of a 1920 x 1080 screen, y down) and `width` px wide; column i stands over the level box whose left is
  --- `boxes.left(i)` px from there and `boxes.width` px wide; `shown` = the player's column (0 = none); `strip` px of the plate under the table are the strip's.
  function T.show(list, plate, left, top, width, boxes, shown, strip)
    D.start(OWNER, plate, 0, function()
      local from = draw_top(list, left, top, width)
      local to = top + G.height - G.pad_bottom
      local foot = top + G.height + strip - G.strip.edge
      local lines = {}
      for i, row in ipairs(list) do
        local x = left + boxes.left(i)
        if i == shown then
          D.quad(G.shown_role, x + G.shown_inset, from, boxes.width - 2 * G.shown_inset, to - from)
        end
        if i > 1 then
          lines[i] = (x + left + boxes.left(i - 1) + boxes.width - G.separator) / 2
          D.quad(G.separator_role, lines[i], from + G.separator_inset, G.separator, foot - from - 2 * G.separator_inset)
        end
        draw_column(row, x, boxes.width, from, to)
      end
      draw_strip(#list, lines, left + G.strip.edge, left + width - G.strip.edge, top + G.height, foot, shown)
    end)
  end

  --- Hides the table.
  function T.hide()
    D.stop(OWNER)
  end
end
