-- Original names library: the build of the original-name catalogue (derived table `original_names.catalogue`, module
-- form since 2026-12-11). It runs in a VM of its own (VRFW.derived): what it reads is recorded, so the kept catalogue
-- outlives an install that changes no input. No parts.
local Cat = require "lib/original_names_catalogue"
local T = require "lib/original_names_tables"

return function()
  local c = Cat.catalogue({}, T.text_key("ja", T.CHARA))
  local listed = 0
  for _ in pairs(Cat.assign(c)) do
    listed = listed + 1
  end
  return { cat = c, listed = listed }
end
