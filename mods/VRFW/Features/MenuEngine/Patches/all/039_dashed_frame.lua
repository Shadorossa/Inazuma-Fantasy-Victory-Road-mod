-- lua_patch.scope: lazy
-- menu_engine: VRFW.dashed_frame, a dashed border round a box from the plain atlas' dash pieces (vrfw_plain_dash_h /
-- vrfw_plain_dash_v; the «New» set card of the bank and of the miximax set screen, docs/plans/bank-sets.md §4.2).
if VRFW.dashed_frame == nil then
  local D = {
    SHAPE_H = "dash_h",   -- the screen art shape of a piece across (VRFW.screen_art.plain)
    SHAPE_V = "dash_v",   -- the shape of a piece down
    SEGMENT = 104,        -- a piece's length at scale 1: the size of vrfw_plain_dash_h (Images/vrfw_plain/image.toml)
    THICK = 3,            -- a piece's thickness at scale 1
  }
  --- Advanced: The dashed border's pieces and sizes.
  VRFW.dashed_frame = D

  -- The pieces of `length` along one side: how many, and the length of each (whole dash runs, gently stretched).
  local function split(length, segment)
    local n = math.max(1, math.floor(length / segment + 0.5))
    return n, length / n
  end

  --- VRFW.dashed_frame.pieces(x, y, w, h[, scale]): the pieces of a dashed border inside box (x, y, w, h) (screen px,
  --- y down; `scale` 1 = the bank's «New» card): a list of { shape, x, y, w, h }, each a quad of the plain atlas'
  --- dash shape, drawn white (the caller's art role tints it). The caller draws them with its own quads.
  function D.pieces(x, y, w, h, scale)
    scale = scale or 1
    local t, segment, out = D.THICK * scale, D.SEGMENT * scale, {}
    local n, len = split(w, segment)
    for k = 0, n - 1 do
      out[#out + 1] = { shape = D.SHAPE_H, x = x + k * len, y = y, w = len, h = t }
      out[#out + 1] = { shape = D.SHAPE_H, x = x + k * len, y = y + h - t, w = len, h = t }
    end
    n, len = split(h - 2 * t, segment)
    for k = 0, n - 1 do
      out[#out + 1] = { shape = D.SHAPE_V, x = x, y = y + t + k * len, w = t, h = len }
      out[#out + 1] = { shape = D.SHAPE_V, x = x + w - t, y = y + t + k * len, w = t, h = len }
    end
    return out
  end
end
