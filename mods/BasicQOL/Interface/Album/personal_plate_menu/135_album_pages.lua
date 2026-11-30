BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}

if BasicQOL.album_pages == nil and VRFW.player_pages ~= nil and type(VRFW.player_pages.show_when) == "function" then
  local A = {
    FLAG = VRFW.crc32("BasicQOL.album_plate"),
    ALBUM = VRFW.crc32("basicqol_album_menu"),
    CROSS_CALL = VRFW.commands.CROSS_CALL,
    -- the team passives page follows the passive layout of the card's roster place (an album card is in no team:
    -- VRFW.player_pages' for_card, passive-config.md section 2c), not this list
    PAGES = {"VRFW.SixthSense", "BasicQOL.Career"},
  }
  BasicQOL.album_pages = A

  -- false while the album page shows the plate
  function A.shown()
    return not VRFW.param.has(A.FLAG)
  end

  BasicQOL.album_keep_pages = BasicQOL.album_keep_pages or {}

  function A.kept(name)
    local keep = BasicQOL.album_keep_pages[name]
    if type(keep) ~= "function" then
      return false
    end
    local ok, v = pcall(keep)
    return ok and v == true
  end

  for _, name in ipairs(A.PAGES) do
    VRFW.player_pages.show_when(name, function()
      return A.shown() or A.kept(name)
    end)
  end

  -- whether a step lands on the first page, told to the album page
  VRFW.player_pages.on_step(function(nxt, o)
    if not A.shown() then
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

  -- the level card `hdl` learns `move` at (0 = no learn level), from the framework, else the game's learn table
  function L.need(hdl, move)
    local need = VRFW.host.command(MC.LEARN_LEVEL, hdl, move)
    if type(need) == "number" and need >= 0 then
      return need
    end
    local found, moves, levels = VRFW.host.command(MC.LEARNABLE, hdl)
    if found == true and type(moves) == "table" and type(levels) == "table" then
      for i, id in pairs(moves) do
        if VRFW.ids.unsigned(id) == move then
          return tonumber(levels[i]) or 0
        end
      end
    end
    return 0
  end

  function L.locked_level(hdl, move)
    local album = BasicQOL.album_pages
    if album == nil or album.shown() or move == 0 then
      return 0
    end
    local need = L.need(hdl, move)
    return need > L.SHOWN_LEVEL and need or 0
  end

  function L.row_move(hdl, slot)
    local move = VRFW.ids.unsigned(VRFW.host.command(MC.GET_SKILL, hdl, slot) or 0)
    if move ~= 0 then
      return move
    end
    local found, moves = VRFW.host.command(MC.LEARNABLE, hdl)
    if found == true and type(moves) == "table" and slot < #moves then
      return VRFW.ids.unsigned(moves[slot + 1])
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
      if album == nil or album.shown() then
        return nxt(hdl, slot, ...)
      end
      local move = L.row_move(hdl, slot)
      local need = L.locked_level(hdl, move)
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
