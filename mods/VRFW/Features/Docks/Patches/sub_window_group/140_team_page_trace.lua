if VRFW.team_page_sub_window_trace == nil and type(SetupWindowParams) == "function" and type(OnOpenLayer) == "function" then
  local T = { logged = {} }
  --- Internal: trace state of the team page sub window.
  VRFW.team_page_sub_window_trace = T

  local function team_page()
    local editor = VRFW.team_editor
    return type(editor) == "table" and type(editor.foreign) == "function" and editor.foreign() ~= nil
  end

  local log = VRFW.logger.new("VRFW team editor")
  local function log_once(step, ...)
    if T.logged[step] or not team_page() then return end
    T.logged[step] = true
    log("sub window:", step, ...)
  end

  local function window_layer(layer)
    local ok, window = pcall(GetWindowLayerName)
    return ok and layer == window
  end

  VRFW.host.wrap("SetupWindowParams", function(setup)
    return function(count, texts, size, ...)
      --- Internal: set of sub-window log keys.
      T.logged = {}
      log_once("setup", "entries", count, "size code", size)
      -- TEMP (careerteam): tells the opener's trace (Docks/Patches/all/139_sub_window_trace.lua) the window set up
      if VRFW.sub_window_trace ~= nil then VRFW.param.set(VRFW.sub_window_trace.SETUP_KEY, 1) end
      return setup(count, texts, size, ...)
    end
  end, { id = "VRFW.team_page_sub_window_trace.SetupWindowParams" })

  -- Each layer callback logs once when the sub window's own layer opens, ends opening or closes.
  for name, step in pairs({ OnOpenLayer = "window layer opened", OnOpenEndLayer = "window layer open end", OnCloseLayer = "window layer closed" }) do
    VRFW.host.wrap(name, function(original)
      return function(layer, idx, ...)
        local r = table.pack(original(layer, idx, ...))
        if (idx or 0) == 0 and window_layer(layer) then log_once(step, layer) end
        return table.unpack(r, 1, r.n)
      end
    end, { id = "VRFW.team_page_sub_window_trace." .. name })
  end
end
