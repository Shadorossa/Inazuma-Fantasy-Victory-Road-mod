--- Advanced: Library: formation places and classes from formation_config.

local _, warn = VRFW.logger("formation_places")

local M = {}
-- formation id -> classes, every formation of formation_config (built once per VM): [formation id] = { [position no] =
-- class, n = places }, the prebuilt table `formation_classes` (built in Rust: prebuilt/formation_classes.rs)
local FORMS = nil
local UNREADABLE_WARNED = false

--- Internal: Reads (built in Rust, kept between starts) every formation's classes; a script calls it at load so a match call stays short.
function M.prepare()
  if FORMS then return FORMS end
  local ok, all = pcall(VRFW.prebuilt, "formation_classes")
  if ok and type(all) == "table" and all.missing == nil then
    FORMS = all
  else
    FORMS = {}
    if not UNREADABLE_WARNED then
      UNREADABLE_WARNED = true
      warn("formation_config not readable (" .. tostring(ok and type(all) == "table" and all.missing or all) .. ")")
    end
  end
  return FORMS
end

--- Advanced: The position classes of formation `id`; nil when unknown.
function M.classes(id)
  return M.prepare()[id]
end

return M
