-- Computed values of the type `news_entry`.

local M = {}

-- The entry's title text row id.
local function title_id(entry)
  return crc32(entry.mod .. ".news." .. entry.key .. ".title")
end

-- The banner's title text id: the entry's title text row, or 0 when `banner_title = false` (the picture carries its own lettering).
function M.banner_title(entry)
  if entry.banner_title == false then
    return 0
  end
  return title_id(entry)
end

-- The banner's two-line overview text id: the entry's title text row with `overview_title = true` (the game's update news
-- show their text there, under the picture's lettering), else 0.
function M.overview_title(entry)
  if entry.overview_title == true then
    return title_id(entry)
  end
  return 0
end

return M
