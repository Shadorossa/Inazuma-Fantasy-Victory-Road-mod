-- lua_patch.scope: every (registers a home stadium provider at load)

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.HomeStadium = VictoryRoadDeluxe.HomeStadium or {}
do
  local H = VictoryRoadDeluxe.HomeStadium
  H.CMD = {
    LIST = VRFW.commands.VICTORYROADDELUXE_HOME_STADIUM_LIST,          -- CMND_VICTORYROADDELUXE_HOME_STADIUM_LIST () -> { { map, item, photo, photo_off, series }, … }
    SEASONS = VRFW.commands.VICTORYROADDELUXE_HOME_STADIUM_SEASONS,   -- CMND_VICTORYROADDELUXE_HOME_STADIUM_SEASONS () -> { { series, atlas, sprite, atlas_off, sprite_off }, … }
    GET = VRFW.commands.VICTORYROADDELUXE_HOME_STADIUM_GET,           -- CMND_VICTORYROADDELUXE_HOME_STADIUM_GET (set) -> map
    SET = VRFW.commands.VICTORYROADDELUXE_HOME_STADIUM_SET,           -- CMND_VICTORYROADDELUXE_HOME_STADIUM_SET (set, map) -> ok
    ITEM_NUM = VRFW.commands.GET_ITEM_NUM,
    MAP_NAME = VRFW.commands.GET_MAP_NAME,      -- CMND_GET_MAP_NAME (map) -> name
    LOG = VRFW.commands.VRFW_LOG,           -- CMND_VRFW_LOG
  }

  function H.log(...)
    VRFW.host.command(H.CMD.LOG, "home_stadium", ...)
  end

  -- the team dock's home stadium (map crc), 0 = none
  function H.get(set)
    if type(set) ~= "number" or set < 0 then return 0 end
    local map = VRFW.host.command(H.CMD.GET, set)
    return VRFW.ids.unsigned(map)
  end

  function H.set(set, map)
    local done = VRFW.host.command(H.CMD.SET, set, map or 0)
    return done == true
  end

  -- the seasons with a stadium, in the order of their tabs
  function H.seasons()
    local list = VRFW.host.command(H.CMD.SEASONS)
    if type(list) ~= "table" then
      H.log("no seasons from the module's script")
      return {}
    end
    return list
  end

  -- every stadium a team can have at home, in the game's order: { map, item, name, own, photo, photo_off, series }; one whose
  -- condition is no ticket is left out
  function H.stadiums()
    local out = {}
    local list = VRFW.host.command(H.CMD.LIST)
    if type(list) ~= "table" then
      H.log("no stadium list from the module's script")
      return out
    end
    for _, st in ipairs(list) do
      local map, item = tonumber(st.map), tonumber(st.item)
      if map ~= nil and map ~= 0 and item ~= nil and item >= 0 then
        local held = item > 0 and VRFW.host.command(H.CMD.ITEM_NUM, item) or 0
        local name = VRFW.host.command(H.CMD.MAP_NAME, map)
        out[#out + 1] = { map = map, item = item, name = type(name) == "string" and name or "", photo = st.photo, photo_off = st.photo_off,
          own = item == 0 or type(held) == "number" and held > 0, series = st.series }
      end
    end
    return out
  end

  if type(VRFW.home_stadium) == "table" and type(VRFW.home_stadium.register) == "function" then
    VRFW.home_stadium.register("VictoryRoadDeluxe.home_stadium_dock", function(set) return H.get(set) end)
  end
end
