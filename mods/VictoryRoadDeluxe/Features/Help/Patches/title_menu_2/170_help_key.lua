-- VictoryRoadDeluxe › main menu help key (docs/framework/help-screen.md): V opens the game's Help screen on the Mods
-- tab alone (the help pages of every mod) instead of the retail balloon that described the focused tile. The prompt
-- at the bottom stays the retail one. Event-driven: the key starts a coroutine, Step resumes it only while it runs.
if VRFW.host ~= nil then
  local K = {
    STEM = "title_menu_2",
    ID = "VictoryRoadDeluxe.help_key",
    THIS_MENU = VRFW.crc32("title_menu_2"),
    HELP_MENU = "help_menu",
    -- Retail OnFunction id of the main menu's V key (CMD_FUNC3): it showed or hid the tile balloon.
    BALLOON_KEY = VRFW.menu_keys.MAIN_MENU_BALLOON,
    DECIDE_SOUND = VRFW.crc32("sy0080"),
    REFUSE_SOUND = VRFW.crc32("sy0003"),
  }
  local co = nil
  local log = VRFW.logger.new("VictoryRoadDeluxe help_key")

  -- Inside the coroutine: the Help screen over the main menu, Mods tab alone; the menu comes back when it closes.
  local function run_help()
    local category, _, _, mods_only = VRFW.host.command(VRFW.commands.VRFW_HELP_MODS_TAB)
    if category == nil or category == 0 or mods_only == nil or mods_only == 0 then
      log("no help page is declared: the key does nothing")
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, K.REFUSE_SOUND)
      return
    end
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, K.DECIDE_SOUND)
    local opened = VRFW.menu_over.run({
      menu = K.HELP_MENU,
      screen = K.THIS_MENU,
      -- hidden, not suspended: a resume opens every main menu layer again and the retail OnOpenLayer names the
      -- information banner a second time (docs/framework/help-screen.md §4); the game never suspends this menu
      keep_running = true,
      after = {
        { VRFW.menu_keys.HELP_TABS, mods_only },
        { VRFW.menu_keys.HELP_CLOSER, VRFW.crc32(K.HELP_MENU) },
      },
    })
    log("help screen", opened and "closed" or "never came up")
  end

  VRFW.host.on(K.STEM, "OnFunction", {
    id = K.ID,
    phase = "around",
    fn = function(nxt, key, ...)
      if key ~= K.BALLOON_KEY then
        return nxt(key, ...)
      end
      if co == nil then
        co = coroutine.create(run_help)
      end
    end,
  })

  VRFW.host.on(K.STEM, "Step", {
    id = K.ID .. ".step",
    phase = "after",
    fn = function()
      if co == nil then
        return
      end
      local ok, err = coroutine.resume(co)
      if not ok then
        log("help key failed:", tostring(err))
      end
      if not ok or coroutine.status(co) == "dead" then
        co = nil
      end
    end,
  })
end
