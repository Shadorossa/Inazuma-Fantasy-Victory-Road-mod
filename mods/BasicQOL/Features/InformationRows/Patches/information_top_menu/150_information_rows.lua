-- BasicQOL rows «Victory Gallery», «Scene Archives», «Help» and «Achievements» of «Information», below the game's own
-- (docs/framework/list-rows.md §3.3): each opens its page of the game's «Player Guide» straight away
-- (Patches/play_guide_top_menu/140_information_pages.lua) and comes back to its row.
if VRFW.list_rows ~= nil and VRFW.page_visit ~= nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local Rows = VRFW.list_rows
  local STEM = "information_top_menu"
  local MENU = crc32(STEM)
  local LIST = crc32("mainmenu90_11_list_item_middle")
  local HUB = "play_guide_top_menu"
  local BANNERS_LIVE = 3371594179    -- menu (on): the banner list takes the pointer (retail off while another menu is up)
  local ARCHIVE_OPEN = 1083317456    -- answers true once the player may replay scenes (the game's own test)
  -- top to bottom; text and help: the game's own of the page's row in its «Player Guide»
  local ROWS = {
    { name = "victory_gallery", text = 3868517074, help = 2256153118 },
    { name = "scene_archive", text = 407812932, help = 238920642,
      enabled = function() return VRFW.host.command(ARCHIVE_OPEN) == true end },
    { name = "help", text = 1172051184, help = 1752451890 },
    { name = "achievements", text = 2819733787, help = 2985442633 },
  }

  -- The screen's lists take the focus and the pointer, or not (as the game does round its advent calendar).
  local function Live(on)
    VRFW.host.set_local(STEM, "flag", on)
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, LIST, on)
    VRFW.host.menu_command(BANNERS_LIVE, on)
  end

  for _, r in ipairs(ROWS) do
    Rows.add(Rows.INFORMATION, {
      id = "BasicQOL.information_rows." .. r.name,
      row = BasicQOL.page.INFORMATION_ROW[r.name],
      text = r.text,
      help = r.help,
      enabled = r.enabled,
      icon = { crc32("basicqol_" .. r.name .. "_on"), crc32("basicqol_" .. r.name .. "_off") },
      run = function()
        Live(false)
        if VRFW.page_visit.open_over(MENU, HUB, r.name) then Live(true) end
      end,
    })
  end
end
