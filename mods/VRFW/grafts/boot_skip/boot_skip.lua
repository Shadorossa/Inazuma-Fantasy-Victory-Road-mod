-- EVT boot_skip (VRFW) ------------------------------------------------------------ Skips the boot

VRFW.boot_skip = VRFW.boot_skip or {}
VRFW.boot_skip.OPTION_GET = @crc:CMND_VRFW_OPTION_GET@
VRFW.boot_skip.KEY = "mods_menu.boot_screens"

function VRFW.boot_skip.on(override)
  if override ~= nil then
    return override == true, "override"
  end
  local v = VRFW.host.command(VRFW.boot_skip.OPTION_GET, VRFW.boot_skip.KEY)
  if type(v) == "number" then
    return v == 0, "option"
  end
  return true, "default"
end

-- One line per cold boot in loader.log (proof the wrapper ran and what it decided).
function VRFW.boot_skip.log(text)
  VRFW.boot_skip.logger = VRFW.boot_skip.logger or VRFW.logger.new("boot_skip:")
  VRFW.boot_skip.logger(text)
end

function VRFW.boot_skip.warnings()
  local t = 0
  if not funcLuaCommand(VRFW.commands.FADE_DONE) then
    funcLuaCommand(VRFW.commands.FADE, 1, 0.1)
    while not funcLuaCommand(VRFW.commands.FADE_DONE) and t < 3 do
      t = t + funcLuaCommand(VRFW.commands.FRAME_SECONDS)
      coroutine.yield()
    end
  end
  t = 0
  while not funcLuaCommand(VRFW.commands.GENERAL_WINDOW_GONE) and t < 3 do
    t = t + funcLuaCommand(VRFW.commands.FRAME_SECONDS)
    coroutine.yield()
  end
end

-- The platform LogoStart itself reads (its `ret2`)
VRFW.boot_skip.PLATFORM_COMMAND = 3930649506
VRFW.boot_skip.KEEP_PLATFORM = 5

VRFW.host.wrap("LogoStart", function(logo)
  return function(...)
    local skip_logos, src_logos = VRFW.boot_skip.on(VRFW.skip_logos)
    local skip_warn, src_warn = VRFW.boot_skip.on(VRFW.skip_warnings)
    if skip_warn then
      local p = VRFW.host.command(VRFW.boot_skip.PLATFORM_COMMAND)
      if p == VRFW.boot_skip.KEEP_PLATFORM then
        skip_warn = false
        src_warn = "platform " .. tostring(p)
      end
    end
    VRFW.boot_skip.log("LogoStart: logos " .. (skip_logos and "skipped" or "kept") .. " (" .. src_logos .. "), warnings "
      .. (skip_warn and "skipped" or "kept") .. " (" .. src_warn .. ")")
    if not skip_logos and not skip_warn then
      return logo(...)
    end
    local env = _ENV
    local orig, shim = {}, {}
    local opening = nil
    local function swap(name, fn)
      if type(env[name]) == "function" then
        orig[name] = env[name]
        shim[name] = fn
        env[name] = fn
      end
    end
    local function restore()
      for name, fn in pairs(shim) do
        if env[name] == fn then
          env[name] = orig[name]
        end
      end
      shim = {}
    end
    if skip_logos then
      swap("GetPlayOpeningEventId", function(...)
        local r = table.pack(orig.GetPlayOpeningEventId(...))
        opening = r[1]
        return table.unpack(r, 1, r.n)
      end)
      swap("PlayTitleMovie", function(id, ...)
        if opening ~= nil and id == opening then
          return orig.PlayTitleMovie(id, ...)
        end
      end)
    end
    if skip_warn then
      swap("DisplayWarningSentence", function() end)
      swap("DrawWarningSentence", function()
        VRFW.boot_skip.warnings()
      end)
    end
    swap("TitleStart", function(...)
      local f = orig.TitleStart
      restore()
      return f(...)
    end)
    local r = table.pack(logo(...))
    restore()
    return table.unpack(r, 1, r.n)
  end
end, { id = "VRFW.boot_skip" })
-- EVT end ----------------------------------------------------------------------------------------------------------
