BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}

if BasicQOL.album_pages == nil and VRFW.player_pages ~= nil and type(VRFW.player_pages.screen) == "function" then
  local A = {
    FLAG = VRFW.crc32("BasicQOL.album_plate"),
    ALBUM = VRFW.crc32("basicqol_album_menu"),
    CROSS_CALL = VRFW.commands.CROSS_CALL,
    SCREEN = "BasicQOL.album",
    -- the album shows every player of the saga, owned or not: the pages about an owned player (his team's passives, his
    -- equipment, his sixth sense item, his career) have nothing to show there
    PAGES = {"VRFW.Equipment", "VRFW.TeamPassives", "VRFW.SixthSense", "BasicQOL.Career"},
  }
  BasicQOL.album_pages = A

  -- true while the album page shows the plate
  function A.on()
    return VRFW.param.has(A.FLAG)
  end

  -- an album card has none of these pages' retail content; a page a mod draws its own content on for him stays
  VRFW.player_pages.screen(A.SCREEN, {
    active = function() return A.on() end,
    hides = A.PAGES,
    keep_content = true,
  })

  -- the plate's page ended opening, told to the album page (it shows the row from then on)
  A.PAGE = VRFW.crc32("team11_01_personal_plate")
  VRFW.host.wrap_once("OnOpenEndLayer", "BasicQOL.album_pages.up", function(previous, layer, ...)
    local r = table.pack(previous(layer, ...))
    if layer == A.PAGE and A.on() then
      VRFW.host.command(A.CROSS_CALL, A.ALBUM, "BasicQOL.album_plate_up")
    end
    return table.unpack(r, 1, r.n)
  end)

  -- whether a step lands on the first page, told to the album page
  VRFW.player_pages.on_step(function(nxt, o)
    if A.on() then
      VRFW.host.command(A.CROSS_CALL, A.ALBUM, "BasicQOL.album_plate_first_page", o[1] == nil or o[1] == nxt)
    end
  end)
end

if BasicQOL.album_learn_locks == nil and VRFW.host ~= nil and type(VRFW.host.on) == "function"
    and type(VRFW.plate_member) == "table" and type(VRFW.plate_member.MC) == "table" then
  local MC = VRFW.plate_member.MC
  local L = {
    CHARACTER_STATUS = VRFW.commands.CHARA_STATUS, -- field 0 = level
    STATUS_LEVEL = 0,
    ROWS = 6,
    SHOWN_LEVEL = 1,                    -- the rows are drawn as for a player at this level
  }
  BasicQOL.album_learn_locks = L

  -- the game's learn table of card `hdl`: {moves, levels}, asked once per plate row (`row` keeps it), or false
  function L.learnable(hdl, row)
    if row.learnable == nil then
      local found, moves, levels = VRFW.host.command(MC.LEARNABLE, hdl)
      row.learnable = found == true and type(moves) == "table" and { moves, type(levels) == "table" and levels or {} }
        or false
    end
    return row.learnable
  end

  -- the level card `hdl` learns `move` at (0 = no learn level), from the framework, else the game's learn table
  function L.need(hdl, move, row)
    local need = VRFW.host.command(MC.LEARN_LEVEL, hdl, move)
    if type(need) == "number" and need >= 0 then
      return need
    end
    local learn = L.learnable(hdl, row)
    if learn then
      local moves, levels = learn[1], learn[2]
      for i, id in pairs(moves) do
        if VRFW.ids.unsigned(id) == move then
          return tonumber(levels[i]) or 0
        end
      end
    end
    return 0
  end

  function L.locked_level(hdl, move, row)
    local album = BasicQOL.album_pages
    if album == nil or not album.on() or move == 0 then
      return 0
    end
    local need = L.need(hdl, move, row)
    return need > L.SHOWN_LEVEL and need or 0
  end

  function L.row_move(hdl, slot, row)
    local move = VRFW.ids.unsigned(VRFW.host.command(MC.GET_SKILL, hdl, slot) or 0)
    if move ~= 0 then
      return move
    end
    local learn = L.learnable(hdl, row)
    if learn and slot < #learn[1] then
      return VRFW.ids.unsigned(learn[1][slot + 1])
    end
    return 0
  end

  -- a move the shown player has not learnt yet keeps its lock and learn level on the album's plate
  VRFW.host.on("personal_plate_menu", "SetupPersonalPlateCharaSkillItem", {
    id = "BasicQOL.album_learn_locks", phase = "around", priority = 2000000,
    fn = function(nxt, hdl, slot, ...)
      if type(hdl) ~= "number" or hdl == 0 or type(slot) ~= "number" or slot < 0 or slot >= L.ROWS then
        return nxt(hdl, slot, ...)
      end
      local album = BasicQOL.album_pages
      if album == nil or not album.on() then
        return nxt(hdl, slot, ...)
      end
      local row = {}
      local move = L.row_move(hdl, slot, row)
      local need = L.locked_level(hdl, move, row)
      if need == 0 then
        return nxt(hdl, slot, ...)
      end
      local moves, levels = {}, {}
      for i = 1, L.ROWS do
        moves[i], levels[i] = 0, 0
      end
      moves[slot + 1], levels[slot + 1] = move, need
      return VRFW.host.with_commands({
        [MC.GET_SKILL] = function(command, cmd, a, b, ...)
          if a == hdl and b == slot then return 0 end
          return command(cmd, a, b, ...)
        end,
        [MC.LEARNABLE] = function(command, cmd, a, ...)
          if a == hdl then return true, moves, levels end
          return command(cmd, a, ...)
        end,
        [L.CHARACTER_STATUS] = function(command, cmd, a, b, ...)
          if a == hdl and b == L.STATUS_LEVEL then return L.SHOWN_LEVEL end
          return command(cmd, a, b, ...)
        end,
      }, nxt, hdl, slot, ...)
    end,
  })
end
