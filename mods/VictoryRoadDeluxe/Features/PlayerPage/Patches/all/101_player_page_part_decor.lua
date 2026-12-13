-- lua_patch.scope: lazy

-- The player page piece «decor» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_decor(E)
  local C, Exists, Cmd = E.C, E.Exists, E.Cmd
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  local function HidePoly()
    if not Exists(G.RADAR) then
      return
    end
    for k = 0, 1 do
      for _, m in ipairs(G.M_POLY) do
        Cmd(C.MESH, G.RADAR, m, false, k)
      end
    end
  end

  local function Decor(ptype)
    for _, m in ipairs(G.M_TITLES) do
      Cmd(C.MESH, G.STATUS, m, false, 0)
    end
    for _, m in ipairs(G.M_ARROWS) do
      Cmd(C.MESH, G.STATUS, m, false, 0)
    end
    for i, m in ipairs(G.M_SLOTS) do
      Cmd(C.MESH, G.STATUS, m, ptype == 1 and i <= 3, 0)   -- never the rpg copies (they stacked mid-page)
    end
  end
  -- read by the block after the pieces (its layout and page changes)
  E.HidePoly, E.Decor = HidePoly, Decor
end
