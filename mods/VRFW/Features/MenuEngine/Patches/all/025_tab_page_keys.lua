-- lua_patch.scope: menus (wraps OnFunction / OnFunctionCommon at load: the page rows the build gives a screen whose tab bar is a pager's)
-- VRFW.tab_pages: the keys of the automatic tab bar pages (docs/framework/tab-pages.md). The build gives each screen
-- marked `tab_pages = true` (its list tab bar is a VRFW.tab_pager's, and the screen has no L2 / R2 action of its own)
-- two L2 / R2 rows on the tab layer (OnFunction vrfw_tab_page_prev / _next) and the prompt layer `vrfw_tab_page_keys`
-- (crates/vrfw/content/interface/src/menu/tab_pages.rs). While this VM's tab pager (VRFW.tab_pager) shows more than one
-- page, L2 / R2 turn it; with one page they do nothing.
if VRFW.tab_pages == nil then
  local P = {
    TAB_LAYER = VRFW.menu_keys.LIST_TAB_ITEM,
    PREV = VRFW.crc32("vrfw_tab_page_prev"),   -- OnFunction of the build's L2 / R2 rows on the tab layer
    NEXT = VRFW.crc32("vrfw_tab_page_next"),
    PROMPT = VRFW.crc32("vrfw_tab_page_keys"), -- the build's prompt layer
    EXIST = VRFW.commands.IS_EXIST_LAYER,
    active = nil,   -- the VRFW.tab_pager of this VM's bar (set by the pager)
    found = nil,    -- { layer } of this VM's prompt layer; false = none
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

  --- Advanced: This VM's prompt layer: { layer }; nil when the screen has none (or its tab layer is not made yet).
  --- Looked up once per VM. Call: in a callback.
  function P.find()
    if P.found ~= nil then
      return P.found or nil
    end
    if not exists(P.TAB_LAYER) then
      return nil
    end
    P.found = exists(P.PROMPT) and { layer = P.PROMPT } or false
    return P.found or nil
  end

  --- Advanced: Whether this VM's tab bar shows more than one page now (L2 / R2 then turn its pages).
  function P.paged()
    local pager = P.active
    return pager ~= nil and pager:pages() > 1
  end

  for _, name in ipairs({ "OnFunction", "OnFunctionCommon" }) do
    VRFW.host.wrap(name, function(orig)
      return function(a1, ...)
        if a1 == P.PREV or a1 == P.NEXT then
          local ok, err = pcall(function()
            if P.paged() then
              P.active:turn(a1 == P.NEXT and 1 or -1)
            end
          end)
          if not ok then
            log(name, "failed", tostring(err))
          end
          return 1
        end
        return orig(a1, ...)
      end
    end, { id = "VRFW.tab_pages." .. name })
  end
end
