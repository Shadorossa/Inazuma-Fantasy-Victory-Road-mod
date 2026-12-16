-- BasicQOL match HUD: the layout values of options.toml [config.hud_layout], read once at the first use inside a
-- callback (BasicQOL.hud_layout.NAME reads key `name`); included at the top of each file of this graft.
BasicQOL = BasicQOL or {}
BasicQOL.hud_layout = BasicQOL.hud_layout or {}
local hud_config = BasicQOL.hud_layout
-- Layout size of a 16:9 screen, and the distance between two guides the game stacks.
hud_config.SCREEN_W = 1920
hud_config.SCREEN_H = 1080
hud_config.CMDR_GAP = 57
-- The crc of the soccer08_08 atlas path (#/menu/00_soccer/soccer08/soccer08_08/<LG>/soccer08_08.g4tx).
local HUD_ATLAS_0808 = VRFW.crc32("#/menu/00_soccer/soccer08/soccer08_08/<LG>/soccer08_08.g4tx")
if getmetatable(hud_config) == nil then
  setmetatable(hud_config, {
    __index = function(t, name)
      if type(name) ~= "string" or name:upper() ~= name then
        return nil
      end
      local value = VRFW.host.config("BasicQOL", "hud_layout." .. name:lower(), "number")
      rawset(t, name, value)
      return value
    end,
  })
end
-- The value of options.toml [config.hud_layout] `key`, named as options.toml names it, through the same cache.
function BasicQOL.hud_layout_value(key)
  return hud_config[key:upper()]
end
