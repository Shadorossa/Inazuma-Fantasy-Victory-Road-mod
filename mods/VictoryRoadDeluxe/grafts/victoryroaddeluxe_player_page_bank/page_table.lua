-- The bank's page table gets the PERFIL and ATRIBUTOS page types (player_page_common.lua is their one source).
for _, pageType in ipairs({VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE, VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE}) do
  @PAGE_TABLE@[#@PAGE_TABLE@ + 1] = pageType
end
-- A part's page joins it through VictoryRoadDeluxe.bank_page_requests ({type, after}: right after page type `after`, at
-- the end when that type is not listed); the part's patch may run before or after this block.
do
  local pageTable = @PAGE_TABLE@
  function VictoryRoadDeluxe.bank_page_apply()
    for _, request in ipairs(VictoryRoadDeluxe.bank_page_requests or {}) do
      local at, listed = #pageTable + 1, false
      for i, pageType in ipairs(pageTable) do
        listed = listed or pageType == request.type
        if pageType == request.after then
          at = i + 1
        end
      end
      if not listed then
        table.insert(pageTable, at, request.type)
      end
    end
  end
  VictoryRoadDeluxe.bank_page_apply()
  --- The page type of the bank's first plate page (the plate's page 0).
  function VictoryRoadDeluxe.bank_first_page_type()
    return pageTable[1] or 0
  end
end
