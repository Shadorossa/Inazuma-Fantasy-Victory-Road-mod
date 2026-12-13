-- lua_patch.scope: lazy

-- The player page piece «mod_pages» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_mod_pages(E)
  local On = E.On
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  G.MOD_PAGE_GEO = {origin = {1495, 880}, center = 1450, top = 704, height = 214}

  -- the declarations that carry `field`
  local function ModPagesWith(field)
    local P = VRFW.player_pages
    local out = {}
    if type(P) ~= "table" or type(P.resolve) ~= "function" then
      return out
    end
    for _, d in ipairs(P.resolve()) do
      if type(d[field]) == "function" then
        out[#out + 1] = d
      end
    end
    return out
  end

  function G.mod_pages()
    local plate = On()
    for _, d in ipairs(ModPagesWith("plate_step")) do
      d.plate_step(plate and G.ptype == d.type, G.MOD_PAGE_GEO)
    end
  end

  function G.player_refresh(hdl)
    for _, d in ipairs(ModPagesWith("player_change")) do
      pcall(d.player_change, hdl)
    end
  end

  function G.mod_pages_hide()
    for _, d in ipairs(ModPagesWith("hide")) do
      pcall(d.hide)
    end
  end
end
