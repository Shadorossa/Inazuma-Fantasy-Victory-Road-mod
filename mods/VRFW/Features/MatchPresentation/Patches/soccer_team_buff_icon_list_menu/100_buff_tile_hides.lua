--- Internal: table of the team buff row's tile show / hide memo (soccer_team_buff_icon_list_menu).
VRFW.buff_tile_hides = type(VRFW.buff_tile_hides) == "table" and VRFW.buff_tile_hides or {}
do
  local B = VRFW.buff_tile_hides
  -- Retail Step hides the special tactics tile and the technical combo tile again on every frame while neither runs
  -- (UpdateSuperTacticsBuffIcon with no special tactics, UpdateTechnicalComboBuffIcon with no combo of this team):
  -- five layer and mesh commands each, about 600 a second in a match (owner log 2026-12-11), and each hide drops the
  -- menu's kept shown answers (VRFW.host.layers). A tile's state comes only from these two functions and its layer's
  -- own callbacks, so a call that repeats the last one sent for the same instance is left out: the tile stays as that
  -- call left it. A layer callback of the tile (set up, opened, closed) or the menu's end forgets what was sent.
  local TILES = {
    SetVisibleSuperTacticsBuffIcon = 2849833820,     -- soccer00_51_team_buff_icon_super_tactics
    SetVisibleTechnicalComboBuffIcon = 2861847060,   -- soccer00_51_team_buff_icon_technical_combo
  }
  local sent = {}   -- layer -> instance -> the shown flag last sent

  local function forget(layer)
    if layer == nil then
      for k in pairs(sent) do sent[k] = nil end
    else
      sent[layer] = nil
    end
  end

  local function memo(layer, retail)
    return function(instance, on, ...)
      local key = instance == nil and 0 or instance
      local kept = sent[layer]
      if kept ~= nil and kept[key] == on then
        return
      end
      retail(instance, on, ...)
      kept = kept or {}
      kept[key] = on
      sent[layer] = kept
    end
  end

  if not B.wrapped then
    --- Internal: true once this script tried to wrap the tile show / hide functions.
    B.wrapped = true
    local log = VRFW.logger.new("VRFW buff tile hides")
    -- the callbacks first: without them a kept flag could outlive the tile's setup, so nothing is left out
    local hooked = true
    for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnCloseLayer", "FinalizeMenu" }) do
      local ok, why = VRFW.host.wrap_once(point, "VRFW.buff_tile_hides", function(previous, layer, ...)
        forget(point ~= "FinalizeMenu" and layer or nil)
        return previous(layer, ...)
      end, { create = true })
      if not ok then
        hooked = false
        log("no " .. point .. " wrap (" .. tostring(why) .. "): the game's repeated tile hides are kept")
      end
    end
    for name, layer in pairs(TILES) do
      local retail = rawget(_ENV, name)
      if not hooked then
        break
      elseif type(retail) == "function" then
        _ENV[name] = memo(layer, retail)
      else
        log("no retail " .. name .. " in this script: its tile's repeated hides are kept")
      end
    end
  end
end
