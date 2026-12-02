-- lua_patch.scope: every (wraps CHARA_EDIT_MENU.IsCharacterIconType at load)

-- VRFW outfits › avatar dress check: an equip condition the retail per-character table does not name is not a character condition.
-- CHARA_EDIT_MENU.IsEnableDressIdBodyType (chara_edit_menu_inc) treats every item condition but 1, 3 and 4 that has a first
-- character as "one story character": it answers avatarParam == <retail table>[condition] and skips the per-body clothes check.
-- A condition a mod adds (ITEM_EQUIP_COND past the retail rows) has no entry there, so the retail code compared with nil and
-- greyed the costume out for every avatar. Such a condition is decided by the body check, as condition 0 is.
do
  local M = CHARA_EDIT_MENU
  local prev = type(M) == "table" and M.IsCharacterIconType or nil
  local dress = type(M) == "table" and M.IsEnableDressIdBodyType or nil
  if type(prev) == "function" and type(dress) == "function" and prev ~= VRFW.dress_condition_icon then
    local dbg = DEBUG_LIBRARY or VRFW.debug
    local named = nil
    -- The retail per-condition character table: the first table upvalue of IsEnableDressIdBodyType after _ENV.
    if dbg ~= nil and type(dbg.getupvalue) == "function" then
      for i = 1, 8 do
        local ok, name, v = pcall(dbg.getupvalue, dress, i)
        if not ok or name == nil then break end
        if type(v) == "table" and v ~= _ENV and v ~= _G then
          named = v
          break
        end
      end
    end
    if named ~= nil then
      local LOG = VRFW.commands.VRFW_LOG    -- CMND_VRFW_LOG
      local seen = {}
      --- Internal: Retail wrap: true only for a condition the retail per-character table names.
      VRFW.dress_condition_icon = function(cond, ...)
        local r = prev(cond, ...)
        if r and type(cond) == "number" and named[cond] == nil then
          if not seen[cond] then
            seen[cond] = true
            pcall(funcLuaCommand, LOG, "VRFW outfits: equip condition", tostring(cond), "is not in the retail character table: the body check decides")
          end
          return false
        end
        return r
      end
      M.IsCharacterIconType = VRFW.dress_condition_icon
    end
  end
end
