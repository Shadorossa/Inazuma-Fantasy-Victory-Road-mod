-- lua_patch.scope: lazy
-- menu_engine: the EQUIP PICKER GRID (VRFW UI piece `VRFW.equip_grid`): a retail equip list drawn as a honeycomb of tiles under a series tab bar.
-- Defines functions only: no engine call at load time.
if VRFW.equip_grid == nil then
  local Grid = {
    C = {
      ITEM_ID = VRFW.commands.ITEM_OF_INVENTORY,          -- (inventory handle, 0) -> item id
      MESH_VISIBLE = 3405944500, LAYER_VISIBLE = 711242136, TEXT_VISIBLE = 2735666188,
      LIST_COUNT = VRFW.commands.LIST_COUNT,       -- (list layer) -> rows in the list
      FOCUSED_ROW = VRFW.commands.FOCUSED_ROW,     -- (list layer) -> the focused row of the whole list
      SPRITE = 558735651,            -- (layer, atlas, sprite, texture slot, 0, instance)
      FOCUS_NUM = VRFW.commands.FOCUS_COUNT,-- (layer, focus slots)
      FOCUSED = VRFW.commands.FOCUS_INDEX,          -- (layer) -> focused instance
      MATERIAL_COLOUR = VRFW.commands.MATERIAL_COLOR,   -- (layer, instance, colour preset, r, g, b)
      THEME_COLOUR = 1215391656,     -- CMND_VRFW_THEME_COLOR (name) -> r, g, b
    },
    -- the retail tab bar every equip list has: its bar, its tabs and the tab name under the bar
    TAB_BAR = VRFW.name_ids.cmn06_01_list_tab_attach,
    TAB = VRFW.name_ids.cmn06_20_list_tab_item,
    TAB_NAME = VRFW.name_ids._text_list_tab01,
    -- retail tab icon types: 74 all, 42 + series type for a series (chara_bank_menu)
    ICON_ALL = 74, ICON_SERIES = 42,
    -- The tab icon atlas and the tab's two icon slots (as the retail LISTVIEW.SetupTabIcon names them; a mod tab's
    -- icon is painted by VRFW.tab_pager.paint_icon).
    ICON_ATLAS = 1395458492, ICON_SLOT_ON = 3229351341, ICON_SLOT_OFF = 380437824,
    -- the retail tab bar holds at most 10 tabs (LISTVIEW.UpdateAttachTabNum traces 1 to 10 tab locators)
    BAR_CAPACITY = 10,
    -- The retail filter array is an allow list of (listItemType, value, option): type 1 is one series box, its value the
    -- series type 1..9 (item_filter_menu UpdateItem indexes its series table with it); type 8 with value 1 stands for
    -- every series box at once (item_filter_menu_inc CreateDefaultFilerParamArray, the same for kits and emblems).
    FILTER_SERIES = 1, FILTER_WHOLE_GROUP = 8,
    -- The bar's fourth retail background has the widest band (805 px): 10 tabs (792 px) fit between its end caps.
    BAR_WIDE_BAND = 4,
    -- the tile's two plates (vs01_43): the retail one for the worn item, the second one for every other item
    PLATE_WORN = 2668225226,         -- _enjoy_list_p1_base01
    PLATE_OTHER = 294053161,         -- _enjoy_list_p2_base01
    PLATE_OTHER_SLOT = 2890361628,   -- enjoy_list_p2_base01
    -- the honeycomb layout's two spare quads carry the fade bands over the grid's top and bottom edges; a band shows
    -- only while rows of the list are hidden past its edge (Picker:place_edges)
    FADE_TOP = { mesh = 3350943237, slot = 1736249803 },      -- _spirit_list_base01
    FADE_BOTTOM = { mesh = 458268027, slot = 3019955541 },    -- _gtxt_spirit01
  }
  --- Advanced: The equip picker grid: `new(rules)` gives the picker a screen's retail callbacks are handed to (docs/framework/emblem-grid.md).
  VRFW.equip_grid = Grid

  local Picker = {}
  Picker.__index = Picker

  --- Advanced: A picker for `rules`; nil when the series of its tabs cannot be read (the caller then leaves the screen retail).
  --- rules: log_tag, stem (the menu script), menu, list, item (layer ids), tabs_command (-> array of { id, ty }),
  --- item_word (for the log), art (atlas id), fade_top, fade_bottom, plate_other (sprite ids), fade_colour (colour
  --- preset of the list object), hidden_layers (array of layer ids hidden when they open), draw_icon(layer, instance,
  --- item), is_worn(item), keep_icons (true: a tile's icon is drawn again only when its item changes),
  --- preview_rest_frames, is_ready() (true once the screen takes previews), view = { columns, rows } (the tiles a row
  --- and the rows shown: the list object's mLineNum and mViewNum in the screen's menus TOML), mod_tabs = { list_command (-> array of
  --- { key, mod, icon, icon_off, emblems }), select_command (key or "") } for the mods' tabs after the game's, and
  --- tab_keys = { previous, next } (function key ids) for a bar the picker steps itself: one tab per key over every
  --- tab, the bar's shown tabs following the step when there are more than it holds (L2 / R2 turn the bar's pages
  --- through the automatic page keys, VRFW.tab_pages), page_caps = { offset, width } for their prompts in the bar's end
  --- caps (VRFW.tab_bar_caps cap_offset / cap_width), and leads = { {
  --- handle, draw(layer, instance), worn() } } for a list that starts with tiles of the screen's own (the lead rows of
  --- VRFW.picker_list.lead: `handle` names no inventory item, `draw` paints the tile, `worn` says whether it shows the
  --- worn plate; handle nil = no such tile).
  function Grid.new(rules)
    local series_list = VRFW.host.command(rules.tabs_command)
    if type(series_list) ~= "table" then
      return nil
    end
    local picker = setmetatable({}, Picker)
    picker.rules = rules
    picker.log = VRFW.logger.new(rules.log_tag)
    -- Every tab in bar order, the tabs of the shown page, the tab whose items the list shows, and the tab pager.
    picker.entries = { { id = 0, icon = Grid.ICON_ALL } }
    for _, series in ipairs(series_list) do
      picker.entries[#picker.entries + 1] = { id = series.id, series_type = series.ty, icon = Grid.ICON_SERIES + series.ty }
    end
    local game_tabs = #picker.entries
    local mod_tabs = rules.mod_tabs
    if mod_tabs ~= nil then
      -- The mods' tabs follow the game's series tabs: they fill the next pages.
      local declared = VRFW.host.command(mod_tabs.list_command)
      for _, tab in ipairs(type(declared) == "table" and declared or {}) do
        picker.entries[#picker.entries + 1] = { key = tab.key, mod = tab.mod, sprite = tab.icon, sprite_off = tab.icon_off,
          count = tab.emblems }
      end
      funcLuaCommand(mod_tabs.select_command, "")
    end
    picker.tabs, picker.current, picker.pager = picker.entries, picker.entries[1], nil
    picker.focused = -1
    picker.shown, picker.tiles = {}, {}
    picker.worn, picker.worn_news = {}, nil
    picker.hidden = {}
    for _, layer in ipairs(rules.hidden_layers or {}) do
      picker.hidden[layer] = true
    end
    picker.frame, picker.moved_at, picker.pending, picker.previewed = 0, -1000, nil, nil
    -- the fade bands: themed (a colour to fade into), shown per edge, and whether the focused tile places them again
    picker.fades_on, picker.edges, picker.edges_due = false, {}, true
    picker.ready, picker.acting = false, nil
    if rules.tab_keys ~= nil or #picker.entries > Grid.BAR_CAPACITY then
      picker.pager = VRFW.tab_pager.new({
        name = rules.stem, layer = Grid.TAB, per_page = Grid.BAR_CAPACITY, pinned = 0, entries = picker.entries,
        caps = rules.page_caps,
        show = function(list)
          picker.tabs = list
        end,
        icon = function(slot, tab)
          picker:tab_icon(Grid.TAB, slot, tab)
        end,
        bar = function(count)
          LISTVIEW.UpdateAttachTabNum(count, Grid.TAB_BAR)
          LISTVIEW.SetBgTextureListTab(Grid.BAR_WIDE_BAND, Grid.TAB_BAR)
        end,
        changed = function()
          picker:show_tab(picker.pager.slot or 0)
        end,
      })
      picker.pager:reset()
    end
    picker.log("tabs: " .. tostring(game_tabs) .. " of the game, " .. tostring(#picker.entries - game_tabs)
      .. " of mods, " .. tostring(picker.pager and picker.pager:pages() or 1) .. " page(s)")
    return picker
  end

  --- The icon of `tab` on tab slot (layer, slot): a mod tab shows its own two sprites, a game tab its retail type.
  function Picker:tab_icon(layer, slot, tab)
    if tab.key == nil then
      -- The tab keeps its plate (the selected tab's highlight), as in the character bank.
      LISTVIEW.SetupTabIcon(layer, slot, tab.icon, true)
      return
    end
    VRFW.tab_pager.paint_icon(layer, slot, Grid.ICON_ATLAS, tab.sprite, tab.sprite_off, true)
  end

  --- The list shows the items of the tab on `slot` of the shown page: a mod tab's set is kept by the framework's
  --- list filter (rules.mod_tabs.select_command), a series tab narrows the retail filter (Picker:filter).
  function Picker:show_tab(slot)
    local rules = self.rules
    local tab = self.tabs[slot + 1]
    if tab == nil then
      return
    end
    self.current = tab
    self.focused = -1
    self.tiles = {}
    self.edges_due = true
    if rules.mod_tabs ~= nil then
      funcLuaCommand(rules.mod_tabs.select_command, tab.key or "")
    end
    ApplyItemFilter(rules.menu, 1, rules.list, rules.item)
    self.log("tab slot " .. tostring(slot) .. " of page " .. tostring(self.pager and self.pager.page or 1)
      .. " (" .. tostring(tab.key or ("series type " .. tostring(tab.series_type))) .. "): "
      .. tostring(funcLuaMenuCommand(Grid.C.LIST_COUNT, rules.list)) .. " " .. tostring(rules.item_word))
  end

  --- The fade bands in the theme's background colour; without a theme there is no colour to fade into: no bands.
  --- They start hidden: the focused tile shows each one whose edge has rows hidden past it (Picker:place_edges).
  function Picker:setup_fades(layer)
    local rules = self.rules
    local r, g, b = funcLuaCommand(Grid.C.THEME_COLOUR, "bg")
    local themed = type(r) == "number"
    for _, band in ipairs({ { quad = Grid.FADE_TOP, sprite = rules.fade_top }, { quad = Grid.FADE_BOTTOM, sprite = rules.fade_bottom } }) do
      funcLuaMenuCommand(Grid.C.MESH_VISIBLE, layer, band.quad.mesh, false)
      if themed then
        funcLuaMenuCommand(Grid.C.SPRITE, layer, rules.art, band.sprite, band.quad.slot, 0, 0)
      end
    end
    if themed then
      funcLuaMenuCommand(Grid.C.MATERIAL_COLOUR, layer, 0, rules.fade_colour, r / 255, g / 255, b / 255)
    end
    self.fades_on, self.edges, self.edges_due = themed, {}, true
  end

  --- The fade bands as scroll cues, placed when the focused tile is `instance` and something the grid shows changed
  --- (the focus, a tile's item, a new tab, the list layer set up): the top band shows only while rows are hidden above
  --- the first shown row, the bottom band only while rows are hidden below the last one. A tile instance draws list
  --- row (instance + the list row on the grid's first tile), as the engine's list view counts its tiles from the
  --- shown window (nie.exe 0x545E20: focused row - window start = the focused tile), so that first row is the focused
  --- row less the focused tile; it is 0 at the top of the list.
  function Picker:place_edges(instance)
    self.edges_due = false
    if not self.fades_on then
      return
    end
    local rules = self.rules
    local row = funcLuaMenuCommand(Grid.C.FOCUSED_ROW, rules.list)
    local count = funcLuaMenuCommand(Grid.C.LIST_COUNT, rules.list)
    if type(row) ~= "number" or row < 0 or type(count) ~= "number" then
      return
    end
    local first = row - instance
    local shown = { top = first > 0, bottom = count > first + rules.view.columns * rules.view.rows }
    local changed = false
    for edge, quad in pairs({ top = Grid.FADE_TOP, bottom = Grid.FADE_BOTTOM }) do
      if self.edges[edge] ~= shown[edge] then
        self.edges[edge], changed = shown[edge], true
        funcLuaMenuCommand(Grid.C.MESH_VISIBLE, rules.list, quad.mesh, shown[edge])
      end
    end
    if changed then
      self.log("fade bands: top " .. tostring(shown.top) .. ", bottom " .. tostring(shown.bottom) .. " (first shown row "
        .. tostring(first) .. " of " .. tostring(count) .. ")")
    end
  end

  --- After the retail OnSetupLayer: the bar sized for the tabs, each tab's icon, the fade bands and the tile's dress.
  function Picker:setup_layer(layer, instance)
    local rules = self.rules
    -- a page prompt waits hidden until the caps place it (a bar of one page: never)
    if self.pager ~= nil and self.pager:setup_layer(layer, instance) then
      return
    elseif layer == Grid.TAB_BAR then
      LISTVIEW.UpdateAttachTabNum(#self.tabs)
      LISTVIEW.SetBgTextureListTab(Grid.BAR_WIDE_BAND, layer)
      funcLuaMenuCommand(Grid.C.TEXT_VISIBLE, layer, Grid.TAB_NAME, false, 0)
    elseif layer == Grid.TAB then
      local tab = self.tabs[instance + 1]
      funcLuaMenuCommand(Grid.C.LAYER_VISIBLE, layer, instance, tab ~= nil)
      if tab ~= nil then
        self:tab_icon(layer, instance, tab)
      end
    elseif layer == rules.list then
      self:setup_fades(layer)
    elseif layer == rules.item then
      VRFW.emblem_grid.dress_tile(layer, instance)
      funcLuaMenuCommand(Grid.C.SPRITE, layer, rules.art, rules.plate_other, Grid.PLATE_OTHER_SLOT, 0, instance)
    end
  end

  --- After the retail OnOpenLayer: the LB / RB prompts in the bar, one focus slot per tab, the rules' hidden layers.
  function Picker:open_layer(layer, instance)
    if layer == Grid.TAB_BAR then
      LISTVIEW.ChangeListTabLRGaiji(layer, instance, false)
    elseif layer == Grid.TAB and instance == 0 then
      -- The retail screen has one tab and one focus slot: like the character bank, the tab layer gets one slot per tab.
      funcLuaMenuCommand(Grid.C.FOCUS_NUM, layer, #self.tabs)
      if self.pager ~= nil then
        self.pager:open_layer(layer, instance)
      end
    elseif layer == self.rules.item then
      self.shown[instance], self.tiles[instance] = nil, nil
    elseif self.hidden[layer] then
      funcLuaMenuCommand(Grid.C.LAYER_VISIBLE, layer, instance, false)
    end
  end

  --- The player's filter `params` narrowed to the series of the shown tab: every other series box and the whole-group
  --- entry are left out, and the tab's box stays only when the player's filter allows that series. A tab without a
  --- series (the «all» tab, a mod tab) changes nothing.
  function Picker:filter(params)
    local tab = self.current
    if tab == nil or tab.series_type == nil then
      return params
    end
    local narrowed, allowed = {}, nil
    for _, param in ipairs(params or {}) do
      local whole_group = param.listItemType == Grid.FILTER_WHOLE_GROUP and param.value == Grid.FILTER_SERIES
      local series_box = param.listItemType == Grid.FILTER_SERIES
      if whole_group or (series_box and param.value == tab.series_type) then
        allowed = param.option
      elseif not series_box then
        narrowed[#narrowed + 1] = param
      end
    end
    if allowed ~= nil then
      narrowed[#narrowed + 1] = { listItemType = Grid.FILTER_SERIES, value = tab.series_type, option = allowed }
    end
    return narrowed
  end

  --- After the retail OnChangeFocus: LB / RB moved the tab layer's focus, the list follows the focused tab.
  function Picker:change_focus(layer, instance)
    if layer ~= Grid.TAB then
      return
    end
    -- The focused tab is read from the layer, as the retail tab screens do (equip_synergy_menu_list, chara_bank_menu).
    local focused = funcLuaMenuCommand(Grid.C.FOCUSED, layer)
    local tab = type(focused) == "number" and self.tabs[focused + 1] or nil
    if self.pager ~= nil and tab ~= nil then
      -- A page turn moves the focus itself: the pager learns that the screen showed the tab, as in the character bank.
      self.pager:sync(focused)
    end
    if tab == nil or tab == self.current then
      self.log("tab focus: callback instance " .. tostring(instance) .. ", focused " .. tostring(focused) .. ", no change")
      return
    end
    self:show_tab(focused)
  end

  --- The page and slot of entry `index` (1-based, over every tab) on the pager's bar.
  function Picker:place_of(index)
    local per, pinned = self.pager.spec.per_page, self.pager.spec.pinned
    if index <= per then
      return 1, index - 1
    end
    local own = per - pinned
    local k = index - per - 1
    return 2 + math.floor(k / own), pinned + k % own
  end

  --- A function key of the screen: true when it was a tab key (rules.tab_keys) and the next or previous tab of every tab is shown (wrapping at the ends); the bar shows that
  --- tab's part of the list when it holds fewer tabs.
  function Picker:function_key(command)
    local keys = self.rules.tab_keys
    if self.pager == nil or keys == nil or (command ~= keys.previous and command ~= keys.next) then
      return false
    end
    local index = 1
    for i, entry in ipairs(self.entries) do
      if entry == self.current then
        index = i
        break
      end
    end
    local count = #self.entries
    index = command == keys.next and index % count + 1 or (index - 2) % count + 1
    local page, slot = self:place_of(index)
    self.pager:show(page, slot, false)
    if self.current ~= self.entries[index] then
      self:show_tab(slot)
    end
    return true
  end

  --- The retail OnEnter equips the focused item whatever layer the decide came from, because the retail screen has
  --- one tab. With several tabs a decide on the tab layer (a click on a tab) only chooses the tab: true when the
  --- decide of (layer, instance) is on an item, so the caller equips; false on the tab bar, nothing is equipped.
  function Picker:accepts(layer, instance)
    local on_tab = layer == Grid.TAB or layer == Grid.TAB_BAR
    self.log("accept asked by OnEnter: layer " .. tostring(layer) .. ", instance " .. tostring(instance)
      .. (on_tab and ": a tab, nothing is equipped" or ": the focused item is equipped"))
    return not on_tab
  end

  --- The screen ends: the framework's list filter is released, so no other picker's list is kept to a mod tab.
  function Picker:finalize()
    if self.rules.mod_tabs ~= nil then
      funcLuaCommand(self.rules.mod_tabs.select_command, "")
    end
  end

  --- Whether the team wears `item` (rules.is_worn), kept per item until the input news moves or the screen accepts or
  --- runs a function key (Picker:forget_worn): the engine asks every tile every frame, and the retail check reads the
  --- team's equipment each time (owner log 2026-12-05: ~150,000 GET_TEAM_SET_INFO from the kit and emblem pickers).
  function Picker:worn_of(item)
    local news = VRFW.input_news.version()
    if news ~= self.worn_news then
      self.worn, self.worn_news = {}, news
    end
    local worn = self.worn[item]
    if worn == nil then
      worn = self.rules.is_worn(item) == true
      self.worn[item] = worn
    end
    return worn
  end

  --- The team's equipment may change now (an accept, a function key): every worn answer is asked again.
  function Picker:forget_worn()
    self.worn = {}
  end

  --- In place of the retail UpdateItemEquipLine: tile `instance` shows the item of `handle`, its plate, tick and cursor.
  --- The engine calls it on every frame for every tile, so a tile keeps what it shows (self.tiles[instance]: handle,
  --- item, worn, lit) and the engine is told only what changed: the item of a handle is read once per handle, the plates
  --- and tick when the worn answer changes, the outline when the focus does. A tile layer that opens again
  --- (Picker:open_layer) or a new tab (Picker:show_tab) starts from nothing.
  function Picker:update_line(layer, instance, handle, focused)
    local rules = self.rules
    local tile = self.tiles[instance]
    local lead = self:lead_of(handle)
    if tile == nil or tile.handle ~= handle then
      -- a lead tile names no item: the screen draws it (item false)
      local item = lead ~= nil or funcLuaCommand(Grid.C.ITEM_ID, handle, 0)
      if not item then
        return
      end
      tile = { handle = handle, item = lead == nil and item }
      self.tiles[instance] = tile
      -- a tile shows another row: the list scrolled or was built again, the fade bands are placed again
      self.edges_due = true
    end
    local item = tile.item
    local tiles = VRFW.emblem_grid
    local picture = item or handle
    if not rules.keep_icons or self.shown[instance] ~= picture then
      self.shown[instance] = picture
      if lead ~= nil then
        lead.draw(layer, instance)
      else
        rules.draw_icon(layer, instance, item)
      end
    end
    local worn
    if lead ~= nil then
      worn = lead.worn() == true
    else
      worn = self:worn_of(item)
    end
    if tile.worn ~= worn then
      tile.worn = worn
      if worn then
        -- The worn mark follows the item the team wears, read per item: the log names the tile that shows it.
        self.log("worn: item " .. tostring(item) .. ", handle " .. tostring(handle) .. ", on tile " .. tostring(instance)
          .. " of the shown list")
      end
      funcLuaMenuCommand(Grid.C.MESH_VISIBLE, layer, Grid.PLATE_WORN, worn, instance)
      funcLuaMenuCommand(Grid.C.MESH_VISIBLE, layer, Grid.PLATE_OTHER, not worn, instance)
      tiles.mark_tile(layer, instance, worn)
    end
    local lit = focused == true
    if lit and instance ~= self.focused then
      local before = self.tiles[self.focused]
      if before ~= nil and before.lit then
        before.lit = false
        tiles.highlight_tile(layer, self.focused, false)
      end
      self.focused = instance
    end
    if tile.lit ~= lit then
      tile.lit = lit
      tiles.highlight_tile(layer, instance, lit)
      self.edges_due = true
    end
    if lit and self.edges_due then
      self:place_edges(instance)
    end
    -- the page prompts are placed over the first frames of the screen only (while the caps wait for the bar)
    if lit and self.pager ~= nil then
      self.pager:caps_step()
    end
  end

  --- The lead tile (rules.leads) of `handle`; nil for an inventory item's.
  function Picker:lead_of(handle)
    for _, lead in ipairs(self.rules.leads or {}) do
      if lead.handle ~= nil and handle == lead.handle then
        return lead
      end
    end
    return nil
  end

  --- Runs `load(handle)`, the screen's preview of the focused item, and logs who asked for it.
  function Picker:load_preview(handle, load, asked_by)
    local waited = self.pending ~= nil and self.frame - self.moved_at or 0
    self.pending, self.previewed = nil, handle
    load(handle)
    local item = handle ~= 0 and self:lead_of(handle) == nil and funcLuaCommand(Grid.C.ITEM_ID, handle, 0) or 0
    self.log("preview: handle " .. tostring(handle) .. ", item " .. tostring(item) .. ", asked by " .. tostring(asked_by)
      .. ", after " .. tostring(waited) .. " frame(s) of rest")
  end

  --- The engine names the focused `handle`, and names it again on every frame the focus stays there. Only a change of
  --- handle counts: its preview loads at once when the focus had rested, and otherwise when it rests again
  --- (rules.preview_rest_frames), so a moving cursor asks for one preview and not one per tile it crosses. The same
  --- handle loads again only when the screen asks for it (Grid.reload_models). Nothing loads before rules.is_ready()
  --- is true.
  function Picker:preview(handle, load, asked_by)
    if handle ~= 0 and not self.ready then
      return
    end
    local focused = self.pending
    if focused == nil then
      focused = self.previewed
    end
    if handle == focused then
      return
    end
    local rested = self.frame - self.moved_at >= (self.rules.preview_rest_frames or 0)
    self.moved_at = self.frame
    if handle == 0 or rested then
      self.pending = nil
      return self:load_preview(handle, load, asked_by)
    end
    self.pending = handle
  end

  --- The waiting preview loads now for `asked_by`; a focus that came back to the loaded item has nothing to load.
  function Picker:load_pending(load, asked_by)
    if self.pending == self.previewed then
      self.pending = nil
    elseif self.pending ~= nil then
      self:load_preview(self.pending, load, asked_by)
    end
  end

  --- One frame, after the retail Step: the screen's readiness is read until it is true, and the waiting preview loads
  --- once the focus has rested.
  function Picker:step(load)
    self.frame = self.frame + 1
    if not self.ready then
      self.ready = self.rules.is_ready == nil or self.rules.is_ready() == true
    end
    if self.pending ~= nil and self.frame - self.moved_at >= (self.rules.preview_rest_frames or 0) then
      self:load_pending(load, "rest")
    end
  end

  --- The screen acts on the focused item through `action` (accept, a function key), named `name` in the log: the
  --- waiting preview loads first, so the action finds the focused item loaded. An action may last many frames (a retail
  --- key that opens a window), so nothing is remembered about it while it runs.
  function Picker:act(load, name, action, ...)
    self:load_pending(load, name)
    return action(...)
  end

  --- Advanced: Hands the retail equip screen of this script to a picker for `rules`: wraps its callbacks once for
  --- `owner` and answers the screen state { picker, load }. `on_init(screen)` runs before the retail OnInit; a screen
  --- with a costly preview sets `screen.load` (the retail preview function) from its own UpdateItemEquipMenu wrapper,
  --- and accept and the function keys then load the waiting preview first (Picker:act).
  function Grid.attach(owner, rules, on_init)
    local screen = { picker = nil, load = nil }
    local wrap = VRFW.host.wrap_once
    wrap("OnInit", owner, function(retail, ...)
      screen.picker, screen.load = nil, nil
      if on_init ~= nil then
        on_init(screen)
      end
      retail(...)
      screen.picker = Grid.new(rules)
    end)
    wrap("OnSetupLayer", owner, function(retail, layer, instance)
      retail(layer, instance)
      if screen.picker ~= nil then
        screen.picker:setup_layer(layer, instance)
      end
    end)
    wrap("OnOpenLayer", owner, function(retail, layer, instance)
      retail(layer, instance)
      if screen.picker ~= nil then
        screen.picker:open_layer(layer, instance)
      end
    end)
    -- The tab narrows the player's own filter on its way to the engine; the stored filter is never changed.
    wrap("SetEquipListFilter", owner, function(retail, params, ...)
      if screen.picker ~= nil then
        params = screen.picker:filter(params)
      end
      return retail(params, ...)
    end)
    -- LB / RB move the tab layer's focus (the engine plays the retail move sound); the list follows the tab.
    wrap("OnChangeFocus", owner, function(retail, layer, instance)
      retail(layer, instance)
      if screen.picker ~= nil then
        screen.picker:change_focus(layer, instance)
      end
    end)
    -- A decide on a tab only chooses the tab: the retail OnEnter, which equips the focused item, is not run for it.
    wrap("OnEnter", owner, function(retail, layer, instance, ...)
      local picker = screen.picker
      if picker == nil then
        return retail(layer, instance, ...)
      end
      if not picker:accepts(layer, instance) then
        return
      end
      picker:forget_worn()
      if screen.load == nil then
        return retail(layer, instance, ...)
      end
      return picker:act(screen.load, "OnEnter", retail, layer, instance, ...)
    end)
    -- The tab keys step the tab bar (rules.tab_keys); the other function keys act on the focused item.
    wrap("OnFunction", owner, function(retail, command, ...)
      local picker = screen.picker
      if picker == nil then
        return retail(command, ...)
      end
      if picker:function_key(command) then
        return
      end
      picker:forget_worn()
      if screen.load == nil then
        return retail(command, ...)
      end
      return picker:act(screen.load, "OnFunction", retail, command, ...)
    end)
    wrap("UpdateItemEquipLine", owner, function(retail, layer, instance, handle, a4, focused, ...)
      if screen.picker == nil then
        return retail(layer, instance, handle, a4, focused, ...)
      end
      screen.picker:update_line(layer, instance, handle, focused)
    end)
    -- The framework's list filter belongs to this screen: it ends with it.
    wrap("FinalizeMenu", owner, function(retail, ...)
      if screen.picker ~= nil then
        screen.picker:finalize()
      end
      return retail(...)
    end)
    return screen
  end

  --- Advanced: Reloads the preview of the focused item `handle` of `screen` (Grid.attach): a preview that changed while
  --- the item kept the focus. The retail screen loads only a handle other than its focused one, and that state is a
  --- local of the screen's script, so `forget_focus()` (the screen's own code) clears it first. A preview that waits
  --- for the cursor to rest loads in its turn, with the changed look.
  function Grid.reload_models(screen, handle, forget_focus)
    local picker = screen.picker
    if picker == nil or screen.load == nil or handle == nil or handle == 0 then
      return
    end
    if picker.pending ~= nil or handle ~= picker.previewed then
      return
    end
    forget_focus()
    picker:load_preview(handle, screen.load, "reload")
  end
end
