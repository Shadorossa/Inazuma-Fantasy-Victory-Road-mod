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
      LIST_REBUILD = 263276803,      -- (equip list layer[, false = the focus stays]): the game fills the list again
      LIST_FOCUS_ROW = 306610847,    -- (list layer, row)
      FOCUS_SET = 1778826357,        -- (layer, instance, true)
      MISSING = VRFW.crc32("CMND_VRFW_PICKER_MISSING"),               -- (kind) -> the first missing row handle; "" ends it
      MISSING_SERIES = VRFW.crc32("CMND_VRFW_PICKER_MISSING_SERIES"), -- (all, series type...): the series the filter allows
      MISSING_ITEM = VRFW.crc32("CMND_VRFW_PICKER_MISSING_ITEM"),     -- (handle) -> the item of a missing row, 0 for none
      MISSING_ROWS = VRFW.crc32("CMND_VRFW_PICKER_MISSING_ROWS"),     -- () -> the missing rows of the last rebuild
    },
    -- the missing rows' handles from the first one (VRFW.picker_list.MISSING_BASE, MISSING_SPAN): one per album item
    MISSING_SPAN = 0x10000,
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
    -- what a missing item's tile dims (VRFW.disabled_rows.paint): the colour preset of the tile's object, no texts
    TILE_LOOK = { material = "gray_out", text_nodes_focused = {}, text_nodes_unfocused = {} },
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
  --- item), is_worn(item), keep_icons (true: a tile's icon is drawn again only when its item changes), is_dimmed(item)
  --- (optional: the player's own item that is drawn dimmed; a press on it goes to the retail screen),
  --- accept_command (the function command of a screen whose Accept is one, and not the retail OnEnter),
  --- view = { columns, rows } (the tiles a row
  --- and the rows shown: the list object's mLineNum and mViewNum in the screen's menus TOML), mod_tabs = { list_command (-> array of
  --- { key, mod, icon, icon_off, emblems }), select_command (key or "") } for the mods' tabs after the game's, and
  --- tab_keys = { previous, next } (function key ids) for a bar the picker steps itself: one tab per key over every
  --- tab, the bar's shown tabs following the step when there are more than it holds (L2 / R2 turn the bar's pages
  --- through the automatic page keys, VRFW.tab_pages), page_caps = { offset, width } for their prompts in the bar's end
  --- caps (VRFW.tab_bar_caps cap_offset / cap_width), and leads = { {
  --- handle, draw(layer, instance), worn(), off() } } for a list that starts with tiles of the screen's own (the lead
  --- rows of VRFW.picker_list.lead: `handle` names no inventory item, `draw` paints the tile, `worn` says whether it
  --- shows the worn plate, the optional `off` whether it is disabled: drawn dimmed, never worn, a press on it refused;
  --- read when the tile shows another row; handle nil = no such tile), a costly preview: take_focus(handle) (the screen acts on that item from
  --- now on), load_models(handle) (-> true when models now build), models_built() (-> every one of them is in),
  --- preview_rest_frames and is_ready() (true once the screen takes previews), and missing = the picker kind ("kit", "emblem") whose list also holds the
  --- items the player does not have yet (CMND_VRFW_PICKER_MISSING, the album its mod handed over): drawn dimmed, a press
  --- on one refused.
  --- A screen without tabs has no tabs_command: its list is rebuilt by the game's own command and hides the tab bar with
  --- hidden_layers.
  function Grid.new(rules)
    local series_list = {}
    if rules.tabs_command ~= nil then
      series_list = VRFW.host.command(rules.tabs_command)
    end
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
    picker.shown, picker.tiles, picker.dimmed = {}, {}, {}
    picker.worn, picker.worn_news = {}, nil
    picker.hidden = {}
    for _, layer in ipairs(rules.hidden_layers or {}) do
      picker.hidden[layer] = true
    end
    -- The costly preview (rules.load_models): the focused handle (`wanted`) and the one whose models are shown
    -- (`previewed`), whether those must load again (`stale`), still build, and had `news` since the last frame; whether
    -- the focus had `rested` before its last move; the frames of that move and of the last load.
    picker.frame, picker.moved_at, picker.asked_at, picker.rested = 0, -1000, 0, false
    picker.wanted, picker.previewed, picker.stale, picker.building, picker.news = nil, nil, false, false, false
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

  --- The game fills the list again: `keep` leaves the focus where it is, else the first row takes it. For a screen
  --- without tabs (Picker:show_tab fills the list of one with tabs, through the retail filter).
  function Picker:rebuild(keep)
    local rules = self.rules
    self.focused = -1
    self.tiles = {}
    self.edges_due = true
    self:forget_worn()
    funcLuaMenuCommand(Grid.C.LIST_REBUILD, rules.list, not keep)
    if not keep then
      funcLuaMenuCommand(Grid.C.LIST_FOCUS_ROW, rules.list, 0)
      funcLuaMenuCommand(Grid.C.FOCUS_SET, rules.item, 0, true)
    end
    self.log("list filled again: " .. tostring(funcLuaMenuCommand(Grid.C.LIST_COUNT, rules.list)) .. " "
      .. tostring(rules.item_word) .. ", " .. tostring(self:missing_rows()) .. " missing")
  end

  --- Advanced: From the next fill on, the list holds the missing items (`on`) or only the player's own.
  function Picker:show_missing(on)
    local base = funcLuaCommand(Grid.C.MISSING, on and self.rules.missing or "")
    self.missing_base = on and type(base) == "number" and base ~= 0 and base or nil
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
  --- shown window (nie.exe 0x546460: focused row - window start = the focused tile), so that first row is the focused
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
    if self.hidden[layer] then
      funcLuaMenuCommand(Grid.C.LAYER_VISIBLE, layer, instance, false)
    elseif layer == Grid.TAB_BAR then
      LISTVIEW.ChangeListTabLRGaiji(layer, instance, false)
    elseif layer == Grid.TAB and instance == 0 then
      -- The retail screen has one tab and one focus slot: like the character bank, the tab layer gets one slot per tab.
      funcLuaMenuCommand(Grid.C.FOCUS_NUM, layer, #self.tabs)
      if self.pager ~= nil then
        self.pager:open_layer(layer, instance)
      end
    elseif layer == self.rules.item then
      self.shown[instance], self.tiles[instance], self.dimmed[instance] = nil, nil, nil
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
    self.ended = true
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
      local item = lead ~= nil or self:item_of(handle)
      if not item or item == 0 then
        return
      end
      local missing = lead == nil and self:missing_item(handle) ~= nil
      local off = lead ~= nil and lead.off ~= nil and lead.off() == true
      local dim = missing or off
      if not dim and lead == nil and rules.is_dimmed ~= nil then
        dim = rules.is_dimmed(item) == true
      end
      if dim ~= (self.dimmed[instance] == true) then
        self.dimmed[instance] = dim
        self:dim_tile(layer, instance, dim)
      end
      tile = { handle = handle, item = lead == nil and item, missing = missing, off = off }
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
        -- the engine does not paint an item icon its slot already holds: a kit scrolled away and back on this tile
        -- would leave the lead's sprite on top of it, so the slot forgets the item before the lead is drawn
        VRFW.host.menu_command(VRFW.commands.MODEL_SLOT_RESET, layer, instance, tiles.ICON_TEX)
        lead.draw(layer, instance)
      else
        rules.draw_icon(layer, instance, item)
      end
    end
    local worn
    if lead ~= nil then
      worn = not tile.off and lead.worn() == true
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

  --- The item of missing row `handle` (the picker's missing items); nil for any other handle. A missing row's handle
  --- names the same album item in every rebuild: asked once per handle and screen, as the engine names the focused
  --- handle on every frame.
  function Picker:missing_item(handle)
    local base = self.missing_base
    if base == nil or type(handle) ~= "number" or handle < base or handle >= base + Grid.MISSING_SPAN then
      return nil
    end
    self.missing_items = self.missing_items or {}
    local item = self.missing_items[handle]
    if item == nil then
      item = funcLuaCommand(Grid.C.MISSING_ITEM, handle)
      item = type(item) == "number" and item or 0
      self.missing_items[handle] = item
    end
    return item ~= 0 and item or nil
  end

  --- Advanced: The item of `handle` on the grid: a missing row's item, else the inventory item; 0 for a lead tile or none.
  function Picker:item_of(handle)
    if handle == nil or handle == 0 or self:lead_of(handle) ~= nil then
      return 0
    end
    local item = self:missing_item(handle) or funcLuaCommand(Grid.C.ITEM_ID, handle, 0)
    return type(item) == "number" and item or 0
  end

  --- Advanced: The list's rows that are missing items (0 without them): the player's own rows are the list's count less these.
  function Picker:missing_rows()
    if self.missing_base == nil then
      return 0
    end
    return tonumber(funcLuaCommand(Grid.C.MISSING_ROWS)) or 0
  end

  --- Tile `instance` drawn dimmed while it shows a missing item or a lead tile that is off (VRFW.disabled_rows, the
  --- disabled look), its own look back after.
  function Picker:dim_tile(layer, instance, on)
    if VRFW.disabled_rows ~= nil then
      VRFW.disabled_rows.paint(layer, instance, on, Grid.TILE_LOOK)
    end
  end

  --- The series the list's filter `params` lets through, told to the missing rows (CMND_VRFW_PICKER_MISSING_SERIES).
  --- The list is an allow list, as the game's fill reads it (0xD8FDB0): an entry counts by being there, whatever its
  --- `option` says (the filter off is the whole-group entry with option 0). Every series with the whole-group entry or
  --- without any series box, else the series of the boxes.
  local function tell_series(params)
    local all, types = false, {}
    for _, param in ipairs(params or {}) do
      if param.listItemType == Grid.FILTER_WHOLE_GROUP and param.value == Grid.FILTER_SERIES then
        all = true
      elseif param.listItemType == Grid.FILTER_SERIES then
        types[#types + 1] = param.value
      end
    end
    funcLuaCommand(Grid.C.MISSING_SERIES, all or #types == 0, table.unpack(types))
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

  --- The engine names the focused `handle`, and names it again on every frame the focus stays there: only a change of
  --- handle counts. The screen takes the focus at once (rules.take_focus); the item's models load when the focus has
  --- rested rules.preview_rest_frames, so a moving cursor asks for one preview and not one per tile it crosses (the
  --- first move after a rest loads with the next frame). Nothing is taken before rules.is_ready() is true.
  function Picker:preview(handle)
    if handle == self.wanted or (handle ~= 0 and not self.ready) then
      return
    end
    self.rested = self:has_rested()
    self.wanted, self.moved_at = handle, self.frame
    self.rules.take_focus(handle)
  end

  --- True once the focus has stayed rules.preview_rest_frames on its item.
  function Picker:has_rested()
    return self.frame - self.moved_at >= self.rules.preview_rest_frames
  end

  --- The focused item's models load again: its look changed while it kept the focus. They load in their turn, as a new
  --- focus does.
  function Picker:reload()
    self.stale = self.wanted ~= nil and self.wanted ~= 0
  end

  --- Loads the models of the focused item when they are not the ones shown. Never while the last ones still build: the
  --- game frees a model that loads by closing its files, and its main thread then waits until the disk has answered the
  --- read that runs (docs/framework/emblem-grid.md, «One preview at a time»). Whatever was focused meanwhile loads
  --- once, when the models are in.
  function Picker:load_preview()
    if self.building or (self.wanted == self.previewed and not self.stale) or not (self.rested or self:has_rested()) then
      return
    end
    local why = self.wanted == self.previewed and "its look changed" or "focus"
    self.previewed, self.stale, self.rested = self.wanted, false, false
    self.asked_at = self.frame
    self.building = self.rules.load_models(self.previewed) and not self.rules.models_built()
    self.log("preview: handle " .. tostring(self.previewed) .. ", item " .. tostring(self:item_of(self.previewed)) .. " (" .. why
      .. "), " .. tostring(self.frame - self.moved_at) .. " frame(s) after the focus moved")
  end

  --- A menu model was built since the last frame (VRFW.menu_event.MODEL_BUILT): the preview is in once the screen's models all are.
  function Picker:check_built()
    self.news = false
    if self.building and self.rules.models_built() then
      self.building = false
      self.log("preview: handle " .. tostring(self.previewed) .. " built after " .. tostring(self.frame - self.asked_at)
        .. " frame(s)")
    end
  end

  --- One frame of a screen with a preview, after the retail Step: the screen's readiness is read until it is true, and
  --- the focused item's models load when they are due (no game call on the other frames).
  function Picker:step()
    self.frame = self.frame + 1
    if not self.ready then
      self.ready = self.rules.is_ready()
    end
    if self.news then
      self:check_built()
    end
    self:load_preview()
  end

  --- The Accept press on the focused tile: a missing item is not the player's, the press tells how to get it; a lead tile
  --- that is off refuses it; true when the press is for the retail screen.
  function Picker:accept_tile()
    local tile = self.tiles[self.focused]
    if tile ~= nil and tile.missing then
      VRFW.how_to_get.start(tile.item, { menu = self.rules.menu, back = function()
        if self.ended then
          return
        end
        if self.rules.tabs_command == nil then
          self:rebuild(true)
          return
        end
        local slot = funcLuaMenuCommand(Grid.C.FOCUSED, Grid.TAB)
        if type(slot) == "number" then
          self:show_tab(slot)
        end
      end })
      return false
    end
    if tile ~= nil and tile.off then
      if VRFW.disabled_rows ~= nil then
        VRFW.disabled_rows.refuse()
      end
      return false
    end
    self:forget_worn()
    return true
  end

  --- Advanced: Hands the retail equip screen of this script to a picker for `rules`: wraps its callbacks once for
  --- `owner` and answers the screen state { picker }. `on_init(screen)` runs before the retail OnInit. A screen with a
  --- costly preview (rules.load_models) hands the engine's focus calls to Picker:preview and its frames to Picker:step.
  function Grid.attach(owner, rules, on_init)
    local screen = { picker = nil }
    local wrap = VRFW.host.wrap_once
    wrap("OnInit", owner, function(retail, ...)
      screen.picker = nil
      if on_init ~= nil then
        on_init(screen)
      end
      -- the missing rows are asked before the retail OnInit builds the list the first time
      local base = rules.missing ~= nil and funcLuaCommand(Grid.C.MISSING, rules.missing) or 0
      retail(...)
      screen.picker = Grid.new(rules)
      if screen.picker ~= nil and type(base) == "number" and base ~= 0 then
        screen.picker.missing_base = base
      end
      if screen.picker ~= nil and rules.load_models ~= nil then
        VRFW.menu_event.on(VRFW.menu_event.MODEL_BUILT, rules.menu, owner .. ".models", function()
          -- read with the next frame: the model's own script still runs here
          if screen.picker ~= nil then
            screen.picker.news = true
          end
        end)
      end
    end)
    -- «How to get it» waits over this screen's frames, and the retail crest screen has no frame step of its own
    if rules.missing ~= nil and type(Step) ~= "function" then
      wrap("Step", owner .. ".frames", function(retail, ...)
        return retail(...)
      end, { create = true })
    end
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
      if rules.missing ~= nil then
        tell_series(params)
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
      if picker:accept_tile() then
        return retail(layer, instance, ...)
      end
    end)
    -- The tab keys step the tab bar (rules.tab_keys); the other function keys act on the focused item.
    wrap("OnFunction", owner, function(retail, command, ...)
      local picker = screen.picker
      if picker == nil then
        return retail(command, ...)
      end
      if picker:function_key(command) or (command == rules.accept_command and not picker:accept_tile()) then
        return
      end
      picker:forget_worn()
      return retail(command, ...)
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
      if rules.missing ~= nil then
        funcLuaCommand(Grid.C.MISSING, "")
      end
      return retail(...)
    end)
    return screen
  end
end
