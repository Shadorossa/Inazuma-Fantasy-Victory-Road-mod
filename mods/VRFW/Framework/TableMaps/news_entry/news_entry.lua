-- Computed values of the type `news_entry`.

local M = {}

-- The banner's title text id: the entry's title text row, or 0 when `banner_title = false` (the picture carries its own lettering).
function M.banner_title(entry)
  if entry.banner_title == false then
    return 0
  end
  return crc32(entry.mod .. ".news." .. entry.key .. ".title")
end

return M
