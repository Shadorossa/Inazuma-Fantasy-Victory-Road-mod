-- lua_patch.scope: every (wraps UpdateCrossplayGuideButton and OnFunction at load in the menus that have the crossplay switch)

-- VRFW › crossplay off (online guard, always on; docs/framework/online-guard.md section 5c). While VRFW loads the game's
-- crossplay switch («Juego multiplataforma», the Tab guide of the multiplayer menus) is off and cannot be switched on:
-- the framework refuses every call that would turn it on (online/guard.rs) and switches it off at the title
-- (title_menu_2/120_online_guard.lua). Here, in every menu that shows the switch, its guide always reads «off» with the
-- Tab icon dimmed, and Tab only plays the refusal sound.
do
  -- The retail switch: the network menus' guide writer (network_menu_inc) and the function key Tab sends.
  local GUIDE_WRITER = "UpdateCrossplayGuideButton"
  local SWITCH_KEY = VRFW.name_ids.cross
  local GUIDE_TEXT = VRFW.name_ids._text_crossplay01
  local OFF = false

  if VRFW.host ~= nil and type(_ENV[GUIDE_WRITER]) == "function" then
    -- (guide layer, crossplay allowed on this platform, crossplay on): the guide is always drawn off and dimmed.
    VRFW.host.wrap(GUIDE_WRITER, function(original)
      return function(layer, allowed, _)
        local r = table.pack(original(layer, allowed, OFF))
        VRFW.disabled_rows.dim_text(layer, 0, GUIDE_TEXT)
        return table.unpack(r, 1, r.n)
      end
    end, { id = "VRFW.crossplay_off.guide" })

    VRFW.host.wrap("OnFunction", function(original)
      return function(key, ...)
        if key == SWITCH_KEY then
          VRFW.disabled_rows.refuse()
          return
        end
        return original(key, ...)
      end
    end, { id = "VRFW.crossplay_off.OnFunction" })
  end
end
