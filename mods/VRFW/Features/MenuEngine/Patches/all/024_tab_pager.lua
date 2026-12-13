-- lua_patch.scope: lazy
if VRFW.tab_pager == nil then
  local TP = {
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,   -- CMND_SET_LAYER_VISIBLE (layer, instance, on)
    FOCUS_COUNT = VRFW.commands.FOCUS_COUNT,               -- (layer, count): the instances the focus may reach
    FOCUS_SET = VRFW.commands.SET_FOCUS,                 -- (layer, instance, on): the focus moves there
    FOCUSED = VRFW.commands.FOCUS_INDEX,                   -- (layer) -> the focused instance
    HAS_FOCUS = VRFW.commands.IS_CTRL_FOCUS_ACTIVE,                  -- (layer) -> the layer has the control focus
    PLAY_ANIME = VRFW.commands.PLAY_ANIME_TYPE,
    ANIME_FOCUS = VRFW.name_ids.Focus,               -- Focus: the tab's selected look
    ANIME_SET_BUTTON = VRFW.name_ids.button,
    SOUND = VRFW.commands.SND_PLAY_SE,               -- CMND_SND_PLAY_SE (sound)
    SE_MOVE = VRFW.name_ids.sy0005,                  -- the page turn's move sound (the character bank's)
    SPRITE = 558735651,                              -- (layer, atlas, sprite, texture slot, 0, instance)
    MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,   -- (layer, mesh, on, instance)
    ICON_ON = VRFW.name_ids.icon_list_tab_dmy01_on,   -- a tab's two icon slots (retail LISTVIEW.SetupTabIcon)
    ICON_OFF = VRFW.name_ids.icon_list_tab_dmy01_off,
    TAB_PLATE = VRFW.name_ids._icon_base01,          -- a tab's plate (the selected tab's highlight)
  }
  --- Internal: metatable index of a tab pager object.
  TP.__index = TP

  --- Internal: A tab pager for spec, on page 1: this VM's bar for the automatic page keys (VRFW.tab_pages: L2 / R2
  --- turn its pages while it has more than one). spec: name, layer (the tab layer), per_page (the tabs the bar holds:
  --- what its layout places), pinned, entries, show(list), icon(slot, entry), bar(n), changed(), sound, caps = {offset,
  --- width, edge_inset} for the L2 / R2 prompts in the bar's end caps (VRFW.tab_bar_caps).
  function TP.new(spec)
    local p = setmetatable({spec = spec, page = 1, slot = nil, turning = false, rebuilt = false}, TP)
    spec.pinned = math.max(0, math.min(spec.pinned or 0, (spec.per_page or 1) - 1))
    p.caps = VRFW.tab_bar_caps.new()
    VRFW.tab_pages.active = p
    if p:pages() > 1 then
      VRFW.tab_pages.hook_guide()
    end
    return p
  end

  --- Internal: The number of entries page 1 holds.
  function TP:first_count()
    local s = self.spec
    local per = s.per_page or 0
    return per > 0 and per or #s.entries
  end

  local logger
  --- Internal: Logs the arguments with this pager's tag.
  function TP:log(...)
    local parts = {}
    for i = 1, select("#", ...) do
      parts[#parts + 1] = tostring((select(i, ...)))
    end
    logger = logger or VRFW.logger.new("VRFW tab_pager")
    logger(tostring(self.spec.name) .. " " .. table.concat(parts, " "))
  end

  --- Internal: The number of pages.
  function TP:pages()
    local s = self.spec
    local total, per, first = #s.entries, s.per_page or 0, self:first_count()
    if per <= 0 or total <= first then
      return 1
    end
    return 1 + math.ceil((total - first) / (per - s.pinned))
  end

  --- Internal: The tabs of page p in slot order.
  function TP:list(p)
    local s = self.spec
    local out = {}
    if p <= 1 or self:pages() <= 1 then
      for i = 1, math.min(#s.entries, self:first_count()) do
        out[#out + 1] = s.entries[i]
      end
      return out
    end
    for i = 1, s.pinned do
      out[#out + 1] = s.entries[i]
    end
    local own = s.per_page - s.pinned
    local first = self:first_count() + (p - 2) * own
    for i = first + 1, math.min(#s.entries, first + own) do
      out[#out + 1] = s.entries[i]
    end
    return out
  end

  --- Internal: Page 1 in the screen's table, without drawing, and the prompts not placed yet (the screen opening).
  function TP:reset()
    self.page, self.slot = 1, nil
    self.caps = VRFW.tab_bar_caps.new()
    self.spec.show(self:list(1))
  end

  --- Internal: The caps spec of the bar's L2 / R2 prompts (the build's prompt layer, VRFW.tab_pages); nil when the
  --- screen has none.
  function TP:caps_spec()
    local f = VRFW.tab_pages.find()
    if f == nil then
      return nil
    end
    local c = self.spec.caps or {}
    -- measured on page 1, the one the screen opens on
    return VRFW.tab_bar_caps.bar_spec({layer = f.layer, tab_layer = self.spec.layer, per_page = #self:list(1),
      offset = c.offset, width = c.width, edge_inset = c.edge_inset})
  end

  --- Advanced: The screen's OnSetupLayer(a1, a2): a prompt instance stays hidden until the caps place it (a bar of one
  --- page: never). Answers true when a1 is the prompt layer.
  function TP:setup_layer(a1, a2)
    local spec = self:caps_spec()
    return spec ~= nil and VRFW.tab_bar_caps.setup_layer(self.caps, spec, a1, a2)
  end

  --- Advanced: The screen's OnOpenLayer(a1, a2): the tab layer's first instance opens the prompts of a bar with pages.
  function TP:open_layer(a1, a2)
    if a1 ~= self.spec.layer or a2 ~= 0 then
      return
    end
    local spec = self:caps_spec()
    if spec ~= nil then
      VRFW.tab_bar_caps.open_layer(self.caps, spec, self:pages(), a1, a2)
    end
  end

  --- Advanced: One frame of the prompts: places them while they wait for the bar (caps pending); else calls nothing.
  function TP:caps_step()
    if not self.caps.pending then
      return
    end
    local spec = self:caps_spec()
    if spec ~= nil then
      VRFW.tab_bar_caps.step(self.caps, spec)
    end
  end

  --- Internal: Shows page p and focuses `slot`; `rebuild` asks the screen to rebuild its bar.
  function TP:show(p, slot, rebuild)
    local s = self.spec
    local list = self:list(p)
    local n = #list
    slot = math.max(0, math.min(slot or 0, n - 1))
    self.page = p
    s.show(list)
    for k = 0, s.per_page - 1 do
      pcall(funcLuaMenuCommand, TP.VISIBLE, s.layer, k, k < n)
      if k < n then
        s.icon(k, list[k + 1])
      end
    end
    pcall(s.bar, n)
    pcall(funcLuaMenuCommand, TP.FOCUS_COUNT, s.layer, n, 0, false)
    self:set_focus(slot, n, rebuild)
    self:log("page", p, "of", self:pages(), "slots", n, "focus", slot)
  end

  --- Internal: Moves the focus of the shown page (n slots) to `slot`, draws the selected tab and, with `rebuild`, has
  --- the screen rebuild its list unless the focus move already made it (the screen's OnChangeFocus during the move).
  function TP:set_focus(slot, n, rebuild)
    local s = self.spec
    self.slot, self.turning, self.rebuilt = slot, true, false
    pcall(funcLuaMenuCommand, TP.FOCUS_SET, s.layer, slot, true)
    self.turning = false
    for k = 0, n - 1 do
      pcall(funcLuaMenuCommand, TP.PLAY_ANIME, s.layer, k, TP.ANIME_FOCUS, k == slot and 0 or 2, TP.ANIME_SET_BUTTON)
    end
    if rebuild and not self.rebuilt then
      s.changed()
    end
  end

  --- Advanced: Turns the page (d = 1 next, -1 previous, wrapping at the ends) with the move sound and shows the new
  --- page on its first tab, the screen rebuilding its list for it (L2 / R2 through VRFW.tab_pages); answers false on a
  --- bar of one page (nothing happens).
  function TP:turn(d)
    local pages = self:pages()
    if pages <= 1 then
      return false
    end
    local p = d > 0 and self.page % pages + 1 or (self.page - 2) % pages + 1
    VRFW.host.command(TP.SOUND, self.spec.sound or TP.SE_MOVE)
    self:show(p, 0, true)
    return true
  end

  --- Advanced: The screen's tab layer focused `slot` (its OnChangeFocus): during a page turn the pager learns that the
  --- screen showed the tab (its rebuild done, VRFW.tab_pager focus), else the slot is kept for the next step or wrap.
  function TP:sync(slot)
    if type(slot) ~= "number" then
      return
    end
    if self.turning then
      self:focus(slot)
    else
      self.slot = slot
    end
  end

  --- Advanced: Paints a mod's tab icon on tab slot (layer, slot): sprites `on` / `off` of atlas `atlas` in the tab's two
  --- icon slots; `plate` = true / false shows / hides the tab's plate (nil leaves it). Shared by the bank, the equip
  --- pickers and the skill tabs.
  function TP.paint_icon(layer, slot, atlas, on, off, plate)
    funcLuaMenuCommand(TP.SPRITE, layer, atlas, on, TP.ICON_ON, 0, slot)
    funcLuaMenuCommand(TP.SPRITE, layer, atlas, off, TP.ICON_OFF, 0, slot)
    if plate ~= nil then
      funcLuaMenuCommand(TP.MESH_VISIBLE, layer, TP.TAB_PLATE, plate, slot)
    end
  end

  --- Advanced: One tab step from `slot` (d = 1 next, -1 previous): inside the page the focus moves; past the page's last
  --- tab the next page opens on its first tab, before its first tab the previous page on its last one, wrapping from
  --- the last page to the first and back (the album's rule; a one-page bar wraps on itself). Answers true when it turned.
  function TP:step(slot, d)
    local n = #self:list(self.page)
    local pages = self:pages()
    local to = slot + d
    if pages <= 1 and n > 0 then
      to = to % n
    end
    if to >= 0 and to < n then
      self:set_focus(to, n, true)
      return false
    end
    local p = d > 0 and self.page % pages + 1 or (self.page - 2) % pages + 1
    local first = p == 1 and 0 or self.spec.pinned
    self:show(p, d > 0 and first or #self:list(p) - 1, true)
    return true
  end

  --- Advanced: Moves the focus to `slot`, turning the page at the edge slots; answers true when it turned.
  function TP:focus(slot)
    if self.turning then
      self.rebuilt = true
      self.slot = slot
      return false
    end
    local prev = self.slot
    self.slot = slot
    local pages = self:pages()
    if pages <= 1 or type(slot) ~= "number" or type(prev) ~= "number" then
      return false
    end
    local n = #self:list(self.page)
    if n < 3 then
      return false
    end
    local ok, has = pcall(funcLuaMenuCommand, TP.HAS_FOCUS, self.spec.layer)
    if ok and has == false then
      return false
    end
    if prev == n - 1 and slot == 0 then
      self:show(self.page % pages + 1, self.spec.pinned, true)
      return true
    elseif prev == 0 and slot == n - 1 then
      local p = (self.page - 2) % pages + 1
      self:show(p, #self:list(p) - 1, true)
      return true
    end
    return false
  end

  --- Advanced: Namespace of the tab pager: pages a long tab list into screens of tabs.
  VRFW.tab_pager = TP
end
