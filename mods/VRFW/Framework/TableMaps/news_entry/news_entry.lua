-- Computed values of the type `news_entry`. A function that returns nil leaves the cell of an edited notice as it is.

local M = {}

-- Whether the entry changes a notice (`[[edit]]`) and adds none.
local function edits(entry)
  return entry.target ~= nil
end

-- The id of the entry's row or text named `part`.
local function own(entry, part)
  return crc32(entry.mod .. ".news." .. entry.key .. "." .. part)
end

-- Whether the entry's `without` names `part`.
local function is_without(entry, part)
  for _, name in ipairs(entry.without or {}) do
    if name == part then
      return true
    end
  end
  return false
end

-- The text id of place `part`: none when the entry goes without it, its own text when it has one, else `default`.
local function text_id(entry, part, default)
  if is_without(entry, part) then
    return 0
  end
  if entry[part] ~= nil then
    return own(entry, part)
  end
  if edits(entry) then
    return nil
  end
  return default
end

-- The banner's title: the detail title's text, or none when `banner_title = false` (the picture carries its own lettering).
function M.banner(entry)
  return text_id(entry, "banner", entry.banner_title ~= false and own(entry, "title") or 0)
end

-- The banner's two lines: the detail title's text with `overview_title = true` (the game's update news show their text
-- there, under the picture's lettering), else none.
function M.summary(entry)
  return text_id(entry, "summary", entry.overview_title == true and own(entry, "title") or 0)
end

-- The line under the banner.
function M.footer(entry)
  return text_id(entry, "footer", 0)
end

-- The detail window's title.
function M.title(entry)
  return text_id(entry, "title", 0)
end

-- The detail window's text.
function M.body(entry)
  return text_id(entry, "body", 0)
end

-- The banner picture of an edited notice: the entry's own when it gives one.
function M.picture(entry)
  if entry.image ~= nil then
    return own(entry, "picture")
  end
  return nil
end

-- The star of the banner: the entry's own, or none with `badge = "none"` (the game then hides it).
function M.badge(entry)
  if entry.badge == "none" then
    return 0
  end
  return own(entry, "badge")
end

-- The game's empty lettering (banner02_0001.g4tx), as its titled notices use.
local NO_LETTERING = 729228751

-- The lettering over the picture.
function M.lettering(entry)
  if is_without(entry, "lettering") then
    return NO_LETTERING
  end
  if entry.lettering ~= nil then
    return own(entry, "lettering")
  end
  if edits(entry) then
    return nil
  end
  return NO_LETTERING
end

-- Whether the notice tells of something to come.
function M.advance(entry)
  if entry.advance == nil and edits(entry) then
    return nil
  end
  return entry.advance == true
end

-- The condition the notice shows under: its flag is on.
function M.condition(entry)
  if is_without(entry, "flag") then
    return ""
  end
  if entry.flag ~= nil then
    return flag_condition(entry.flag)
  end
  return nil
end

-- Part `at` (1 to 5: year, month, day, hour, minute) of the time `field` holds, "2026-12-24 18:00" in UTC.
local function time_part(entry, field, at)
  if is_without(entry, field) then
    return 0
  end
  local written = entry[field]
  if written == nil then
    if edits(entry) then
      return nil
    end
    return 0
  end
  local parts = { string.match(written, "^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$") }
  if #parts == 0 then
    error(field .. " = \"" .. written .. "\" is written \"2026-12-24 18:00\" (UTC)")
  end
  return tonumber(parts[at])
end

for at = 1, 5 do
  M["from_" .. at] = function(entry)
    return time_part(entry, "from", at)
  end
  M["until_" .. at] = function(entry)
    return time_part(entry, "until", at)
  end
end

return M
