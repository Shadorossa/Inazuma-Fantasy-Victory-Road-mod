-- lua_patch.scope: lazy
-- menu_engine: VRFW.screen_art, the art of the framework's own screens (VRFW 2.4.51, docs/framework/screen-art.md).
if VRFW.screen_art == nil then
  local A = {
    CMD = VRFW.commands.VRFW_SCREEN_ART,
    PLAIN = "#/menu/220_img/vrfw_plain/vrfw_plain.g4tx",
    art = {},                    -- screen -> role -> { atlas, sprite, tex, crc }
  }
  --- Advanced: Namespace: the screen art helpers of the menu VM.
  VRFW.screen_art = A

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.ScreenArt")
    logger(...)
  end

  --- Advanced: The declared roles of a screen (read once per VM): role -> { atlas, sprite, tex = crc32(atlas), crc = crc32(sprite) }.
  function A.get(screen)
    local t = A.art[screen]
    if t ~= nil then
      return t
    end
    t = {}
    A.art[screen] = t
    local ok, got = pcall(funcLuaCommand, A.CMD, screen)
    local n = 0
    if ok and type(got) == "table" then
      for role, a in pairs(got) do
        if type(a) == "table" and type(a.atlas) == "string" and type(a.sprite) == "string" then
          t[role] = { atlas = a.atlas, sprite = a.sprite, tex = CRC32(a.atlas), crc = CRC32(a.sprite) }
          n = n + 1
        end
      end
    end
    if n == 0 then
      log(screen, "no mod declares its art: plain fallback (vrfw_plain)")
    else
      log(screen, n, "declared role(s)")
    end
    return t
  end

  --- Advanced: One declared role of a screen (nil = none: draw the fallback).
  function A.role(screen, role)
    return A.get(screen)[role]
  end

  --- Advanced: The atlases a screen's declared art uses (each once): the screen asks them with CMND_LOAD_TEX.
  function A.atlases(screen)
    local seen, out = {}, {}
    for _, a in pairs(A.get(screen)) do
      if not seen[a.atlas] then
        seen[a.atlas] = true
        out[#out + 1] = a.atlas
      end
    end
    return out
  end

  --- Advanced: The texture and sprite hashes of the plain fallback quad of `shape`.
  function A.plain(shape)
    return CRC32(A.PLAIN), CRC32("vrfw_plain_" .. shape)
  end

  -- the nine round box pieces of the plain atlas, in drawing order: shape, column, row (0 = the start corner, 1 = the
  -- stretched middle, 2 = the end corner)
  local ROUND_PIECES = {{"round_tl", 0, 0}, {"round_t", 1, 0}, {"round_tr", 2, 0}, {"round_l", 0, 1}, {"round_c", 1, 1},
    {"round_r", 2, 1}, {"round_bl", 0, 2}, {"round_b", 1, 2}, {"round_br", 2, 2}}
  --- Advanced: Number of quads A.round_box answers (a screen's pool holds this many per box).
  A.ROUND_BOX_QUADS = #ROUND_PIECES

  --- VRFW.screen_art.round_box(x, y, w, h, r, draw): a box w x h with its top-left corner at (x, y) and corners of
  --- radius r px, as nine pieces laid side by side (no overlap, so a translucent box shows no seams): draw(piece, i) is
  --- called for each, piece = { shape, corner, cx, cy, w, h } (its quad's centre and size; `shape` the plain atlas's
  --- sprite word, `round_tl` …, for A.plain; `corner` true on the four rounded ones, the others are plain rectangles a
  --- screen may draw with its own flat sprite). r is kept to half the shorter side. Call: where the screen draws.
  function A.round_box(x, y, w, h, r, draw)
    r = math.max(0, math.min(r, w / 2, h / 2))
    local xs, ws = {x, x + r, x + w - r}, {r, w - 2 * r, r}
    local ys, hs = {y, y + r, y + h - r}, {r, h - 2 * r, r}
    for i, piece in ipairs(ROUND_PIECES) do
      local col, row = piece[2] + 1, piece[3] + 1
      draw({shape = piece[1], corner = col ~= 2 and row ~= 2, cx = xs[col] + ws[col] / 2, cy = ys[row] + hs[row] / 2,
        w = ws[col], h = hs[row]}, i)
    end
  end
end
