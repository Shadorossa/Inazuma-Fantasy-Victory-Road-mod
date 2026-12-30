-- lua_patch.scope: lazy

-- The player page piece «gauge_copies» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_gauge_copies(E)
  local C, Exists, Opened, Cmd = E.C, E.Exists, E.Opened, E.Cmd
-- The player page's gauge copies (player_page.lua): the added layer instances a frame shows only once they are placed.
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  -- A gauge copy (btl06_13_stamina_gauge) as a tile: its frame quad's size and top-left offset at scale 1 (layout
  -- units), its texture slot, and the meshes a tile hides (the gauge's top, side and fill).
  G.GAUGE_TILE = {w = 476, h = 44, x = 94, y = 816, hide = {G.N_TOP, G.N_SIDE, VRFW.name_ids._hp_bar02}}

  --- G.gauge_tile(L, i, atlas, sprite, left, top, w, h, first): gauge copy instance i of layer L as a w x h tile at
  --- (left, top) (screen px) showing `sprite` of atlas `atlas` (crcs); `first` = the instance was just set up (its gauge
  --- meshes are hidden then).
  function G.gauge_tile(L, i, atlas, sprite, left, top, w, h, first)
    local T = G.GAUGE_TILE
    if first then
      for _, m in ipairs(T.hide) do
        Cmd(C.MESH, L, m, false, i)
      end
    end
    Cmd(VRFW.commands.SET_SPRITE, L, atlas, sprite, G.SP_FRAME, 0, i)
    Cmd(C.SCALE, L, w / T.w, h / T.h, 1, i)
    G.gauge_tile_place(L, i, left, top, w, h)
  end
  --- G.gauge_tile_place(L, i, left, top, w, h): moves a tile G.gauge_tile laid with that size.
  function G.gauge_tile_place(L, i, left, top, w, h)
    local T = G.GAUGE_TILE
    Cmd(C.POS, L, left - T.x * w / T.w, -top + T.y * h / T.h, 0, i)
  end
  function G.gauge_copy_count(layer)
    if G.gaugeCopyCounts == nil then
      G.gaugeCopyCounts = {[G.TAG] = 1}
    end
    return G.gaugeCopyCounts[layer]
  end
  function G.is_gauge_copy_placed(layer, instance)
    return G.ready[layer * 16 + instance] == true
  end
  function G.hide_unplaced_gauge_copies()
    G.gauge_copy_count(G.TAG)
    for layer, count in pairs(G.gaugeCopyCounts) do
      if Exists(layer) then
        for instance = 0, count - 1 do
          if not G.is_gauge_copy_placed(layer, instance) and Opened(layer, instance) == true then
            Cmd(C.VIS, layer, instance, false)
          end
        end
      end
    end
  end
  function G.forget_gauge_copy(layer, instance)
    if type(instance) ~= "number" or G.gauge_copy_count(layer) == nil then
      return
    end
    G.ready[layer * 16 + instance] = false
    Cmd(C.VIS, layer, instance, false)
  end
end
