-- BasicQOL team lists: what the team commands window hands to the goal celebration list (one source for both menus).
BasicQOL = BasicQOL or {}
BasicQOL.team_lists = BasicQOL.team_lists or {}
local Lists = BasicQOL.team_lists
-- Parameter store: the team list the celebration menu opens as; absent = the retail celebration list.
Lists.MODE_KEY = @crc:BasicQOL_team_list_mode@
-- Parameter store: the team type (squad) of the dock that opened the list.
Lists.TEAM_TYPE_KEY = @crc:BasicQOL_team_list_team_type@
-- The team lists, by mode value.
Lists.SHIRT_NUMBERS = 1
Lists.AI_ROLES = 2
