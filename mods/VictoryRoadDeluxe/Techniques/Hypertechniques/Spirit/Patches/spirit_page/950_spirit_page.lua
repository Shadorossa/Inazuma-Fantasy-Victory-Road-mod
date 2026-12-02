-- The Spirit page of the player page: declared only while the Spirit part is on, between the special moves and the
-- equipment; graft victoryroaddeluxe_spirit_page draws it (VictoryRoadDeluxe.spirit_page).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.SPIRIT_PAGE == nil then
  local Page = {
    NAME = "VictoryRoadDeluxe.Spirit",
    INDEX = 4,                  -- the page index (retail 0-3, Basic QOL's career 5, PERFIL 6, ATRIBUTOS 7)
    TYPE = 5,                   -- the plate page type the graft draws
    AFTER = "VRFW.Moves",       -- the special moves' page
    AFTER_TYPE = 1,             -- the special moves' page type, in the banks' page table
  }
  VictoryRoadDeluxe.SPIRIT_PAGE = Page

  -- The graft's drawing function `name`, nil in a screen without the graft (the parent menus and the banks).
  local function Drawing(name)
    local drawn = VictoryRoadDeluxe.spirit_page
    local fn = type(drawn) == "table" and drawn[name] or nil
    return type(fn) == "function" and fn or nil
  end

  if VRFW.player_pages ~= nil then
    VRFW.player_pages.add({name = Page.NAME, index = Page.INDEX, type = Page.TYPE, after = Page.AFTER,
      page_change = function(fname, under, a1, a2, ...)
        local change = Drawing("page_change")
        if change ~= nil then
          return change(fname, under, a1, a2, ...)
        end
        return under(a1, a2, ...)
      end,
      hide = function()
        local hide = Drawing("hide")
        if hide ~= nil then
          hide()
        end
      end})
  end

  -- The banks page through their own page table: the page joins it after the special moves (player page bank graft).
  local requests = VictoryRoadDeluxe.bank_page_requests or {}
  VictoryRoadDeluxe.bank_page_requests = requests
  requests[#requests + 1] = {type = Page.TYPE, after = Page.AFTER_TYPE}
  if type(VictoryRoadDeluxe.bank_page_apply) == "function" then
    VictoryRoadDeluxe.bank_page_apply()
  end
end
