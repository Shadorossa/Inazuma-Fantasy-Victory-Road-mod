-- Avatar editor: longer names and nicknames (docs/mods/basicqol.md «Longer avatar names»). The game's script opens the
-- text keyboard with its own limit (12 / 5), then checks the text against that limit and saves it. The keyboard gets the
-- configured limit, the text is cut to what the save keeps, and the check reads a text of an allowed length as in its limit.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.avatar_name == nil then
  local OWNER = "BasicQOL.avatar_name"
  local SETTINGS = VRFW.crc32("CMND_BASICQOL_AVATAR_NAME_SETTINGS")
  -- the keyboard's title texts (menu_text) of the two fields; the uniform name keeps the game's limit
  local TITLE_NAME, TITLE_NICKNAME = 2568160623, 674052813
  -- the keyboard call's arguments that hold the title and the longest text
  local TITLE_ARG, LENGTH_ARG = 4, 6
  BasicQOL.avatar_name = true

  local limits, bytes = nil, 0 -- { [title] = characters }, asked once per menu
  local open = nil -- { game, ours }: the two limits of the field the keyboard is open for

  local function limit_of(title)
    if limits == nil then
      limits = {}
      local ok, name, nickname, room = VRFW.host.command(SETTINGS)
      if ok == true and type(room) == "number" then
        limits[TITLE_NAME], limits[TITLE_NICKNAME], bytes = name, nickname, room
      end
    end
    return limits[title]
  end

  -- `text` cut to at most `room` bytes, never inside a character of UTF-8.
  local function cut(text, room)
    if #text <= room then
      return text
    end
    local last = room
    while last > 0 do
      local following = string.byte(text, last + 1)
      if following < 0x80 or following >= 0xC0 then
        break
      end
      last = last - 1
    end
    return string.sub(text, 1, last)
  end

  VRFW.host.hook_command(VRFW.commands.KEYBOARD_OPEN, function(nxt, ...)
    local args = table.pack(...)
    local ours = limit_of(args[TITLE_ARG])
    open = nil
    if ours ~= nil and type(args[LENGTH_ARG]) == "number" and ours > args[LENGTH_ARG] then
      open = { game = args[LENGTH_ARG], ours = ours }
      args[LENGTH_ARG] = ours
    end
    return nxt(table.unpack(args, 1, args.n))
  end, OWNER)

  VRFW.host.hook_command(VRFW.commands.KEYBOARD_TEXT, function(nxt, ...)
    local text = nxt(...)
    if open ~= nil and type(text) == "string" then
      return cut(text, bytes)
    end
    return text
  end, OWNER)

  VRFW.host.hook_command(VRFW.commands.TEXT_LENGTH, function(nxt, ...)
    local length = nxt(...)
    if open ~= nil and type(length) == "number" and length > open.game and length <= open.ours then
      return open.game
    end
    return length
  end, OWNER)
end
