-- lua_patch.scope: lazy
-- VRFW › skill info: the fields of CMND_GET_SOCCER_SKILL_INFO (move, field) -> known, value, named once for every
-- menu VM that reads a move's facts. Data only: no engine call at load time.
if VRFW.skill_info == nil then
  --- Advanced: Namespace: the field numbers of CMND_GET_SOCCER_SKILL_INFO (move, field) -> known, value.
  VRFW.skill_info = {
    NAME_FIELD = 4,       -- the move's name text id
    CATEGORY_FIELD = 9,   -- the move's skill table category
  }
end
