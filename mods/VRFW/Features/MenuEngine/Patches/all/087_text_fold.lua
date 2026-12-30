-- lua_patch.scope: lazy
-- VRFW.text_fold: accent and case folding of a UTF-8 text, for search keys and name grouping.
if VRFW.text_fold == nil then
  local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"

  -- plain letter -> its accented forms (upper and lower case)
  local GROUPS = {
    A = "ÀÁÂÃÄÅàáâãäå", C = "Çç", E = "ÈÉÊËèéêë", I = "ÌÍÎÏìíîï", N = "Ññ", O = "ÒÓÔÕÖØòóôõöø",
    U = "ÙÚÛÜùúûü", Y = "Ýýÿ",
    SS = "ßẞ",
  }

  local T = {}

  --- VRFW.text_fold.GLYPH_WIDTH: the width of one character unit as a share of the font size (fit's default). Safe at load.
  T.GLYPH_WIDTH = 0.5

  --- VRFW.text_fold.chars(s): the UTF-8 characters of s, as a list. Safe at load.
  function T.chars(s)
    local out = {}
    for ch in tostring(s or ""):gmatch(UTF8_CHAR) do
      out[#out + 1] = ch
    end
    return out
  end

  local PLAIN = {}
  for plain, list in pairs(GROUPS) do
    for _, ch in ipairs(T.chars(list)) do
      PLAIN[ch] = plain
    end
  end

  local function lower_char(ch)
    local p = PLAIN[ch]
    if p ~= nil then
      return string.lower(p)
    end
    return string.lower(ch)
  end

  local function upper_char(ch)
    return PLAIN[ch] or string.upper(ch)
  end

  --- VRFW.text_fold.fold(s): s in lower case, accents included. Safe at load.
  function T.fold(s)
    return (string.gsub(tostring(s or ""), UTF8_CHAR, lower_char))
  end

  --- VRFW.text_fold.fold_upper(s): s in upper case, accents included. Safe at load.
  function T.fold_upper(s)
    return (string.gsub(tostring(s or ""), UTF8_CHAR, upper_char))
  end

  --- VRFW.text_fold.upper(s): s in capitals with its accents kept (Évén -> ÉVÉN), for a text shown in capitals. Safe at load.
  function T.upper(s)
    return (string.gsub(string.upper(tostring(s or "")), "\195([\160-\182\184-\190])", function(ch)
      return "\195" .. string.char(string.byte(ch) - 32)
    end))
  end

  --- Text of the menu VM: case folding, widths, cutting to fit. Safe at load.
  VRFW.text_fold = T
end

if VRFW.text_fold.units == nil then
  local T = VRFW.text_fold
  local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"
  local WIDE_LEAD = 0xE3
  -- The game's text markup, each drawn as one piece: a pad glyph (<CMD_…>, as wide as two letters), a colour tag ([C…],
  -- nothing drawn) and a word with its furigana ([kanji/kana], as wide as the kanji).
  local GLYPH_MARK, COLOUR_MARK, RUBY_MARK = "^<[%u%d_]+>", "^%[C%u*%]", "^%[([^%]/]+)/[^%]]+%]"

  local function char_units(ch)
    return (string.byte(ch, 1) or 0) >= WIDE_LEAD and 2 or 1
  end

  -- The drawn pieces of s, in order: { text, units, wide } per character or markup piece (`wide`: Japanese or Chinese,
  -- a line may break before and after it).
  local function atoms(s)
    s = tostring(s or "")
    local out, i = {}, 1
    while i <= #s do
      local rest = string.sub(s, i)
      local glyph, colour = string.match(rest, GLYPH_MARK), string.match(rest, COLOUR_MARK)
      local whole = glyph or colour or string.match(rest, "^%[[^%]/]+/[^%]]+%]")
      local a
      if glyph ~= nil then
        a = {text = glyph, units = 2, wide = false}
      elseif colour ~= nil then
        a = {text = colour, units = 0, wide = false}
      elseif whole ~= nil then
        local base = string.match(whole, RUBY_MARK)
        local u = 0
        for ch in string.gmatch(base, UTF8_CHAR) do
          u = u + char_units(ch)
        end
        a = {text = whole, units = u, wide = true}
      else
        local ch = string.match(rest, UTF8_CHAR)
        a = {text = ch, units = char_units(ch), wide = char_units(ch) > 1}
      end
      out[#out + 1] = a
      i = i + #a.text
    end
    return out
  end

  --- VRFW.text_fold.atoms(s): the drawn pieces of s in order, each { text, units, wide }: a character, or a whole markup piece (a text shown a piece at a time never splits its markup). Safe at load.
  T.atoms = atoms

  --- VRFW.text_fold.units(s): the display width of s in units (markup counted as drawn). Safe at load.
  function T.units(s)
    local u = 0
    for _, a in ipairs(atoms(s)) do
      u = u + a.units
    end
    return u
  end

  --- VRFW.text_fold.width(s, unit_px): the display width of s in pixels. Safe at load.
  function T.width(s, unit_px)
    return T.units(s) * (unit_px or 1)
  end

  --- VRFW.text_fold.cut(s, units): s cut to `units` wide, with an ellipsis (never inside a markup piece). Safe at load.
  function T.cut(s, units)
    s = tostring(s or "")
    if units == nil or units <= 1 or T.units(s) <= units then
      return s
    end
    local out, u = {}, 0
    for _, a in ipairs(atoms(s)) do
      if u + a.units > units - 1 then
        break
      end
      out[#out + 1] = a.text
      u = u + a.units
    end
    while #out > 0 and string.match(out[#out], "^[%s%p]$") do
      out[#out] = nil
    end
    return table.concat(out) .. "…"
  end

  -- The characters a line never starts with (Japanese and Chinese closing marks and small kana): such a character
  -- stays at the end of the line before it.
  local NO_LINE_START = {}
  for ch in string.gmatch("、。，．・：；？！ー）」』】〕〉》’”ぁぃぅぇぉっゃゅょァィゥェォッャュョ,.:;?!)", UTF8_CHAR) do
    NO_LINE_START[ch] = true
  end

  -- The game's line break markup (backslash-n): the text build places it in a text written on one line for the box of
  -- the game's own texts (vrfw_texts wrap), so a screen that lays a text out itself takes it as a space between words.
  local LINE_BREAK = "\\n"

  -- The pieces a line may break between: the words of s (the game's line breaks taken as spaces), a wide character
  -- (Japanese, Chinese) or a word with its furigana a piece of its own glued to the one before it, and every piece of a
  -- word `too_long(word)` answers true for (nil: none).
  local function pieces(s, too_long)
    local out = {}
    local flowed = string.gsub(tostring(s or ""), LINE_BREAK, " ")
    for word in string.gmatch(flowed, "%S+") do
      local glue, run = false, ""
      local long = too_long ~= nil and too_long(word)
      local function flush()
        if run ~= "" then
          out[#out + 1] = {text = run, glue = glue}
          glue, run = true, ""
        end
      end
      for _, a in ipairs(atoms(word)) do
        if long or a.wide then
          flush()
          out[#out + 1] = {text = a.text, glue = glue}
          glue = true
        else
          run = run .. a.text
        end
      end
      flush()
    end
    return out
  end

  --- VRFW.text_fold.lines(s, units, o): s broken into lines of at most `units` units (the game's line breaks of s taken as spaces), at spaces and between the wide characters of Japanese and Chinese (no line starts with a closing mark, markup never split). o.chars also breaks a word too long for a line; o.most keeps at most that many lines, the last one holding the rest. Safe at load.
  function T.lines(s, units, o)
    o = o or {}
    local out, cur = {}, ""
    local too_long = o.chars and function(word) return T.units(word) > units end or nil
    for _, p in ipairs(pieces(s, too_long)) do
      local joined = cur == "" and p.text or (cur .. (p.glue and "" or " ") .. p.text)
      local full = o.most ~= nil and #out >= o.most - 1
      if cur ~= "" and not full and T.units(joined) > units and not NO_LINE_START[p.text] then
        out[#out + 1] = cur
        cur = p.text
      else
        cur = joined
      end
    end
    if cur ~= "" then
      out[#out + 1] = cur
    end
    return out
  end

  -- The last line of measured_lines cut to `room` with `ellipsis` after it: the most whole characters (markup never
  -- split) whose width with the ellipsis fits, as one run.
  local function cut_line(line, room, ellipsis, width)
    local list = atoms(T.line_text(line))
    local function prefix(n)
      local out = {}
      for i = 1, n do
        out[i] = list[i].text
      end
      return (table.concat(out):gsub(" +$", ""))
    end
    local low, high = 0, #list
    while low < high do
      local mid = math.ceil((low + high) / 2)
      if width(prefix(mid) .. ellipsis) <= room then
        low = mid
      else
        high = mid - 1
      end
    end
    local text = prefix(low) .. ellipsis
    local w = width(text)
    line.w, line.runs, line.cut = w, {{text = text, w = w, space = false}}, true
  end

  --- VRFW.text_fold.measured_lines(s, room, o): s (the game's line breaks taken as spaces) broken into lines at most `room` wide as `o.width(piece)` measures a word or a Japanese / Chinese character (`o.space`: a space's width), each line `{ w, runs = { { text, w, space } … } }`: runs at most `o.box` wide (a text node draws one run without breaking it again), `space` true when a space comes before the run. A word wider than the box is broken between its characters; no line starts with a closing mark. `o.tail`: a text glued after the last word with a space (it never starts a line alone). `o.most`: at most that many lines, the last one holding the rest (its `w` may pass `room`); with `o.ellipsis` too, a last line wider than `room` is cut with that text after it as one run, and gets `cut = true`. Call only where `o.width` may run.
  function T.measured_lines(s, room, o)
    local box, space, cache = math.min(o.box or room, room), o.space or 0, {}
    local function width(text)
      local w = cache[text]
      if w == nil then
        w = o.width(text)
        cache[text] = w
      end
      return w
    end
    local list = pieces(s, function(word) return width(word) > box end)
    if o.tail ~= nil and o.tail ~= "" then
      local last = list[#list]
      if last ~= nil then
        last.text = last.text .. " " .. o.tail
      else
        list[1] = {text = o.tail, glue = false}
      end
    end
    local lines, line = {}, nil
    for _, p in ipairs(list) do
      local pw = width(p.text)
      local gap = (line ~= nil and #line.runs > 0 and not p.glue) and space or 0
      local full = o.most ~= nil and #lines >= o.most
      if line == nil or (#line.runs > 0 and not full and line.w + gap + pw > room and not NO_LINE_START[p.text]) then
        line, gap = {w = 0, runs = {}}, 0
        lines[#lines + 1] = line
      end
      local last = line.runs[#line.runs]
      -- one text node draws as many words as fit in it; a pad glyph keeps a run of its own (the game draws it wider than
      -- it advances, T.measure)
      local joins = last ~= nil and last.w + gap + pw <= box
        and (gap == 0 or not string.find(last.text .. p.text, "<", 1, true))
      if joins then
        last.text, last.w = last.text .. (gap > 0 and " " or "") .. p.text, last.w + gap + pw
      else
        line.runs[#line.runs + 1] = {text = p.text, w = pw, space = gap > 0}
      end
      line.w = line.w + gap + pw
    end
    if o.most ~= nil and o.ellipsis ~= nil and line ~= nil and line.w > room then
      cut_line(line, room, o.ellipsis, width)
    end
    return lines
  end

  --- VRFW.text_fold.line_text(line): the text of a line of measured_lines, its runs joined. Safe at load.
  function T.line_text(line)
    local out = {}
    for _, r in ipairs(line.runs) do
      out[#out + 1] = (r.space and " " or "") .. r.text
    end
    return table.concat(out)
  end

  --- VRFW.text_fold.fit(s, px, size, glyph): s cut to fit `px` pixels at font size `size`. Safe at load.
  function T.fit(s, px, size, glyph)
    local unit = (size or 1) * (glyph or T.GLYPH_WIDTH)
    if unit <= 0 then
      return tostring(s or "")
    end
    return T.cut(s, math.floor((px or 0) / unit))
  end

  -- The game's width of s in a text node (CMND_GET_MENU_TEXT_RECT_SIZE), or nil.
  local function rect_width(layer, idx, node, s)
    local ok, w = pcall(funcLuaMenuCommand, VRFW.commands.GET_MENU_TEXT_RECT_SIZE, layer, idx, node, s)
    w = ok and tonumber(w) or nil
    if w ~= nil and w > 0 and w < 4000 then
      return w
    end
    return nil
  end

  --- VRFW.text_fold.measure(layer, idx, node, s): the drawn width of s in a text node, or nil. The game measures a pad
  --- glyph (<CMD_…>) far narrower than it draws it, so each one counts at least two digits of the node's style (the two
  --- letters text_fold gives it): a word placed after a glyph never runs under it. Call only from OnInit, Step or another callback.
  function T.measure(layer, idx, node, s)
    local w = rect_width(layer, idx, node, s)
    if w == nil or not string.find(s, "<[%u%d_]+>") then
      return w
    end
    local drawn = rect_width(layer, idx, node, "00")
    if drawn == nil then
      return w
    end
    for glyph in string.gmatch(s, "<[%u%d_]+>") do
      w = w + math.max(0, drawn - (rect_width(layer, idx, node, glyph) or 0))
    end
    return w
  end
end

if VRFW.text_fold.literal == nil then
  -- the layout has no escape: `<x>`, `[Cx]` and the two characters backslash-n are consumed as markup (nie.exe 0x588530, 0x58A2C0, 0x58A120)
  local MARKUP_LOOKALIKE = {["<"] = "‹", [">"] = "›", ["["] = "［", ["]"] = "］"}
  local NEWLINE_SEQUENCE, BACKSLASH_N = "\\n", "＼n"

  --- Internal: Untrusted text (problem messages, paths, mod names) with its markup characters swapped for look-alikes, so it draws as written.
  function VRFW.text_fold.literal(s)
    local text = string.gsub(tostring(s or ""), "[<>%[%]]", MARKUP_LOOKALIKE)
    return (string.gsub(text, NEWLINE_SEQUENCE, BACKSLASH_N))
  end
end

if VRFW.text_fold.fill_template == nil then
  --- VRFW.text_fold.fill_template(text, ...): text with {1}, {2}... replaced by the arguments. Safe at load.
  function VRFW.text_fold.fill_template(text, ...)
    local args = table.pack(...)
    return (string.gsub(tostring(text or ""), "{(%d)}", function(k)
      local v = args[tonumber(k)]
      if v == nil then
        return ""
      end
      return tostring(v)
    end))
  end
end
