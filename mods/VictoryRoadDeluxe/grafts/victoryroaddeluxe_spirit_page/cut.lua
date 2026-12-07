-- A piece of the Spirit page block (spirit_page.lua): the cut bars (owner 2026-12-05: art cut, never scaled). Every band
-- or move row plate sprite set on the page's face and row layers, by whatever sets it (the card pieces, the retail row
-- fill, the technique looks, the empty band), is swapped for its cut twin of the page's own atlas (spirit_page_layout.toml
-- [cut], pictures Menus/SpiritPage/spirit_page_bars/image.toml) and the quad is sized to the twin, so the twin shows at
-- the game picture's own scale; the nodes right of the cut (portrait, power tag, lock, first badge) move left by the
-- width cut off and the name box narrows. A sprite with no twin is set as the game set it, with the quad at its full
-- size and the nodes at their layout places (one log line per sprite). Event-driven: it runs only when a sprite is set.
  local S = VictoryRoadDeluxe.spirit_page
  local CUT = S.LAYOUT.cut
  local Cut = {warned = {}}
  S.cut = Cut
  local u32 = VRFW.ids.unsigned

  -- One cut spec from its layout table: the slot, quad and nodes of its layer, the cut width and the twin of every
  -- listed game sprite.
  local function Spec(t)
    local spec = {layer = u32(t.layer), slot = u32(t.slot), mesh = t.mesh, quad = t.quad, move = t.move, text = t.text,
      twins = {}}
    spec.width = t.quad[1] * t.px / t.sprite_px        -- the twin at the game picture's scale on this quad
    spec.dx = spec.width - t.quad[1]                     -- the width cut off (negative: the nodes move left)
    for _, name in ipairs(t.sprites) do
      spec.twins[u32(VRFW.crc32(name))] = u32(VRFW.crc32(name .. CUT.suffix))
    end
    return spec
  end

  -- The specs by layer, built once at the first use (no work at load).
  function Cut.specs()
    if Cut.by_layer == nil then
      Cut.band, Cut.row = Spec(CUT.band), Spec(CUT.row)
      Cut.atlas = u32(CUT.atlas)
      Cut.by_layer = {[Cut.band.layer] = Cut.band, [Cut.row.layer] = Cut.row}
    end
    return Cut.by_layer
  end

  -- The width of a cut band (layout units of the card's frame).
  function Cut.band_width()
    Cut.specs()
    return Cut.band.width
  end

  -- Instance `inst` of the spec's layer in its cut shape (cut true) or its full layout shape.
  local function Shape(layer, inst, spec, cut)
    local dx = cut and spec.dx or 0
    VRFW.host.menu_command(VRFW.commands.NODE_SIZE, layer, inst, spec.mesh, spec.quad[1] + dx, spec.quad[2])
    for _, m in ipairs(spec.move) do
      VRFW.host.menu_command(VRFW.commands.NODE_POSITION, layer, inst, m.node, 0, m.x + dx)
    end
    local t = spec.text
    if t ~= nil then
      local w = cut and math.min(t.size[1], t.size[1] + dx + t.room) or t.size[1]
      VRFW.host.menu_command(VRFW.commands.NODE_SIZE, layer, inst, t.node, w, t.size[2])
    end
    if spec == Cut.row and type(VRFW.move_badges) == "table" then
      pcall(VRFW.move_badges.set_row_shift, layer, inst, dx)   -- the badge slots 2 and 3 follow the first badge
    end
  end

  -- The swap: SET_SPRITE (layer, atlas, sprite, slot, flags, instance) on a cut layer's slot.
  local function Swap(nxt, id, layer, atlas, sprite, slot, flags, inst, ...)
    local spec = Cut.specs()[u32(tonumber(layer) or 0)]
    if spec == nil or u32(tonumber(slot) or 0) ~= spec.slot then
      return nxt(id, layer, atlas, sprite, slot, flags, inst, ...)
    end
    local key = u32(tonumber(sprite) or 0)
    local twin = spec.twins[key]
    if twin == nil and u32(tonumber(atlas) or 0) == Cut.atlas then
      twin = key                                         -- a twin set directly
    end
    local r
    if twin ~= nil then
      r = table.pack(nxt(id, layer, Cut.atlas, twin, slot, flags, inst, ...))
    else
      if not Cut.warned[key] then
        Cut.warned[key] = true
        S.log("cut: no twin for sprite", string.format("%08X", key), "kept at full size")
      end
      r = table.pack(nxt(id, layer, atlas, sprite, slot, flags, inst, ...))
    end
    pcall(Shape, layer, tonumber(inst) or 0, spec, twin ~= nil)
    return table.unpack(r, 1, r.n)
  end
  VRFW.host.hook_command(VRFW.commands.SET_SPRITE, Swap, "VictoryRoadDeluxe.spirit_page.cut", {menu = true})
