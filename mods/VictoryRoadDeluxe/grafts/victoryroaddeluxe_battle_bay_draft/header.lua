-- The Estadio BB header while a team grid is open over the top menu, as Battle Bay Deluxe drew it: the logo at 90 % with
-- its left edge kept, and no mode title (the "Campaign" text) beside it.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_header = {
  HEADER = @crc:mainmenu90_01_header@,
  TITLE = @crc:_text_sub_title02@,
  LOGO = @crc:vs01_47_bb_stadium_header_logo@,
  GRID = @crc:enjoy_team_select_menu@,
  SCALE = 0.9,  -- the logo's scale while the grid is open
  LEFT = 112,   -- the logo's left edge on screen, kept while it is scaled
  MID_Y = 33.6, -- the logo's vertical middle on screen, kept while it is scaled
  on = false,
  -- Another part of the screen may hold the retail header (a function answering true, as the Tournament's overlay does).
  held = nil,
}

-- The logger (VRFW.logger) is created on the first call.
function VictoryRoadDeluxe.battle_bay_header_log(...)
  local H = VictoryRoadDeluxe.battle_bay_header
  H.logger = H.logger or VRFW.logger.new("VictoryRoadDeluxe.battle_bay_header")
  H.logger(...)
end

-- Each frame of the top menu: the grid's header while the grid is open, the retail header once it closes.
function VictoryRoadDeluxe.battle_bay_header_step()
  local H = VictoryRoadDeluxe.battle_bay_header
  local held = type(H.held) == "function" and H.held() == true
  -- the grid is asked again only after a menu opened or closed somewhere (or the hold changed); with no menu news
  -- reaching this script (version nil) it is asked every frame
  local version = VRFW.menu.presence.version()
  local seen = version ~= nil and (tostring(version) .. (held and ":held" or "")) or nil
  if seen ~= nil and seen == H.seen then
    return
  end
  H.seen = seen
  if not held and funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, H.GRID) == true then
    if not H.on then
      -- The logo's place on screen (y up), read once per opening so its left edge stays where it was.
      local gx, gy = funcLuaMenuCommand(@crc:CMND_GET_LAYER_GLOBAL_POS@, H.LOGO, 0)
      local x, y = 0, 0
      if type(gx) == "number" and type(gy) == "number" then
        x, y = gx, -gy
      end
      local k = 1 - H.SCALE
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, H.LOGO, H.SCALE, H.SCALE, 1, 0)
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, H.LOGO, k * (H.LEFT - x), -k * (H.MID_Y - y), 0, 0)
      H.on = true
      VictoryRoadDeluxe.battle_bay_header_log("logo x" .. H.SCALE .. ", title hidden (team grid)")
      -- blank now; the game's later writes of the title are blanked by the command hook below
      funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, H.HEADER, H.TITLE, "", 0)
    end
  elseif H.on then
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, H.LOGO, 1, 1, 1, 0)
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, H.LOGO, 0, 0, 0, 0)
    H.on = false
    VictoryRoadDeluxe.battle_bay_header_log("logo back to its size")
  end
end

do
  -- The game writes the title again while the grid is open: each of its writes is blanked here (until 2026-11-29 the
  -- step blanked it again every frame, audit 2026-11-29 R4).
  VRFW.host.hook_command(@crc:CMND_SET_MENU_TEXT_STRING@, function(nxt, id, layer, tag, text, ...)
    local H = VictoryRoadDeluxe.battle_bay_header
    if H.on and layer == H.HEADER and tag == H.TITLE then
      return nxt(id, layer, tag, "", ...)
    end
    return nxt(id, layer, tag, text, ...)
  end, "VictoryRoadDeluxe.battle_bay_header", {menu = true})
  -- frame-calls: asks the team grid only after a menu opened or closed somewhere (VRFW.menu.presence.version); idle frames call nothing
  Wrap("VictoryRoadDeluxe.battle_bay_header", "Step", { around = function(step, ...)
    local r = table.pack(step(...))
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_header_step)
    if not ok then
      VictoryRoadDeluxe.battle_bay_header_log("error", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end })
end
