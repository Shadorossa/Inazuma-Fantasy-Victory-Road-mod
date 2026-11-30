-- BasicQOL skill board header (Techniques/SkillsMenu/skill_board_header.toml): over the team hub's header, the «change player» guide
-- and the stock counter of the skill board sit inside the compact header bar.
BasicQOL = BasicQOL or {}
if BasicQOL.skill_board_header == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local S = {
    -- Layer -> { x, y, scale } inside the header bar.
    PLACES = {
      [crc32("team13_28_chara_change_guide")] = { 346.8, 0.0, 0.55 },
      [crc32("team13_27_new_possibility_stock_num")] = { 194.84, 19.57, 0.64 },
    },
    -- The hub whose header the board opens under.
    HUB = crc32("team_dock_common_top_menu"),
    HEADER = crc32("mainmenu90_01_header"),
  }
  BasicQOL.skill_board_header = S

  -- Places a header layer when the hub's header is open; otherwise the layer keeps its retail place.
  local function place(a1, a2)
    local p = S.PLACES[a1]
    if p == nil then
      return
    end
    local open = VRFW.host.command(C.IS_OPEN_MENU_OBJECT, S.HUB, S.HEADER)
    if open == nil or open == false or open == 0 then
      return
    end
    local idx = type(a2) == "number" and a2 or 0
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_SCALE, a1, p[3], p[3], 1, idx)
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_POS, a1, p[1], p[2], 0, idx)
  end

  for _, name in ipairs({ "OnSetupLayer", "OnOpenLayer" }) do
    VRFW.host.wrap(name, function(original)
      return function(a1, a2, ...)
        local r = table.pack(original(a1, a2, ...))
        place(a1, a2)
        return table.unpack(r, 1, r.n)
      end
    end, { id = "BasicQOL.skill_board_header." .. name })
  end
end
