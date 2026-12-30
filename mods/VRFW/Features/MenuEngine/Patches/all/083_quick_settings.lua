-- lua_patch.scope: lazy
-- VRFW.quick_settings: the quick settings panel of a game screen (docs/framework/quick-settings.md): the list panel over
-- the screen with the settings rows whose `screens` name it, under their Mods screen section titles, each changed in
-- place as on the Mods screen (VRFW.option_rows: same stored value, same effects). Defines functions only: no engine
-- call at load time.
if VRFW.quick_settings == nil then
  local M = {}

  -- The table of [config.list_panel.layouts] the panel draws with (VRFW's options.toml).
  local LAYOUT = "quick_settings"

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW quick settings")
    logger(...)
  end

  -- The settings rows tagged for `screen`, in the game's language, by section (the Mods screen's order).
  local function Rows(screen)
    local lang = VRFW.host.command(VRFW.commands.GET_LANGUAGE_CODE) or 1
    return VRFW.option_rows.by_section(VRFW.option_rows.list(lang, screen))
  end

  -- The panel's rows: a section title before the first row of each section, then one option row per settings row.
  local function PanelRows(rows)
    local out, category = {}, nil
    for _, r in ipairs(rows) do
      if r.category ~= 0 and r.category ~= category then
        out[#out + 1] = {label = VRFW.option_rows.text_of(r.category, ""), header = true}
      end
      category = r.category
      out[#out + 1] = {label = VRFW.option_rows.label(r), option = r.key}
    end
    return out
  end

  -- The value of each row of `rows` now, by key.
  local function Values(rows)
    local out = {}
    for _, r in ipairs(rows) do
      out[r.key] = (VRFW.option_rows.value(r))
    end
    return out
  end

  --- VRFW.quick_settings.count(screen): how many settings rows name game screen `screen` in their `screens` (0: the
  --- screen has no quick settings). Call only from OnInit, Step or another callback.
  function M.count(screen)
    local lang = VRFW.host.command(VRFW.commands.GET_LANGUAGE_CODE) or 1
    return #VRFW.option_rows.list(lang, screen)
  end

  --- VRFW.quick_settings.show(screen[, menu]): opens the quick settings panel of game screen `screen` over this menu
  --- and waits until it closes (Back); `menu` (a menu id) has its input off meanwhile. Answers the keys of the rows
  --- whose value changed (empty when none), or nil when no row names the screen. Call only from a menu coroutine.
  function M.show(screen, menu)
    if not VRFW.host.in_coroutine() then
      log("show: not in a coroutine")
      return nil
    end
    local rows = Rows(screen)
    if #rows == 0 then
      log("show:", screen, "has no settings row (no row names it in its screens)")
      return nil
    end
    local before = Values(rows)
    local spec = {rows = PanelRows(rows), focus = 1, layout = LAYOUT,
      title = VRFW.host.text("VRFW.Text.QuickSettings")}
    if menu ~= nil then
      VRFW.menu_input.while_off(menu, VRFW.list_panel.show, spec)
    else
      VRFW.list_panel.show(spec)
    end
    local changed = {}
    for key, v in pairs(Values(rows)) do
      if v ~= before[key] then
        changed[#changed + 1] = key
      end
    end
    table.sort(changed)
    log("show", screen, #rows, "row(s), changed:", #changed > 0 and table.concat(changed, ", ") or "none")
    return changed
  end

  --- Advanced: The quick settings panel of a game screen: show(screen[, menu]) and count(screen).
  VRFW.quick_settings = M
end
