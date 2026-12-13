-- lua_patch.scope: menus (wraps OnFunction / OnFunctionCommon at load: the page rows the build gives every screen with a list tab bar)
-- VRFW.tab_pages: the keys of the automatic tab bar pages (docs/framework/tab-pages.md). The build gives every screen
-- with the list tab layer two L2 / R2 rows on it (OnFunction vrfw_tab_page_prev / _next), a copy of the screen's own
-- L2 / R2 actions on a free key and the prompt layer `vrfw_tab_page_keys_<l2>_<r2>`, whose name says the free keys
-- (crates/vrfw/content/interface/src/menu/tab_pages.rs). While this VM's tab pager (VRFW.tab_pager) shows more than one
-- page, L2 / R2 turn it and the screen's own L2 / R2 action runs from the free key, its footer entry showing that key;
-- with one page L2 / R2 stay the screen's and the free key's copy does nothing.
if VRFW.tab_pages == nil then
  local P = {
    TAB_LAYER = VRFW.menu_keys.LIST_TAB_ITEM,
    PREV = VRFW.crc32("vrfw_tab_page_prev"),   -- OnFunction of the build's L2 / R2 rows on the tab layer
    NEXT = VRFW.crc32("vrfw_tab_page_next"),
    PROMPT = "vrfw_tab_page_keys",             -- the prompt layer's name before its key codes
    NO_KEY = "x",                              -- the code of «no key moved»
    EXIST = VRFW.commands.IS_EXIST_LAYER,
    L2 = { input = VRFW.crc32("CMD_FUNCL2"), glyph = VRFW.menu_keys.GLYPH_FUNCL2 },
    R2 = { input = VRFW.crc32("CMD_FUNCR2"), glyph = VRFW.menu_keys.GLYPH_FUNCR2 },
    -- the free keys by their code in the prompt layer's name (the build's FREE_KEYS)
    KEYS = {
      l3 = { input = VRFW.crc32("CMD_FUNCL3"), glyph = VRFW.menu_keys.GLYPH_FUNCL3 },
      f4 = { input = VRFW.crc32("CMD_FUNC4"), glyph = VRFW.menu_keys.GLYPH_FUNC4 },
      f3 = { input = VRFW.crc32("CMD_FUNC3"), glyph = VRFW.menu_keys.GLYPH_FUNC3 },
      f2 = { input = VRFW.crc32("CMD_FUNC2"), glyph = VRFW.menu_keys.GLYPH_FUNC2 },
      f1 = { input = VRFW.crc32("CMD_FUNC1"), glyph = VRFW.menu_keys.GLYPH_FUNC1 },
    },
    CODES = { "l3", "f4", "f3", "f2", "f1", "x" },
    active = nil,   -- the VRFW.tab_pager of this VM's bar (set by the pager)
    found = nil,    -- { layer, l2, r2 } of this VM's prompt layer (l2 / r2 = the free key or nil); false = none
  }
  --- Advanced: Namespace: the automatic tab bar page keys of this menu VM (docs/framework/tab-pages.md).
  VRFW.tab_pages = P

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW tab_pages")
    logger(...)
  end

  local function exists(layer)
    local ok, on = pcall(funcLuaMenuCommand, P.EXIST, layer)
    return ok and on == true
  end

  --- Advanced: This VM's prompt layer and free keys: { layer, l2, r2 } (l2 / r2 = the free key that took the screen's
  --- L2 / R2 action, nil for none); nil when the screen has none (or its tab layer is not made yet). Looked up once per
  --- VM, by name. Call: in a callback.
  function P.find()
    if P.found ~= nil then
      return P.found or nil
    end
    if not exists(P.TAB_LAYER) then
      return nil
    end
    P.found = false
    for _, a in ipairs(P.CODES) do
      for _, b in ipairs(P.CODES) do
        local name = P.PROMPT .. "_" .. a .. "_" .. b
        local layer = VRFW.crc32(name)
        if exists(layer) then
          P.found = { layer = layer, l2 = P.KEYS[a], r2 = P.KEYS[b] }
          log("prompt layer", name)
          return P.found
        end
      end
    end
    return nil
  end

  --- Advanced: Whether this VM's tab bar shows more than one page now (L2 / R2 then turn its pages).
  function P.paged()
    local pager = P.active
    return pager ~= nil and pager:pages() > 1
  end

  -- Whether OnFunction(a1) is the pages' to take: the page rows always (they turn a bar with pages), the screen's own
  -- L2 / R2 action while the bar has pages (it runs from its free key then), and the free key's copy of it while the
  -- bar has one page (L2 / R2 run it then).
  local function take(a1)
    if a1 == P.PREV or a1 == P.NEXT then
      if P.paged() then
        P.active:turn(a1 == P.NEXT and 1 or -1)
      end
      return true
    end
    local f = P.find()
    if f == nil then
      return false
    end
    local paged = P.paged()
    for _, side in ipairs({ { P.L2, f.l2 }, { P.R2, f.r2 } }) do
      local key, moved = side[1], side[2]
      if moved ~= nil then
        local held = VRFW.input_news.down(key.input)
        if (paged and held) or (not paged and not held and VRFW.input_news.down(moved.input)) then
          return true
        end
      end
    end
    return false
  end

  for _, name in ipairs({ "OnFunction", "OnFunctionCommon" }) do
    VRFW.host.wrap(name, function(orig)
      return function(a1, ...)
        local ok, took = pcall(take, a1)
        if not ok then
          log(name, "failed", tostring(took))
        elseif took then
          return 1
        end
        return orig(a1, ...)
      end
    end, { id = "VRFW.tab_pages." .. name })
  end

  -- `list` with each value `from` replaced by `to` (a copy; the caller's table stays as it is).
  local function swapped(list, pairs_)
    if type(list) ~= "table" then
      return list
    end
    local out = {}
    for i, v in ipairs(list) do
      out[i] = v
      for _, p in ipairs(pairs_) do
        if v == p[1] then
          out[i] = p[2]
        end
      end
    end
    return out
  end

  -- The (L2 / R2 value, free key value) pairs of field `field` ("glyph" or "input") while the bar has pages.
  local function moves(field)
    local f = P.find()
    if f == nil or not P.paged() then
      return nil
    end
    local out = {}
    if f.l2 ~= nil then out[#out + 1] = { P.L2[field], f.l2[field] } end
    if f.r2 ~= nil then out[#out + 1] = { P.R2[field], f.r2[field] } end
    return #out > 0 and out or nil
  end

  --- Advanced: Shows the free keys in the footer while the bar has pages: the screen's L2 / R2 guide entries carry the
  --- free key's glyph and input (GUIDE_TEXTS / GUIDE_KEYS). Called by the tab pager of a bar with pages, once per VM.
  function P.hook_guide()
    if P.guide_hooked then
      return
    end
    P.guide_hooked = true
    VRFW.host.hook_command(VRFW.commands.GUIDE_TEXTS, function(nxt, cmd, menu, guide, texts, glyphs, ...)
      local m = moves("glyph")
      return nxt(cmd, menu, guide, texts, m ~= nil and swapped(glyphs, m) or glyphs, ...)
    end, "VRFW.tab_pages.guide_texts", { menu = true })
    VRFW.host.hook_command(VRFW.commands.GUIDE_KEYS, function(nxt, cmd, menu, guide, keys, ...)
      local m = moves("input")
      return nxt(cmd, menu, guide, m ~= nil and swapped(keys, m) or keys, ...)
    end, "VRFW.tab_pages.guide_keys", { menu = true })
  end
end
