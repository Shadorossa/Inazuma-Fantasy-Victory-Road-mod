-- The free match's class menu: the window behind the class cards (vsroute01_20 `_list_base03`) is cut to three rows
-- (Images/vsroute01_20.toml); when the opponent offers four classes (the anniversary battle during a saga week) it
-- takes the game's own four-row window ([config.free_match_class_window] of options.toml), once, when the cards open.
if VRFW.host ~= nil then
  local K = {
    CARDS = VRFW.ids.crc32("vsroute01_21_sub_list"),                 -- the class cards (opened after the window)
    WINDOW = VRFW.ids.crc32("vsroute01_20_list_locator"),            -- the window layer
    WINDOW_MESH = VRFW.ids.crc32("_list_base03"),                    -- the window mesh
    WINDOW_SLOT = VRFW.ids.crc32("list_base03"),                     -- its sprite slot
    WINDOW_ATLAS = VRFW.ids.crc32("#/menu/30_vsroute/vsroute01/vsroute01_20/vsroute01_20.g4tx"),
    FOUR_ROWS = 4,                                                   -- the window's attach points (_atc_list01..04)
    CONFIG = "free_match_class_window.",
  }
  local done = false                                                 -- once per opening (one VM per opening)

  local function config(key)
    return { VRFW.host.config_or_warn("VictoryRoadDeluxe", K.CONFIG .. key) }
  end

  local function grow(rows)
    if rows < K.FOUR_ROWS then
      return
    end
    local sprite, size = config("four_rows_sprite")[1], config("four_rows_size")
    if type(sprite) ~= "string" or type(size[1]) ~= "number" or type(size[2]) ~= "number" then
      return
    end
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, K.WINDOW, K.WINDOW_ATLAS, VRFW.ids.crc32(sprite), K.WINDOW_SLOT, 0, 0)
    VRFW.host.menu_command(VRFW.commands.NODE_SIZE, K.WINDOW, 0, K.WINDOW_MESH, size[1], size[2])
  end

  VRFW.host.wrap_once("OnOpenLayer", "VictoryRoadDeluxe.free_match_class_window", function(open, a1, ...)
    local r = table.pack(open(a1, ...))
    local classes = VRFW.free_match_classes and VRFW.free_match_classes.cache    -- the offered classes, read by the cards' open
    if a1 == K.CARDS and not done and type(classes) == "table" then
      done = true
      local ok, err = pcall(grow, #classes)
      if not ok then
        VRFW.host.note("soccer_vs_cpu_class_select_menu", "free_match_class_window: " .. tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end)
end
