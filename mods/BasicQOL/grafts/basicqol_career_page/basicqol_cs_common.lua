do
  BasicQOL = BasicQOL or {}
  BasicQOL.career_page = BasicQOL.career_page or {}
  local S = BasicQOL.career_page
  S.TYPE = 6                          -- personal-plate page type (retail 0-4, 5 = Hiper page)
  S.PAGE = 5                          -- page index
  if VRFW.player_pages ~= nil then
    -- The page is hidden in the Battle Bay mode.
    VRFW.player_pages.add({name = "BasicQOL.Career", index = S.PAGE, type = S.TYPE, last = true, foreign = false,
      enabled = function()
        return not VRFW.mode.is("battle_bay")          -- kept until a menu changes (the page dots ask every frame)
      end,
      page_change = function(fname, orig, a1, a2, ...)
        if type(S.page_change) == "function" then
          return S.page_change(fname, orig, a1, a2, ...)
        end
        return orig(a1, a2, ...)
      end,
      decor = function(ptype)
        if type(S.decor) == "function" then
          S.decor(ptype)
        end
      end,
      plate_step = function(on, geo)
        if type(S.own_layout) == "function" then
          S.own_layout(on, geo)
        end
      end,
      hide = function()
        if type(S.hide) == "function" then
          S.hide()
        end
      end})
  end
end
