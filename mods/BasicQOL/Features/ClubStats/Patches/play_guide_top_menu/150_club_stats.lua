BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}

if BasicQOL.club_stats_visit == nil then
  BasicQOL.club_stats_visit = {
    PAGE = VRFW.crc32("basicqol_club_stats_menu"),
    HEADER_TYPE = 13,
    GUIDE_PAGE = { {text = VRFW.crc32("BasicQOL.ClubStats.Sort"), icon = VRFW.menu_keys.GLYPH_FUNC2,
                    command = VRFW.crc32("CMD_FUNC2")} },
    co = nil,
  }
end

local CS = BasicQOL.club_stats_visit
local Caseta = BasicQOL.page.caseta
local Log = BasicQOL.page.logger("BasicQOL club_stats")

local function Visit()
  local row = Caseta.leave(CS.PAGE, CS.HEADER_TYPE, VRFW.crc32("BasicQOL.ClubStats.Row"), CS.GUIDE_PAGE)
  Log("page open asked (row " .. tostring(row) .. ")")
  local how = Caseta.wait_closed(CS.PAGE)
  Caseta.go_back(row)
  Log("back from the page (" .. how .. ")")
end

if BasicQOL.club_stats_visit.hooked == nil then
  BasicQOL.club_stats_visit.hooked = true
  CS.open = Caseta.visits(CS, Visit, Log, function() CS.co = nil end)
end
BasicQOL.club_stats = { open = CS.open }
