-- lua_patch.scope: lazy

-- VRFW.number_sprites: a number drawn from digit sprites at run time, so no screen ships one picture per value.
if VRFW.number_sprites == nil then
  local Numbers = {}

  --- VRFW.number_sprites.font(spec): a set of digit sprites. spec.prefix names them (<prefix><style>_<digit>, <prefix>lp and <prefix>rp the brackets, <prefix><name> a mark); spec.width and spec.height are one glyph's size in the atlas; spec.advance is the share of a glyph's width to the next glyph. Safe at load.
  function Numbers.font(spec)
    return { prefix = spec.prefix, width = spec.width, height = spec.height, advance = spec.advance }
  end

  --- VRFW.number_sprites.parts(font, parts, number, style, height[, in_brackets]): appends the glyphs of the whole number `number` (never below 0) in style `style` at height `height` to `parts`; answers `parts`. Safe at load.
  function Numbers.parts(font, parts, number, style, height, in_brackets)
    if in_brackets then
      parts[#parts + 1] = { sprite = font.prefix .. "lp", height = height }
    end
    for digit in tostring(math.max(0, math.floor(tonumber(number) or 0))):gmatch("%d") do
      parts[#parts + 1] = { sprite = font.prefix .. style .. "_" .. digit, height = height }
    end
    if in_brackets then
      parts[#parts + 1] = { sprite = font.prefix .. "rp", height = height }
    end
    return parts
  end

  --- VRFW.number_sprites.mark(font, parts, name, height): appends the font's sprite <prefix><name> (a sign that is not a digit) at height `height` to `parts`; answers `parts`. Safe at load.
  function Numbers.mark(font, parts, name, height)
    parts[#parts + 1] = { sprite = font.prefix .. name, height = height }
    return parts
  end

  local function glyph_width(font, height)
    return font.width * height / font.height
  end

  --- VRFW.number_sprites.row_width(font, glyphs, height): the width of a row of `glyphs` glyphs at height `height`. Safe at load.
  function Numbers.row_width(font, glyphs, height)
    return glyph_width(font, height) * (1 + font.advance * (glyphs - 1))
  end

  --- VRFW.number_sprites.place(font, parts, x, y): where each glyph of `parts` goes when the row is centred on (x, y): a list of { sprite, x, y, width, height }, and the row's width. Safe at load.
  function Numbers.place(font, parts, x, y)
    local total, widths = 0, {}
    for index, part in ipairs(parts) do
      widths[index] = glyph_width(font, part.height)
      total = total + widths[index] * (index < #parts and font.advance or 1)
    end
    local placed, left = {}, x - total / 2
    for index, part in ipairs(parts) do
      placed[index] = { sprite = part.sprite, x = left + widths[index] / 2, y = y, width = widths[index], height = part.height }
      left = left + widths[index] * font.advance
    end
    return placed, total
  end

  --- VRFW.number_sprites.draw(font, parts, x, y, quad): draws `parts` centred on (x, y) with the screen's own quad(sprite, x, y, width, height); answers the row's width. Call only from OnInit, Step or another callback.
  function Numbers.draw(font, parts, x, y, quad)
    local placed, total = Numbers.place(font, parts, x, y)
    for _, glyph in ipairs(placed) do
      quad(glyph.sprite, glyph.x, glyph.y, glyph.width, glyph.height)
    end
    return total
  end

  --- Numbers from digit sprites: VRFW.number_sprites.font, parts, mark, row_width, place and draw. Safe at load.
  VRFW.number_sprites = Numbers
end
