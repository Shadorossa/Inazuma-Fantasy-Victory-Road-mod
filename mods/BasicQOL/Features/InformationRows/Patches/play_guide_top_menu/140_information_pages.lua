-- «Help», «Victory Gallery», «Scene Archives» and «Achievements», the pages of the game's «Player Guide», open straight away
-- for the rows of «Information» (Patches/information_top_menu/150_information_rows.lua), as its own rows opened them.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.information_pages == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local Frame = BasicQOL.page.frame
  local Log = BasicQOL.page.logger("BasicQOL information_pages")
  local ARCHIVE = crc32("scene_archive_menu")
  local GALLERY = crc32("gallery_menu")
  local HELP = crc32("help_menu")
  local ACHIEVEMENTS = crc32("activity_menu")
  local HEADER = crc32("mainmenu90_01_header")
  local HELP_TABS_ALL = 4            -- the tab set the game's own row asks for
  -- header, title: the retail header of the page; prepare: before it opens; guide: its footer (none = the frame's);
  -- opened: right after
  local PAGES = {
    help = { page = HELP, header = 8, title = 1172051184, prepare = function()
      for key, value in pairs({ [VRFW.menu_keys.HELP_TABS] = HELP_TABS_ALL, [VRFW.menu_keys.HELP_CLOSER] = HELP }) do
        VRFW.param.replace(key, value)
      end
    end },
    victory_gallery = { page = GALLERY, header = 9, title = 3868517074, prepare = function()
      SetDisplaySoccerTopCommonBgImage(false)
    end },
    scene_archive = { page = ARCHIVE, header = 15, title = 407812932 },
    achievements = { page = ACHIEVEMENTS, header = 14, title = 2819733787, guide = {}, opened = function()
      VRFW.host.menu_command(C.SET_SPRITE, HEADER, 4153539961 --[[#/menu/100_mainmenu/mainmenu90/mainmenu90_01/<LG>/mainmenu90_01.g4tx]],
        crc32("icon_header_activity01"), crc32("icon_header_main_dmy01"), 0, 0)
      VRFW.host.menu_command(C.SET_MESH_VISIBLE, HEADER, crc32("_icon_header_main_dmy01"), true, 0)
      VRFW.host.menu_command(C.SET_DRAW_PRIORITY, HEADER, 0, 570, true)
    end },
  }
  BasicQOL.information_pages = PAGES

  local function Visit(step, spec)
    if spec.prepare ~= nil then spec.prepare() end
    Frame:leave(spec.page, spec.header, spec.title, spec.guide)
    if spec.opened ~= nil then spec.opened() end
    coroutine.yield()
    Frame:fade_in()
    VRFW.menu.wait_closed(spec.page)
    -- a replayed scene takes the screen: the frame goes with the archive, as in the game
    if spec.page == ARCHIVE and VRFW.host.command(C.GET_TEMP_BIT_FLAG, VRFW.page_visit.SCENE_REPLAY) == true then
      VRFW.host.command(C.CLOSE_MENU_OBJECT, Frame.MENU)
      return
    end
    -- after a replayed scene «Information» is not under the page: it opens again, on the page's row
    if VRFW.host.menu_command(C.IS_SCENE_ROOT) == true then
      VRFW.list_rows.focus_next(VRFW.list_rows.INFORMATION, BasicQOL.page.INFORMATION_ROW[step])
    end
    Frame:go_back()
  end

  for step, spec in pairs(PAGES) do
    local state = { co = nil }
    Frame:direct(step, Frame:visits(state, function() Visit(step, spec) end, Log, function() state.co = nil end))
  end
end
