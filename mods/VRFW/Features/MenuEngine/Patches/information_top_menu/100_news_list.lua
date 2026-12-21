-- «Información» showing a side list (VRFW.news_list, docs/framework/news-entry.md §1.4): the header's sub title shows the
-- list's title each time the game writes it; the screen shows only the banner list (its tab list on the left, the tab's
-- guide line and the «new» mark are hidden, the focus starts on the banners and never goes back to the tabs: Back on the
-- banners closes the screen as Back on the tabs does); the list's flag goes off when the screen closes, so the next
-- screen shows the game's list and tabs again.
if VRFW.news_list_screen == nil then
  local C = VRFW.commands
  local S = {
    HEADER = VRFW.crc32("mainmenu90_01_header"),
    SUB_TITLE = VRFW.crc32("_text_sub_title02"),  -- the group's name the game writes in OnChangeLayerGroup
    TABS = VRFW.crc32("mainmenu90_11_list_item_middle"),
    BANNERS = VRFW.crc32("info01_02_banner_list_locator"),
    -- shown only with the tabs: the focused tab's guide line and the advent calendar's «new» mark on the first tab
    HIDDEN = {
      [VRFW.crc32("mainmenu90_11_list_item_middle")] = true,
      [VRFW.crc32("mainmenu90_05_content_guide_line01")] = true,
      [VRFW.crc32("cmn01_10_new_icon_for_content")] = true,
    },
    -- the retail cfg's OnFunction ids on the banner list: Back (focus to the tabs, with the back sound) and the left
    -- key (focus to the tabs)
    BANNERS_BACK = 2856366144,
    BANNERS_LEFT = 2071975741,
    active = false,  -- this screen opened on a side list: read once at OnInit, so no frame asks the game
  }
  --- Internal: «Información»'s side list glue.
  VRFW.news_list_screen = S

  VRFW.host.on("information_top_menu", "OnInit", {
    id = "VRFW.news_list_screen.open",
    phase = "after",
    fn = function()
      S.active = VRFW.news_list.title() ~= nil
    end,
  })

  VRFW.host.hook_command(C.SET_MENU_TEXT_STRING, function(nxt, id, layer, node, text, ...)
    if S.active and layer == S.HEADER and node == S.SUB_TITLE then
      local title = VRFW.news_list.title()
      if title ~= nil then
        local shown = VRFW.host.command(C.VRFW_TEXT_GET, title)
        if type(shown) == "string" and shown ~= "" then
          return nxt(id, layer, node, shown, ...)
        end
      end
    end
    return nxt(id, layer, node, text, ...)
  end, "VRFW.news_list_screen.title", { menu = true })

  -- the tabs, their guide line and the «new» mark hide at their setup
  VRFW.host.on("information_top_menu", "OnSetupLayer", {
    id = "VRFW.news_list_screen.hide_tabs",
    phase = "after",
    fn = function(_, layer, index)
      if S.active and S.HIDDEN[layer] then
        VRFW.host.menu_command(C.SET_LAYER_VISIBLE, layer, index or 0, false)
      end
    end,
  })

  -- the focus goes to the banners once their list has opened (the game's own switch, as its right key does)
  VRFW.host.on("information_top_menu", "OnOpenEndLayer", {
    id = "VRFW.news_list_screen.focus",
    phase = "after",
    fn = function(_, layer)
      if S.active and layer == S.BANNERS then
        ChangeFocusNoticeBannerEnabled(true, false)
      end
    end,
  })

  -- never back to the hidden tabs: not by the game's switch, nor by the pointer over the screen's left half
  VRFW.host.on("information_top_menu", "ChangeFocusNoticeBannerEnabled", {
    id = "VRFW.news_list_screen.keep_focus",
    phase = "around",
    fn = function(nxt, on, ...)
      if S.active and on ~= true then
        return
      end
      return nxt(on, ...)
    end,
  })
  VRFW.host.on("information_top_menu", "ChangeFocusNoticeBannerEnabledByMouse", {
    id = "VRFW.news_list_screen.keep_pointer",
    phase = "around",
    fn = function(nxt, ...)
      if S.active then
        return
      end
      return nxt(...)
    end,
  })

  -- Back on the banners closes the screen (the game's Back on the tabs); the left key does nothing
  VRFW.host.on("information_top_menu", "OnFunction", {
    id = "VRFW.news_list_screen.back",
    phase = "around",
    fn = function(nxt, a1, ...)
      if S.active and a1 == S.BANNERS_BACK then
        return OnBack(S.TABS)
      end
      if S.active and a1 == S.BANNERS_LEFT then
        return
      end
      return nxt(a1, ...)
    end,
  })

  VRFW.host.wrap("FinalizeMenu", function(retail)
    return function(...)
      S.active = false
      VRFW.news_list.close()
      return retail(...)
    end
  end)
end
