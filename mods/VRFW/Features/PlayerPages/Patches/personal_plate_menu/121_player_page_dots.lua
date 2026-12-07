if VRFW.player_pages ~= nil and VRFW.player_pages.row == nil then
  local P = VRFW.player_pages

  local function Crc(text)
    return VRFW.ids.crc32(text)
  end

  local function Names(list)
    local out = {}
    for i, n in ipairs(list) do
      out[i] = Crc(n)
    end
    return out
  end

  local R = {
    C = {EXIST = VRFW.commands.IS_EXIST_LAYER, IS_OPEN = VRFW.commands.IS_OPEN_LAYER, LOADING = VRFW.commands.IS_LOADING_LAYER, VIS = VRFW.commands.SET_LAYER_VISIBLE,
      IS_VIS = VRFW.commands.IS_LAYER_VISIBLE, POS = VRFW.commands.SET_LAYER_LOCAL_POS, MESH = VRFW.commands.SET_MESH_VISIBLE, TRACE = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, TEXT_VIS = VRFW.commands.SET_MENU_TEXT_VISIBLE,
      NODE_VIS = 2158717427},
    L_STATUS = Crc("soccer11_05_formation_status_base"),
    LAYER = Crc("vrfw_pp_dots"),
    TRACES = {[0] = Crc("vrfw_pp_dots0"), Crc("vrfw_pp_dots1")},
    COPIES = 2,
    PER_COPY = 4,
    DOT_X1 = 1362, DOT_Y = 949, PITCH = 28, SIZE = 32, RETAIL = 4, BASE_X = 1358, BASE_Y = 540,
    -- the status base's parts (soccer11_05.g4pkm joints)
    OFF = Names({"_page01_off", "_page02_off", "_page03_off", "_page04_off"}),
    ON = Names({"_page01_on", "_page02_on", "_page03_on", "_page04_on"}),
    ON_RPG = Names({"_page01_on_rpg", "_page02_on_rpg"}),
    PAGE_LOCS = Names({"_pos_page01", "_pos_page02", "_pos_page03", "_pos_page04"}),
    OTHER_LOCS = Names({"_pos_page01_rpg", "_pos_page02_rpg", "_pos_equip01", "_pos_equip01_rpg", "_pos_arrow01_l",
      "_pos_arrow01_r"}),
    MESHES = {"_arrow01_l", "_arrow01_r", "_page01_off", "_page02_off", "_page03_off", "_page04_off", "_page01_on",
      "_page02_on", "_page03_on", "_page04_on", "_page01_on_rpg", "_page02_on_rpg", "_gtxt_parameters01",
      "_gtxt_parameters02", "_gtxt_teampassives01", "_gtxt_sixthsense01", "_gtxt_parameters01_rpg",
      "_gtxt_parameters02_rpg", "_cmd_slot01", "_cmd_slot02", "_cmd_slot03", "_cmd_slot01_rpg", "_cmd_slot02_rpg",
      "_cmd_slot03_rpg", "_sixth_base01"},
    TEXTS = {"_text_btn_l01", "_text_btn_r01"},
    copies = {},                 -- [layer * 16 + k] = {ready = set up}
    drawn = nil,                 -- the row state last drawn ("" = hidden)
    active = false,              -- the framework draws the row (the retail dots hidden)
    retail_dirty = true,         -- retail code may have lit its dots since they were last hidden
  }
  --- Advanced: Row helper table of the player page dots: layers, meshes and constants of the dot row.
  P.row = R
  R.MESH_IDS = {}
  for _, n in ipairs(R.MESHES) do
    R.MESH_IDS[n] = Crc(n)
  end
  R.TEXT_IDS = {}
  for _, n in ipairs(R.TEXTS) do
    R.TEXT_IDS[n] = Crc(n)
  end

  -- the four retail pages in retail order, nothing else shown
  local function RetailOrder(o)
    if #o ~= R.RETAIL then
      return false
    end
    for i, v in ipairs(o) do
      if v ~= i - 1 then
        return false
      end
    end
    return true
  end

  local function Owned()
    return P.dots_owner ~= nil
  end

  -- The status base is up: its layer found once (VRFW.host.layer_exists), its open and shown answers kept by
  -- VRFW.host.layers until a layer or a menu changes (the row reads them every frame).
  local function StatusShown()
    local layers = VRFW.host.layers
    if not VRFW.host.layer_exists(R.L_STATUS) or not layers.open(R.L_STATUS, 0) then
      return false
    end
    return layers.shown(R.L_STATUS, 0)
  end

  -- The copies open and close with the plate (their layer group, default flags) and are hidden at every setup
  -- (VRFW.paint.hidden) until a row places and shows them: a copy opened by hand was outside the plate's close and held
  -- the closing plate for ever (docs/framework/paint.md section 5).
  VRFW.paint.hidden({ R.LAYER })

  --- Advanced: Prepares copy k of the status layer (layer, k, trace, keep), a VRFW.paint.hidden layer the plate opens; answers false while it is not open or loads, else true and whether it was just set up.
  function P.status_copy(layer, k, trace, keep)
    if not VRFW.host.layer_exists(layer) then
      return false
    end
    local key = layer * 16 + k
    local s = R.copies[key]
    if s == nil then
      s = {}
      R.copies[key] = s
    end
    if not VRFW.host.layers.open(layer, k) then
      s.ready = false
      return false
    end
    -- a copy set up stays ready until the engine opens it again (OnOpenLayer) or it closes (the open answer above)
    if s.ready then
      return true, false
    end
    if VRFW.host.menu_command(R.C.LOADING, layer) == true then
      return false
    end
    do
      s.ready = true
      keep = keep or {}
      VRFW.host.menu_command(R.C.VIS, layer, k, false)
      VRFW.host.menu_command(R.C.TRACE, R.L_STATUS, 0, trace, true)
      for _, n in ipairs(R.OTHER_LOCS) do
        VRFW.host.menu_command(R.C.NODE_VIS, layer, n, false, k)
      end
      for _, n in ipairs(R.PAGE_LOCS) do
        VRFW.host.menu_command(R.C.NODE_VIS, layer, n, true, k)
      end
      for _, n in ipairs(R.MESHES) do
        if not keep[n] then
          VRFW.host.menu_command(R.C.MESH, layer, R.MESH_IDS[n], false, k)
        end
      end
      for _, n in ipairs(R.TEXTS) do
        VRFW.host.menu_command(R.C.TEXT_VIS, layer, R.TEXT_IDS[n], keep[n] == true, k)
      end
      return true, true
    end
  end

  --- Advanced: Reads the page dot row layout; answers a table {count, x0, y, pitch, size, lit, framework, keys}, or nil when not shown.
  function P.dot_row()
    if Owned() or not StatusShown() then
      return nil
    end
    local o = P.order()
    local n = #o
    if RetailOrder(o) then
      n = R.RETAIL
    end
    if n < 1 then
      return nil
    end
    n = math.min(n, R.COPIES * R.PER_COPY)
    local cx = R.DOT_X1 + ((R.RETAIL - 1) * R.PITCH + R.SIZE) / 2
    local lit = nil
    local cur = type(GetNowPageIdx) == "function" and GetNowPageIdx() or nil
    for i, v in ipairs(o) do
      if v == cur and i <= n then
        lit = i
      end
    end
    return {count = n, x0 = cx - ((n - 1) * R.PITCH + R.SIZE) / 2, y = R.DOT_Y, pitch = R.PITCH, size = R.SIZE,
      lit = lit, framework = not RetailOrder(o), keys = R.arrows ~= false}
  end

  local function RetailDots(on)
    for i = 1, R.RETAIL do
      VRFW.host.menu_command(R.C.MESH, R.L_STATUS, R.OFF[i], on, 0)
      VRFW.host.menu_command(R.C.MESH, R.L_STATUS, R.ON[i], on, 0)
    end
    for _, m in ipairs(R.ON_RPG) do
      VRFW.host.menu_command(R.C.MESH, R.L_STATUS, m, on, 0)
    end
  end

  local function HideCopies()
    for k = 0, R.COPIES - 1 do
      if VRFW.host.layers.open(R.LAYER, k) then
        VRFW.host.menu_command(R.C.VIS, R.LAYER, k, false)
      end
    end
  end

  function R.frame()
    local row = P.dot_row()
    if row == nil or not row.framework then
      if row ~= nil and R.active then
        R.active = false
        RetailDots(true)
      end
      if R.drawn ~= "" then
        R.drawn = ""
        HideCopies()
      end
      return
    end
    -- the retail dots are hidden once when the row takes over and again only after retail code drew them
    if not R.active or R.retail_dirty then
      R.retail_dirty = false
      RetailDots(false)
    end
    R.active = true
    local state = row.count .. ":" .. tostring(row.lit) .. ":" .. row.x0
    local all = true
    for k = 0, R.COPIES - 1 do
      local first = k * R.PER_COPY + 1
      if first <= row.count then
        local ready, fresh = P.status_copy(R.LAYER, k, R.TRACES[k], {})
        if not ready then
          all = false
        elseif fresh then
          R.drawn = nil
        end
      end
    end
    if not all then
      R.drawn = nil
      return
    end
    if state == R.drawn then
      return
    end
    R.drawn = state
    for k = 0, R.COPIES - 1 do
      local first = k * R.PER_COPY + 1
      if first <= row.count then
        local dx = row.x0 + (first - 1) * R.PITCH - R.DOT_X1
        VRFW.host.menu_command(R.C.POS, R.LAYER, dx - R.BASE_X, R.BASE_Y, 0, k)
        for j = 1, R.PER_COPY do
          local slot = first + j - 1
          VRFW.host.menu_command(R.C.MESH, R.LAYER, R.OFF[j], slot <= row.count, k)
          VRFW.host.menu_command(R.C.MESH, R.LAYER, R.ON[j], slot == row.lit, k)
        end
        VRFW.host.menu_command(R.C.VIS, R.LAYER, k, true)
      elseif VRFW.host.layers.open(R.LAYER, k) then
        VRFW.host.menu_command(R.C.VIS, R.LAYER, k, false)
      end
    end
  end

  local wrapped = {}
  local function Wrap(name, make)
    local cur = _ENV[name]
    if type(cur) ~= "function" or wrapped[cur] then
      return
    end
    local w = make(cur)
    wrapped[w] = true
    _ENV[name] = VRFW.host.record_wrapper(w, cur)
  end

  -- the retail calls that light the page dots (the next PostStep hides them again)
  for _, name in ipairs({"UpdatePageInfo", "ChangePageInfo"}) do
    Wrap(name, function(orig)
      return function(...)
        R.retail_dirty = true
        return orig(...)
      end
    end)
  end

  -- frame-calls: the row reads the kept layer answers (VRFW.host.layers) and draws only when its state key or the
  -- retail dots change (the page list comes from P.order, whose page conditions are the pages' own callbacks)
  Wrap("PostStep", function(orig)
    return function(...)
      local r = table.pack(orig(...))
      pcall(R.frame)
      return table.unpack(r, 1, r.n)
    end
  end)

  -- the header's arrows / glyphs on or off (retail personal_plate_inc), for DotRow().keys
  Wrap("SetStatusBaseArrowAndTextVisible", function(orig)
    return function(a1, ...)
      R.arrows = a1 ~= false
      R.retail_dirty = true
      return orig(a1, ...)
    end
  end)

  -- a copy the engine (re)opens is set up again (hidden until then)
  Wrap("OnOpenLayer", function(orig)
    return function(a1, a2, ...)
      local r = table.pack(orig(a1, a2, ...))
      local s = type(a1) == "number" and type(a2) == "number" and R.copies[a1 * 16 + a2] or nil
      if a1 == R.L_STATUS then
        R.retail_dirty = true
      end
      if s ~= nil then
        s.ready = false
        VRFW.host.menu_command(R.C.VIS, a1, a2, false)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  Wrap("OnCloseLayer", function(orig)
    return function(a1, a2, ...)
      local r = table.pack(orig(a1, a2, ...))
      if a1 == R.L_STATUS then
        R.copies = {}
        R.drawn = nil
      end
      return table.unpack(r, 1, r.n)
    end
  end)
end
