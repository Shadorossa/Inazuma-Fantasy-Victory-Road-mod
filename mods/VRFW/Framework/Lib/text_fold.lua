-- Accent and case folding of UTF-8 text, for search keys and sorting names. Call: at load or in a handler.
-- Accent and case folding of a UTF-8 text, for search keys and name grouping.
local M = {}

local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"

--- VRFW.text_fold.chars(s): the UTF-8 characters of s, as a list. Call: at load or in a handler.
function M.chars(s)
  local out = {}
  for ch in tostring(s or ""):gmatch(UTF8_CHAR) do
    out[#out + 1] = ch
  end
  return out
end

--- VRFW.text_fold.fold(s): s in lower case without accents (for comparing names; folded in Rust). Call: at load or in a handler.
function M.fold(s)
  return VRFW.fold_text(tostring(s or ""))
end

--- VRFW.text_fold.fold_upper(s): s in upper case, accented Latin letters included (folded in Rust). Call: at load or in a handler.
function M.fold_upper(s)
  return VRFW.fold_text_upper(tostring(s or ""))
end

--- VRFW.text_fold.fill_template(text, ...): text with {1}..{9} replaced by the arguments. Call: at load or in a handler.
function M.fill_template(text, ...)
  local args = { ... }
  return (tostring(text or ""):gsub("{(%d)}", function(k)
    local v = args[tonumber(k)]
    if v == nil then
      return ""
    end
    return tostring(v)
  end))
end

return M
