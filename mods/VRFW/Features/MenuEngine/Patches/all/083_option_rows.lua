-- lua_patch.scope: lazy
-- VRFW.option_rows: the settings rows of the Mods screen read, shown and changed from any menu VM (the option registry's
-- CMND_VRFW_OPTION_* commands; docs/framework/quick-settings.md). The one reader behind the Mods screen's Settings and
-- the quick settings panel, so a change made in either stores the same value with the same effects.
if VRFW.option_rows == nil then
  local M = {}

  -- The places of the shared sections, read once (the framework's config does not change while the game runs).
  local section_places = nil
  local logger = nil

  local function Log(...)
    logger = logger or VRFW.logger.new("VRFW option rows")
    logger(...)
  end

  local function Call(cmd, ...)
    return VRFW.host.command(cmd, ...)
  end

  local function Int(v)
    return type(v) == "number" and math.floor(v + 0.5) or 0
  end

  local function Str(v)
    return type(v) == "string" and v or ""
  end

  --- VRFW.option_rows.list(lang[, screen]): every row the Mods screen lists in text language `lang` (the game's
  --- language code), in the registry's order, or with `screen` only the rows whose `screens` name it: { key, kind,
  --- storage, label, fallback, get, set, help, help_fb, category, default, restart, parent, started_with, mod, original,
  --- section (text id of the title the row is listed under inside its category, 0 = none), seq }. A row with an action (a button of the settings menu) is left out. Call only from OnInit, Step or another callback.
  function M.list(lang, screen)
    local C = VRFW.commands
    local out = {}
    for i = 1, Int(Call(C.VRFW_OPTION_ROWS, lang, screen)) do
      local k, kind, storage, label, fallback, get, set, _gated, _fixed, parent, help, help_fb, category, default, restart,
        started_with, declared_by, action, original, section = Call(C.VRFW_OPTION_ROW, i, lang, screen)
      if type(k) == "string" and not (type(action) == "string" and action ~= "") then
        out[#out + 1] = {key = k, kind = Str(kind), storage = Str(storage), label = Int(label), fallback = Str(fallback),
                         get = Int(get), set = Int(set), help = Int(help), help_fb = Str(help_fb), category = Int(category),
                         default = type(default) == "number" and default or nil, restart = restart == true,
                         parent = type(parent) == "string" and parent or nil,
                         started_with = type(started_with) == "number" and started_with or nil, mod = Str(declared_by),
                         original = type(original) == "number" and original or nil, section = Int(section), seq = i}
      end
    end
    return out
  end

  --- VRFW.option_rows.text_of(id, fallback): menu_text row `id` in the game's language, else `fallback`. Call only from OnInit, Step or another callback.
  -- The texts read in this VM by id (a menu VM lives in one language), false for an id with no text: a page lays out
  -- every row's label, help and value lines several times (until 2026-12-11 each asked the game again: 588 text reads
  -- and 467 value texts in the three frames of the Settings tab's opening, owner log 21:40:44).
  local texts = {}
  function M.text_of(id, fallback)
    if id ~= nil and id ~= 0 then
      local s = texts[id]
      if s == nil then
        s = Call(VRFW.commands.TEXT_GET, id)
        s = type(s) == "string" and s ~= "" and s or false
        texts[id] = s
      end
      if s then
        return s
      end
    end
    return fallback
  end

  --- VRFW.option_rows.label(r): the row's label in the game's language (its fallback, else its key). Call only from OnInit, Step or another callback.
  function M.label(r)
    return M.text_of(r.label, r.fallback ~= "" and r.fallback or r.key)
  end

  --- VRFW.option_rows.help(r): the row's help in the game's language, "" when it has none. Call only from OnInit, Step or another callback.
  function M.help(r)
    return M.text_of(r.help, r.help_fb) or ""
  end

  -- The places of the shared sections ([config.mods_screen.sections] order: text keys): section text id -> 1-based
  -- place, and how many there are.
  local function SectionPlaces()
    if section_places == nil then
      local places = {count = 0, of = {}}
      local keys = table.pack(VRFW.host.config_optional("VRFW", "mods_screen.sections.order", "string"))
      for i = 1, keys.n do
        if type(keys[i]) == "string" then
          places.count = places.count + 1
          places.of[VRFW.ids.unsigned(VRFW.crc32(keys[i]))] = places.count
        end
      end
      if places.count == 0 then
        Log("[config.mods_screen.sections] order missing: sections in the order their first row is declared")
      end
      section_places = places
    end
    return section_places
  end

  --- VRFW.option_rows.by_section(rows): copies of `rows` grouped by section: rows with no section first, then the
  --- shared sections in their declared order ([config.mods_screen.sections]), then any other section in the order its
  --- first row is declared; inside a section the rows without a title (`section`) first, then each title in the order
  --- its first row is declared, and under it the registry's order (a parent before its children). A copy has `place`
  --- and `nested` (drawn as its parent's child: its parent comes before it under the same title of the same section).
  --- Call only from OnInit, Step or another callback.
  function M.by_section(rows)
    local places = SectionPlaces()
    local other = places.count + 1
    local out, first, titled = {}, {}, {}
    for _, o in ipairs(rows) do
      local row = {}
      for k, v in pairs(o) do
        row[k] = v
      end
      row.place = o.category == 0 and 0 or (places.of[VRFW.ids.unsigned(o.category)] or other)
      out[#out + 1] = row
      if first[o.category] == nil or o.seq < first[o.category] then
        first[o.category] = o.seq
      end
      local of = titled[o.category] or {}
      titled[o.category] = of
      if o.section ~= 0 and (of[o.section] == nil or o.seq < of[o.section]) then
        of[o.section] = o.seq
      end
    end
    -- where a row's title stands among the titles of its section (0: no title, listed first)
    local function TitleAt(r)
      return r.section == 0 and 0 or titled[r.category][r.section]
    end
    table.sort(out, function(a, b)
      if a.place ~= b.place then
        return a.place < b.place
      end
      if a.category ~= b.category then
        return first[a.category] < first[b.category]
      end
      if a.section ~= b.section then
        return TitleAt(a) < TitleAt(b)
      end
      return a.seq < b.seq
    end)
    local seen, category, section = {}, nil, nil
    for _, r in ipairs(out) do
      if r.category ~= category or r.section ~= section then
        seen, category, section = {}, r.category, r.section
      end
      r.nested = r.parent ~= nil and seen[r.parent] == true
      seen[r.key] = true
    end
    return out
  end

  --- VRFW.option_rows.value(r): (value, changeable) of row `r`; nil for a row with its own Lua behaviour or a value nobody
  --- answers; a row whose enabled_if is not met (or whose parent is off) answers its value, not changeable. Call only from OnInit, Step or another callback.
  function M.value(r)
    if r.kind == "lua" or r.storage == "lua" then
      return nil, false
    end
    if r.storage == "command" then
      local v, extra = Call(r.get)
      if type(v) == "number" then
        return v, true
      end
      if type(v) == "boolean" and (v or extra ~= nil) then
        return v and 1 or 0, true
      end
      return nil, false
    end
    local v, dv = Call(VRFW.commands.VRFW_OPTION_GET, r.key, true)
    if type(v) == "number" then
      return v, true
    end
    if v == false and type(dv) == "number" then
      return dv, false
    end
    return nil, false
  end

  --- VRFW.option_rows.text(r, v): the text of value `v` of row `r`, its 0-based position among the row's values and how
  --- many values the row has (nil, nil without a value list). Call only from OnInit, Step or another callback.
  -- The answers of CMND_VRFW_OPTION_TEXT in this VM by row key and value (a value's text, position and count are the
  -- registry's declared data).
  local value_texts = {}
  function M.text(r, v)
    local per = value_texts[r.key]
    if per == nil then
      per = {}
      value_texts[r.key] = per
    end
    local k = v == nil and "" or v
    local a = per[k]
    if a == nil then
      a = table.pack(Call(VRFW.commands.VRFW_OPTION_TEXT, r.key, v))
      per[k] = a
    end
    local id, fb, position, count = a[1], a[2], a[3], a[4]
    if type(id) ~= "number" then
      return tostring(v)
    end
    local s = M.text_of(id, Str(fb))
    if type(position) ~= "number" or type(count) ~= "number" then
      position, count = nil, nil
    end
    return s ~= "" and s or tostring(v), position, count
  end

  --- VRFW.option_rows.step(r, v, dir): the value after `v` in direction `dir` (±1), wrapping; nil when the row has none. Call only from OnInit, Step or another callback.
  function M.step(r, v, dir)
    local n = Call(VRFW.commands.VRFW_OPTION_STEP, r.key, v, dir)
    return type(n) == "number" and n or nil
  end

  --- VRFW.option_rows.confirm(r): the row's `confirm` question in the game's language, nil when it has none. Call only from OnInit, Step or another callback.
  function M.confirm(r)
    local question, fallback = Call(VRFW.commands.VRFW_OPTION_CONFIRM, r.key)
    if type(question) ~= "number" then
      return nil
    end
    return M.text_of(question, Str(fallback))
  end

  --- VRFW.option_rows.store(r, n): stores value `n` where row `r` keeps it (its own storage or its set command); true
  --- when it was taken. Call only from OnInit, Step or another callback.
  function M.store(r, n)
    if r.storage == "command" then
      return Call(r.set, n) == true
    end
    return Call(VRFW.commands.VRFW_OPTION_SET, r.key, n) == true
  end

  --- VRFW.option_rows.commit(r, n, ask): stores value `n` of row `r`; a row with a `confirm` question stores it only
  --- when ask(question) answers true (a yes / no window: call inside a coroutine). True when it was stored. Call only from OnInit, Step or another callback.
  function M.commit(r, n, ask)
    local question = M.confirm(r)
    if question ~= nil and ask(question) ~= true then
      return false
    end
    return M.store(r, n)
  end

  --- The restart notice of a row whose change waits for a restart: the screen text names of its value line («Se aplica:
  --- al reiniciar»), read with VRFW.option_rows.screen_text, and the screen art of its mark (VRFW.option_rows.restart_mark).
  M.RESTART_TEXT = {head = "set_applies", value = "set_on_restart"}

  -- The screen art that holds the restart mark (Features/MenuEngine/Menus/ScreenArt/option_rows.toml).
  local ART_SCREEN = "option_rows"

  --- VRFW.option_rows.pending(r, v): value `v` of row `r` waits for a restart (a restart row whose value is not the
  --- one the game started with).
  function M.pending(r, v)
    return r.restart == true and r.started_with ~= nil and v ~= nil and v ~= r.started_with
  end

  --- VRFW.option_rows.restart_mark(): the screen art of the mark a row waiting for a restart shows ({ atlas, sprite,
  --- tex, crc }, VRFW.screen_art), nil when none is declared. Call only from OnInit, Step or another callback.
  function M.restart_mark()
    return VRFW.screen_art.role(ART_SCREEN, "restart")
  end

  --- VRFW.option_rows.screen_text(name, lang): text `name` of the Mods screen's texts (VRFW's mod.toml texts) in
  --- language `lang`; `name` itself when it is missing.
  function M.screen_text(name, lang)
    local s = Str(Call(VRFW.commands.VRFW_MM_TEXT, name, lang))
    return s ~= "" and s or name
  end

  --- Advanced: The settings rows of the Mods screen read, shown and changed from any menu VM: list, by_section,
  --- value, text, step, confirm, store, commit, label, help, text_of, pending, restart_mark, screen_text.
  VRFW.option_rows = M
end
