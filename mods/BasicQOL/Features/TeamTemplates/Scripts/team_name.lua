-- vrfw: after = "team_templates.lua"
-- Team dock names: how long a name the keyboard takes and how wide names are fitted (options.toml [config.team_name]),
-- answered to the graft basicqol_team_name.
BasicQOL = BasicQOL or {}
BasicQOL.TeamName = BasicQOL.TeamName or {}

-- The longest name the save keeps is 0x80 bytes of UTF-8; 31 characters fit any script.
local MAX_LENGTH = VRFW.config("team_name.max_length", 24, 1, 31)
local ROOM = VRFW.config("team_name.room", 436, 50, 1920)
local STYLE = VRFW.config("team_name.style", "")

-- The style keys (crc32 of the style names) a wide name steps through, as "key,key".
local function fit_list()
  if STYLE == "" then return "" end
  local keys = {}
  for _, name in ipairs(VRFW.config("team_name.fit_styles", {})) do
    if type(name) == "string" and name ~= "" then
      keys[#keys + 1] = tostring(VRFW.crc32(name))
    else
      VRFW.warn("options.toml [config.team_name] fit_styles: " .. tostring(name) .. " is not a style name: left out")
    end
  end
  return table.concat(keys, ",")
end
local FIT_STYLES = fit_list()

--- CMND_BASICQOL_TEAM_NAME_SETTINGS: max length (characters), room (px), the dock's own style key (0 = no fit), the fit
--- style keys (comma-separated).
function BasicQOL.TeamName.Settings()
  return MAX_LENGTH, ROOM, STYLE ~= "" and VRFW.crc32(STYLE) or 0, FIT_STYLES
end
