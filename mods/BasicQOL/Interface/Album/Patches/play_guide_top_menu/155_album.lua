BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}

if BasicQOL.album_visit == nil then
  BasicQOL.album_visit = {
    C = { CLOSE_MENU = VRFW.commands.CLOSE_MENU_OBJECT, IS_MENU = VRFW.commands.IS_EXIST_MENU_OBJECT,
      CAM_GET = 1877348924, CAM_SET = 284729675, LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE },
    PAGE = VRFW.crc32("basicqol_album_menu"),
    PLATE = VRFW.crc32("personal_plate_menu"),                   -- personal_plate_menu (opened by the page)
    PLATE_FLAG = VRFW.crc32("BasicQOL.album_plate"),
    PLATE_CARD = VRFW.crc32("VRFW.plate_card"),
    CAM = VRFW.crc32("MenuCamera"),
    BACKGROUND = VRFW.crc32("mainmenu90_00_background"),
    HEADER_TYPE = 9,
    TITLE = VRFW.crc32("BasicQOL.Album.Row"),
    -- The step the top bar's album entry declares (Interface/TopBar/top_bar.toml).
    TOP_BAR_STEP = "album",
    CLOSE_AGAIN = 30, CLOSE_MAX = 600,
    CAM_AGAIN = {30, 90},
    co = nil,
  }
end

local AL = BasicQOL.album_visit
local Page = BasicQOL.page
local Caseta = Page.caseta
local Log = Page.logger("basicqol album")

-- the page's cross-call when its multiple selection opens or closes, and around a presentation (hidden): the footer lives in this menu
function AL.guide(multi, hidden)
  Caseta.guide(hidden == true and {} or Page.album_guide(multi == true))
end

local function Background(on)
  if AL.background_on == on then return end
  AL.background_on = on
  VRFW.host.menu_command(AL.C.LAYER_VISIBLE, AL.BACKGROUND, 0, on)
  Log("caseta background " .. (on and "shown" or "hidden"))
end

function AL.caseta_background(on)
  Background(on == true)
end

-- the album page cross-calls these two by their global names
rawset(_ENV, "BasicQOL.album_visit.guide", AL.guide)
rawset(_ENV, "BasicQOL.album_visit.caseta_background", AL.caseta_background)

local function Camera()
  local has, x, y, z = VRFW.host.command(AL.C.CAM_GET, AL.CAM)
  return (has == true and type(x) == "number") and {x, y or 0, z or 0} or nil
end

local function CameraBack(cam)
  if cam ~= nil then VRFW.host.command(AL.C.CAM_SET, AL.CAM, cam[1], cam[2], cam[3]) end
end

local function Visit()
  local cam = Camera()
  local row = Caseta.leave(AL.PAGE, AL.HEADER_TYPE, AL.TITLE, Page.album_guide(false))
  Log("page open asked (row " .. tostring(row) .. ")")
  Caseta.wait_closed(AL.PAGE)
  Background(true)
  local frames, asked = 0, nil
  while VRFW.host.menu_command(AL.C.IS_MENU, AL.PLATE) == true and frames < AL.CLOSE_MAX do
    if asked == nil or frames - asked >= AL.CLOSE_AGAIN then
      VRFW.host.command(AL.C.CLOSE_MENU, AL.PLATE)
      asked = frames
    end
    frames = frames + 1
    coroutine.yield()
  end
  if VRFW.param.has(AL.PLATE_FLAG) then VRFW.param.clear(AL.PLATE_FLAG) end
  if VRFW.param.has(AL.PLATE_CARD) then VRFW.param.clear(AL.PLATE_CARD) end
  CameraBack(cam)
  Caseta.go_back(row)
  Log("back from the page" .. (frames >= AL.CLOSE_MAX and " (the plate was still there)" or ""))
  local waited = 0
  for _, due in ipairs(AL.CAM_AGAIN) do
    while waited < due do
      waited = waited + 1
      coroutine.yield()
    end
    CameraBack(cam)
  end
end

if BasicQOL.album_visit.hooked == nil then
  BasicQOL.album_visit.hooked = true
  AL.open = Caseta.visits(AL, Visit, Log,
    function() AL.co, AL.background_on = nil, nil end,
    function() Background(true) end)
  Caseta.opens_on_step(AL.TOP_BAR_STEP, AL.open, Log)
end
BasicQOL.album = BasicQOL.album or {}
BasicQOL.album.open = AL.open
