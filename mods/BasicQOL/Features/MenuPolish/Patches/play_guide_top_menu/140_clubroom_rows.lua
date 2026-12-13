-- BasicQOL rows «Estadísticas del club» and «Álbum de jugadores» of «Caseta del club»: VRFW.list_rows Add rules on the
-- Caseta's row list (docs/framework/list-rows.md §3.3) and the list's order rule from options.toml
-- [config.clubroom_rows] order. Each row opens its page (BasicQOL.club_stats / BasicQOL.album, open()).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.clubroom_rows == nil then
  local crc32 = VRFW.crc32
  local Rows = VRFW.list_rows
  local CR = {
    -- row: the new row kind (above the retail kinds); page: the BasicQOL table whose open() the row runs.
    ROWS = {
      { name = "club_stats", row = 4, page = "club_stats", text = crc32("BasicQOL.ClubStats.Row"),
        help = crc32("BasicQOL.ClubStats.RowHelp"), icon = { crc32("icon_list_s07_on"), crc32("icon_list_s07_off") } },
      { name = "album", row = 5, page = "album", text = crc32("BasicQOL.Album.Row"),
        help = crc32("BasicQOL.Album.RowHelp"), icon = { crc32("icon_list_s05_on"), crc32("icon_list_s05_off") } },
    },
    SOUND = VRFW.commands.SND_PLAY_SE,
    SY_ERROR = crc32("sy0003"),
    order = nil,
  }
  BasicQOL.clubroom_rows = CR

  local function Log(...)
    CR.logger = CR.logger or VRFW.logger.new("BasicQOL clubroom rows")
    CR.logger(...)
  end

  -- Opens the row's page; a page that is not loaded answers the error sound.
  local function Open(spec)
    local page = type(BasicQOL[spec.page]) == "table" and BasicQOL[spec.page] or nil
    if page == nil or type(page.open) ~= "function" then
      VRFW.host.command(CR.SOUND, CR.SY_ERROR)
      return
    end
    local ok, err = pcall(page.open)
    if not ok then
      Log(spec.page .. " open failed", tostring(err))
    end
  end

  -- The row kind of an order name: a retail row by its VRFW.list_rows.PLAY_GUIDE_ROW name (lower case), a BasicQOL row
  -- by its name.
  local function KindOf(name)
    for _, spec in ipairs(CR.ROWS) do
      if spec.name == name then
        return spec.row
      end
    end
    return Rows.PLAY_GUIDE_ROW[name:upper()]
  end

  -- The order rule's rows, read from the config at the first setup (no engine call while the chunk loads); an unknown
  -- name is logged and skipped.
  local function Order()
    if CR.order == nil then
      CR.order = {}
      for _, name in ipairs({ VRFW.host.config("BasicQOL", "clubroom_rows.order", "string") }) do
        local kind = type(name) == "string" and KindOf(name) or nil
        if kind == nil then
          Log("options.toml [config.clubroom_rows] order: unknown row", tostring(name))
        else
          CR.order[#CR.order + 1] = kind
        end
      end
    end
    return CR.order
  end

  for _, spec in ipairs(CR.ROWS) do
    Rows.add(Rows.PLAY_GUIDE, { id = "BasicQOL.clubroom_rows." .. spec.name, row = spec.row, text = spec.text,
      help = spec.help, icon = spec.icon, run = function() Open(spec) end })
  end
  Rows.order(Rows.PLAY_GUIDE, { id = "BasicQOL.clubroom_rows_order", rows = Order })
end
