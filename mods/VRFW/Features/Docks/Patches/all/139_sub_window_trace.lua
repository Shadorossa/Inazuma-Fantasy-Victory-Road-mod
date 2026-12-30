-- lua_patch.scope: wraps MENU_DEF.OpenSubWindow MENU_DEF.OpenSubWindowDefault MENU_DEF.OpenSubWindowDisableBtnCB
-- TEMP (careerteam, 2026-12-06): why the team page's sub window («PERSONAJE», team COMANDOS) never sets up when the
-- team dock is opened in place over a menu scene's root (docs/framework/team-editor.md «Team page mode»). In the dock
-- and its lineup screen, each MENU_DEF.OpenSubWindow* of a team page logs the sub_window object and the gates of its
-- Step (CMND_VRFW_TRACE_SUB_WINDOW); until sub_window_group's SetupWindowParams runs (140_team_page_trace.lua sets
-- SETUP_KEY), the object is logged again at each input news that changes it (at most SAMPLES lines). Remove with the fix.
if VRFW.sub_window_trace == nil then
  local T = { SETUP_KEY = "VRFW_trace_sub_window_setup", SAMPLES = 24,
    MENUS = { soccer_team_dock_menu = true, team_dock_formation_menu = true } }
  --- Internal: TEMP trace of the team page's sub window (keys shared with sub_window_group's trace).
  VRFW.sub_window_trace = T

  local stem = type(VRFW.patch) == "table" and type(VRFW.patch.script) == "string" and VRFW.patch.script or ""
  local menu = stem:gsub("_%d+%.%d+%.%d+[%.%d]*$", "")
  if T.MENUS[menu] and type(MENU_DEF) == "table" then
    local log = VRFW.logger.new("VRFW team editor")
    local COMMAND = VRFW.crc32("CMND_VRFW_TRACE_SUB_WINDOW")
    local watch = nil

    local function team_page()
      local editor = VRFW.team_editor
      return type(editor) == "table" and type(editor.foreign) == "function" and editor.foreign() ~= nil
    end

    local function sample(why)
      local ok, state = pcall(VRFW.host.real_command, COMMAND)
      state = ok and tostring(state) or ("unread: " .. tostring(state))
      if state == watch.last then return end
      watch.last, watch.lines = state, watch.lines + 1
      log("sub window trace", menu, why, "frame", watch.frame, ":", state)
    end

    for _, name in ipairs({ "OpenSubWindow", "OpenSubWindowDefault", "OpenSubWindowDisableBtnCB" }) do
      local original = MENU_DEF[name]
      if type(original) == "function" then
        MENU_DEF[name] = function(...)
          if not team_page() then return original(...) end
          VRFW.param.clear(T.SETUP_KEY)
          -- an object of the same name already there is taken again by the open (OpenMenu 0x10E7CB0)
          watch = { frame = 0, lines = 0, last = nil, news = nil }
          sample("before " .. name)
          local r = table.pack(original(...))
          sample("after " .. name)
          return table.unpack(r, 1, r.n)
        end
      end
    end

    -- frame-calls: works only while a traced sub window has not set up (watch), reading only on input news
    VRFW.host.on(menu, "Step", { id = "VRFW.sub_window_trace", phase = "after", fn = function()
      if watch == nil then return end
      watch.frame = watch.frame + 1
      if VRFW.param.has(T.SETUP_KEY) then
        log("sub window trace", menu, "set up after", watch.frame, "frame(s)")
        VRFW.param.clear(T.SETUP_KEY)
        watch = nil
        return
      end
      local news = VRFW.input_news ~= nil and VRFW.input_news.version() or nil
      if news == watch.news then return end
      watch.news = news
      sample("input news")
      if watch.lines >= T.SAMPLES then
        log("sub window trace", menu, "stopped after", watch.lines, "line(s): no set up seen")
        watch = nil
      end
    end })
  end
end
