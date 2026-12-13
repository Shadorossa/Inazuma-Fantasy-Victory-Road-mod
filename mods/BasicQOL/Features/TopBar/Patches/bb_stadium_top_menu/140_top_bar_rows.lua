-- BasicQOL top bar step `bb_row.<row id>` (Features/TopBar/top_bar.toml, the Battle Bay group): the Battle Bay hub opens that
-- row of its own list, as if the player picked it.
BasicQOL = BasicQOL or {}
if BasicQOL.bb_rows == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local B = {
    -- The step names the entries declare: bb_row.<the row's menu id>.
    STEP = "bb_row.",
    LISTS = { crc32("mainmenu90_11_list_item_middle"), crc32("mainmenu90_12_list_item_small") },
    CURSOR = crc32("cursor"),
    MOVE_SOUND = crc32("sy0000"),
    -- () -> true while the hub must not take a press (the retail busy check CMND_REGIST_FINISH_PEAV).
    GAME_BUSY = VRFW.commands.REGIST_FINISH_PEAV,
    -- The row is looked for once the hub ended opening (OnOpenEndLayer); the most it waits for its list is
    -- options.toml [config.top_bar] hub_wait_seconds, real seconds from OnInit (logged on give-up).
    row = nil, opened = false, wait = nil, co = nil,
  }
  BasicQOL.bb_rows = B
  local log = VRFW.logger.new("BasicQOL bb_rows")

  -- The hub's rows as its own table lists them.
  local function rows()
    local out = {}
    for _, layer in ipairs(B.LISTS) do
      local n = GetNumUsedButtons(layer) or 0
      for i = 0, n - 1 do
        local info = GetLitItemInfo(layer, i)
        if info ~= nil and type(info.menuObjectName) == "number" and info.menuObjectName ~= 0 then
          out[#out + 1] = { layer = layer, idx = i, id = info.menuObjectName }
        end
      end
    end
    return out
  end

  -- The row the shortcut in flight asks for, or nil.
  local function wanted()
    for _, r in ipairs(rows()) do
      if VRFW.top_bar.step(B.STEP .. string.format("%.0f", VRFW.ids.unsigned(r.id))) then
        return r.id
      end
    end
    return nil
  end

  -- True while the hub cannot take a press: a fade runs or the game is busy.
  local function busy()
    return VRFW.host.command(C.BRIGHT_IS_CLOSED) == true or VRFW.host.command(C.BRIGHT_IS_FADE) == true
      or VRFW.host.command(B.GAME_BUSY) == true
  end

  -- Opens the asked row once the hub's list holds it and has the focus.
  local function step()
    if B.co ~= nil then
      local ok, err = coroutine.resume(B.co)
      if not ok then
        log("error", tostring(err))
      end
      if not ok or coroutine.status(B.co) == "dead" then
        B.co = nil
      end
      return
    end
    if B.row == nil then
      return
    end
    if B.wait:over() then
      log("give up: the list was not ready within", B.wait.seconds, "s for row", B.row)
      B.row = nil
      return
    end
    if not B.opened then
      return
    end
    local target = nil
    for _, r in ipairs(rows()) do
      if r.id == B.row then
        target = r
      end
    end
    if target == nil then
      log("row not in the hub's list", B.row)
      B.row = nil
      return
    end
    if VRFW.host.menu_command(C.IS_CTRL_FOCUS_ACTIVE, target.layer) ~= true or busy() then
      return
    end
    B.row = nil
    local n = GetNumUsedButtons(target.layer) or 0
    log("open row", target.idx, "of", target.layer, "id", target.id)
    VRFW.host.menu_command(C.FOCUS_SET, target.layer, target.idx, true)
    VRFW.host.menu_command(C.SET_CURSOR_LOCATOR, target.layer, B.CURSOR, target.idx, n)
    SelectListItem(target.layer)
    VRFW.host.command(C.SND_PLAY_SE, B.MOVE_SOUND)
    B.co = coroutine.create(function()
      OnDecideFocus(target.layer, target.idx)
    end)
    step()
  end

  VRFW.host.wrap("OnInit", function(init)
    return function(...)
      local r = table.pack(init(...))
      B.row, B.opened, B.wait, B.co = wanted(), false, nil, nil
      if B.row ~= nil then
        B.wait = VRFW.key_repeat.wait_seconds(VRFW.host.config("BasicQOL", "top_bar.hub_wait_seconds", "number"))
        B.wait:start()
        log("top bar step: row", B.row)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.bb_rows.OnInit" })

  -- The hub ended opening: the asked row may be looked for from the next Step.
  VRFW.host.wrap("OnOpenEndLayer", function(open_end)
    return function(...)
      local r = table.pack(open_end(...))
      B.opened = true
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.bb_rows.OnOpenEndLayer" })

  -- frame-calls: works only while a top bar step waits for a row (B.row, at most hub_wait_seconds; no game call before
  -- the hub ended opening) or opens it (B.co)
  VRFW.host.wrap("Step", function(original)
    return function(...)
      local r = table.pack(original(...))
      local ok, err = pcall(step)
      if not ok then
        log("error", tostring(err))
        B.row, B.co = nil, nil
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.bb_rows.Step" })
end
