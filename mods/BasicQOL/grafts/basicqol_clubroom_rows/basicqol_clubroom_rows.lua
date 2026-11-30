@UPV@
do
  local ROWS = {
    {ID = "club_stats", KIND = 4, LABEL = @crc:BasicQOL.ClubStats.Row@, LINE = @crc:BasicQOL.ClubStats.RowHelp@,
      ICON = {@crc:icon_list_s07_on@, @crc:icon_list_s07_off@}, PAGE = "club_stats"},
    {ID = "album", KIND = 5, LABEL = @crc:BasicQOL.Album.Row@, LINE = @crc:BasicQOL.Album.RowHelp@,
      ICON = {@crc:icon_list_s05_on@, @crc:icon_list_s05_off@}, PAGE = "album"},
  }
  local C = {
    OWNERS = {"OnInit", "SetupListItemButton", "SetupListItemText", "SetupTextureListItem", "GetListButtonLayerIndex",
      "OnDecideFocus", "OnChangeFocus", "OnEnter", "OnSetupLayer"},
    LIST = @crc:mainmenu90_12_list_item_small@,
    FIRST_LABEL = 1172051184,
    FIRST_LINE = 1752451890,
    FIRST_ICON = @crc:icon_list_s03_on@,             -- `t5[1][1]: icon_list_s03_on`
    SOUND = @crc:CMND_SND_PLAY_SE@, SY_ERROR = @crc:sy0003@,
    MOD = "BasicQOL", ORDER_KEY = "clubroom_rows.order",
    found = nil, logged = false,
  }
  -- The menu's order rule. Its rows are read from options.toml [config.clubroom_rows] at the first list setup (no engine
  -- call at load); the rule is registered now, so the framework puts the list back in the retail order before every
  -- OnInit (retail OnInit marks a row by its retail position).
  local ORDER = {id = "BasicQOL.clubroom_rows_order", rows = {}, loaded = false}
  local BY_KIND = {}
  for _, r in ipairs(ROWS) do
    BY_KIND[r.KIND] = r
  end

  -- The retail row kinds list holds the gallery, archive and achievement kinds; the help kind 0 may be hidden by a list rule.
  local function IsKinds(v)
    if v[0] ~= nil or #v < 3 or #v > 16 then
      return false
    end
    local seen = {}
    for _, k in ipairs(v) do
      if type(k) ~= "number" or k % 1 ~= 0 or k < 0 or k > 127 or seen[k] then
        return false
      end
      seen[k] = true
    end
    return seen[1] == true and seen[2] == true and seen[3] == true
  end

  -- Returns the four lists.
  local function Lists()
    if C.found == nil then
      local f = {}
      f.kinds = upvalue_find(C.OWNERS, IsKinds)
      f.labels = upvalue_find(C.OWNERS, function(v) return v[1] == C.FIRST_LABEL end)
      f.lines = upvalue_find(C.OWNERS, function(v) return v[1] == C.FIRST_LINE end)
      f.icons = upvalue_find(C.OWNERS, function(v)
        return type(v[1]) == "table" and v[1][1] == C.FIRST_ICON
      end)
      if f.kinds == nil or f.labels == nil or f.lines == nil or f.icons == nil then
        return nil
      end
      C.found = f
    end
    return C.found
  end

  local function Log(...)
    C.logger = C.logger or VRFW.logger.new("BasicQOL clubroom rows")
    C.logger(...)
  end

  local function Register(Rows)
    Rows.order(Rows.PLAY_GUIDE, ORDER)
  end
  if VRFW.list_rows ~= nil then
    Register(VRFW.list_rows)
  else
    local queue = rawget(VRFW, "list_rows_queue") or {}
    rawset(VRFW, "list_rows_queue", queue)
    queue[#queue + 1] = Register
  end

  -- The row kind of an order name: a retail row by its VRFW.list_rows.PLAY_GUIDE_ROW name (lower case), a graft row by ID.
  local function KindOf(name)
    if type(name) ~= "string" then
      return nil
    end
    for _, r in ipairs(ROWS) do
      if r.ID == name then
        return r.KIND
      end
    end
    local retail = VRFW.list_rows ~= nil and VRFW.list_rows.PLAY_GUIDE_ROW or {}
    return retail[name:upper()]
  end

  -- Fills the order rule's rows from the config once; a missing order or an unknown name is logged and skipped.
  local function LoadOrder()
    if ORDER.loaded then
      return
    end
    ORDER.loaded = true
    local names = {VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, C.MOD, C.ORDER_KEY)}
    if type(names[1]) ~= "string" then
      Log("options.toml [config.clubroom_rows] order missing: retail order, the graft's rows after it")
      return
    end
    for _, name in ipairs(names) do
      local kind = KindOf(name)
      if kind == nil then
        Log("options.toml [config.clubroom_rows] order: unknown row", tostring(name))
      else
        ORDER.rows[#ORDER.rows + 1] = kind
      end
    end
  end

  -- Puts the kinds in the order of the menu's order rule (VRFW.list_rows), written into the retail list in place.
  local function Arrange(kinds)
    local Rows = VRFW.list_rows
    if Rows == nil then
      return
    end
    local rows = Rows.apply(Rows.PLAY_GUIDE, kinds, {menu = Rows.PLAY_GUIDE})
    for i = #kinds, #rows + 1, -1 do
      kinds[i] = nil
    end
    for i, kind in ipairs(rows) do
      kinds[i] = kind
    end
  end

  local function Add()
    local f = Lists()
    if f == nil then
      return false
    end
    for _, r in ipairs(ROWS) do
      local k = r.KIND
      f.labels[k + 1], f.lines[k + 1], f.icons[k + 1] = r.LABEL, r.LINE, r.ICON
      local present = false
      for _, v in ipairs(f.kinds) do
        present = present or v == k
      end
      if not present then
        f.kinds[#f.kinds + 1] = k
      end
    end
    LoadOrder()
    Arrange(f.kinds)
    return true
  end

  -- the two rows join the list when the list layer is set up
  VRFW.host.wrap("OnSetupLayer", function(setup)
    return function(a1, a2, ...)
      if a1 == C.LIST and a2 == 0 then
        local ok = Add()
        if not C.logged then
          C.logged = true
          Log(ok and string.format("added (%d rows)", #C.found.kinds) or "row lists not found (no VRFW.debug?): no row")
        end
      end
      return setup(a1, a2, ...)
    end
  end, { id = "BasicQOL.clubroom_rows_setup" })

  -- a row of this graft opens its page instead of the retail action
  VRFW.host.wrap("OnDecideFocus", function(decide)
    return function(a1, a2, ...)
      local f = C.found
      local r = a1 == C.LIST and f ~= nil and type(a2) == "number" and BY_KIND[f.kinds[a2 + 1]] or nil
      if r ~= nil then
        local P = type(BasicQOL) == "table" and BasicQOL[r.PAGE] or nil
        if type(P) == "table" and type(P.open) == "function" then
          local ok, err = pcall(P.open)
          if not ok then
            Log(r.PAGE .. " open failed", tostring(err))
          end
        else
          VRFW.host.command(C.SOUND, C.SY_ERROR)
        end
        return
      end
      return decide(a1, a2, ...)
    end
  end, { id = "BasicQOL.clubroom_rows_decide" })
end
