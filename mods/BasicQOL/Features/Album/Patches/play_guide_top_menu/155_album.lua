BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}

if BasicQOL.album_visit == nil then
  BasicQOL.album_visit = {
    C = { CLOSE_MENU = VRFW.commands.CLOSE_MENU_OBJECT, LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE },
    PAGE = VRFW.crc32("basicqol_album_menu"),
    PLATE = VRFW.crc32("personal_plate_menu"),                   -- personal_plate_menu (opened by the page)
    BACKGROUND = VRFW.crc32("mainmenu90_00_background"),
    HEADER_TYPE = 9,
    TITLE = VRFW.crc32("BasicQOL.Album.Row"),
    -- The step the top bar's album entry declares (Features/TopBar/top_bar.toml).
    TOP_BAR_STEP = "album",
    -- menu news (a menu opened or closed somewhere, VRFW.menu.presence.on_change) heard during a visit
    news = 0,
    co = nil,
  }
end

local AL = BasicQOL.album_visit
local Page = BasicQOL.page
local Caseta = Page.caseta
local Log = Page.logger("basicqol album")

-- the page's cross-call when its multiple selection opens or closes: the footer lives in this menu
function AL.guide(multi)
  Caseta:guide(Page.album_guide(multi == true))
end

-- the page's cross-call around a window with its own footer (the quick settings panel): the album's footer lives in
-- this menu, so it is hidden here while the window is up and shown again after (docs/framework/footer-prompts.md §6.5)
function AL.footer_shown(on)
  if on then
    VRFW.bottom_bars.show(AL.hidden_bars)
    AL.hidden_bars = nil
  elseif AL.hidden_bars == nil then
    AL.hidden_bars = VRFW.bottom_bars.hide(VRFW.bottom_bars.guides())
  end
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
rawset(_ENV, "BasicQOL.album_visit.footer_shown", AL.footer_shown)

-- [config.album] plate_close_seconds: the most the visit waits for a player plate the page left open to close.
local function PlateCloseSeconds()
  return VRFW.host.config("BasicQOL", "album.plate_close_seconds", "number")
end

-- The menu camera is not kept here: the player plate's model (VictoryRoadDeluxe's page model) saves the camera offset
-- before it moves it and gives it back at its release; the retail plate never moves it.
local function Visit()
  VRFW.menu.presence.on_change("BasicQOL.album_visit", function() AL.news = AL.news + 1 end)
  local row = Caseta:leave(AL.PAGE, AL.HEADER_TYPE, AL.TITLE, Page.album_guide(false))
  Log("page open asked (row " .. tostring(row) .. ")")
  local how = Caseta:wait_closed(AL.PAGE)
  Background(true)
  -- a plate the page left open is asked to close, and asked again at each menu news while it is still there (a close
  -- asked while it still opened is not taken); its presence is kept until a menu opens or closes (VRFW.menu.presence)
  local wait, asked_at = nil, nil
  while VRFW.menu.presence.ask(VRFW.commands.IS_EXIST_MENU, AL.PLATE) do
    if wait == nil then
      wait = VRFW.key_repeat.wait_seconds(PlateCloseSeconds())
      wait:start()
    elseif wait:over() then
      Log("the player plate did not close within " .. PlateCloseSeconds() .. " s: back to the Caseta with it open")
      break
    end
    if asked_at ~= AL.news then
      VRFW.host.command(AL.C.CLOSE_MENU, AL.PLATE)
      asked_at = AL.news
    end
    coroutine.yield()
  end
  Page.album_plate_release()
  Caseta:go_back(row)
  Log("back from the page (" .. how .. ")")
end

if BasicQOL.album_visit.hooked == nil then
  BasicQOL.album_visit.hooked = true
  AL.open = Caseta:visits(AL, Visit, Log,
    function() AL.co, AL.background_on = nil, nil end,
    function() Background(true) end)
  Caseta:opens_on_step(AL.TOP_BAR_STEP, AL.open, Log)
end
BasicQOL.album = BasicQOL.album or {}
BasicQOL.album.open = AL.open
