-- BasicQOL sub window size: a list sub window (type 0) grows with its rows instead of scrolling past two, up to
-- options.toml [config.sub_window] max_rows.
BasicQOL = BasicQOL or {}
if BasicQOL.window_size == nil and type(SetupWindowParams) == "function" and type(getMaxParamNum) == "function"
    and type(GetWindowLayerName) == "function" then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local W = {
    LAYER = crc32("win05_13_sub_list_locator"),
    PANEL_NODES = { crc32("_list_sub_base01"), crc32("_list_sub_ring01") },
    -- The rows the window's layout shows, the px per row (its _listNN anchors) and from the panel top to the first row.
    LAYOUT_ROWS = 2,
    LIST_ROW_PX = 70,
    PANEL_TOP_TO_ROWS = 119,
    rows = nil,
    size = nil,
  }
  BasicQOL.window_size = W
  local log = VRFW.logger.new("BasicQOL window_size")

  -- The panel's quad size from options.toml [config.sub_window] (read once), or nil when a value is missing.
  local function size()
    if W.size == nil then
      local get = function(key) return VRFW.host.command(C.VRFW_CONFIG_GET, "BasicQOL", "sub_window." .. key) end
      local width, height, mask, rows = get("panel_width"), get("panel_height"), get("mask_height"), get("max_rows")
      if type(width) ~= "number" or type(height) ~= "number" or type(mask) ~= "number" or type(rows) ~= "number" then
        log("options.toml [config.sub_window] panel_width / panel_height / mask_height / max_rows missing: the window keeps its size")
        W.size = false
      else
        W.size = { width = width, height = height, mask = mask, max_rows = rows }
      end
    end
    return W.size or nil
  end

  -- The quads' height that shows a panel of `rows` rows, and that panel's visible height.
  local function panel_height(s, rows)
    local shown = math.min(s.max_rows, rows)
    if shown <= W.LAYOUT_ROWS then
      return s.height, s.mask
    end
    local wanted = W.PANEL_TOP_TO_ROWS + W.LIST_ROW_PX * shown
    local clip = s.mask + W.LIST_ROW_PX * (shown - W.LAYOUT_ROWS)
    return math.floor(s.height * wanted / clip + 0.5), wanted
  end

  VRFW.host.wrap("SetupWindowParams", function(setup)
    return function(count, texts, kind, ...)
      local r = table.pack(setup(count, texts, kind, ...))
      local rows = getMaxParamNum(count, kind)
      W.rows = type(rows) == "number" and rows or nil
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.window_size.SetupWindowParams" })

  VRFW.host.wrap("OnOpenLayer", function(open)
    return function(layer, idx, ...)
      local r = table.pack(open(layer, idx, ...))
      if W.rows ~= nil and (idx or 0) == 0 and layer == W.LAYER and layer == GetWindowLayerName() then
        local s = size()
        if s ~= nil then
          local height, visible = panel_height(s, W.rows)
          for _, node in ipairs(W.PANEL_NODES) do
            VRFW.host.menu_command(C.NODE_SIZE, layer, 0, node, s.width, height)
          end
          log("rows", W.rows, "panel", visible, "px, quads", height)
        end
        W.rows = nil
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.window_size.OnOpenLayer" })
end
