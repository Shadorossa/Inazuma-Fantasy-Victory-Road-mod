-- Free-match settings (Ajustes): the game's «Dificultad» row stays in its place and offers the mod's rival levels
-- (difficulty_levels.lua, scope "free"). When the game reads the difficulty of the match it starts
-- (GetSelectDifficultyIdx), it gets the level's own AI index (game_index) and the next match plays the level on the row
-- «Rival difficulty».
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_difficulty_free = {
  OPTIONS = @crc:vs01_21_room_setting_button@ --[[the match settings list: row 0 difficulty, 1 stadium, 2 BGM, 3 commentator]],
  ROW = 0,
  TEXT_ON = @crc:_text_list01_on@,
  TEXT_OFF = @crc:_text_list01_off@,
  CALLBACK = "CallbackCloseCondSelectDifficultySubWin", -- the retail callback of the row's level window
  opener = nil,
}

-- The text of the chosen level written on the row (both text layers).
function VictoryRoadDeluxe.battle_bay_difficulty_free_row_text()
  local F = VictoryRoadDeluxe.battle_bay_difficulty_free
  local text = VictoryRoadDeluxe.battle_bay_difficulty_text("free")
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, F.OPTIONS, F.TEXT_ON, text, F.ROW)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, F.OPTIONS, F.TEXT_OFF, text, F.ROW)
end

-- The game's window opener: the level window of the «Dificultad» row gets the mod's levels (any other window is the
-- game's). Installed once per menu VM, at OnInit.
function VictoryRoadDeluxe.battle_bay_difficulty_free_wrap_opener()
  local F = VictoryRoadDeluxe.battle_bay_difficulty_free
  if type(MENU_DEF) ~= "table" or type(MENU_DEF.OpenSubWindow) ~= "function" then
    VictoryRoadDeluxe.battle_bay_difficulty_log("no MENU_DEF.OpenSubWindow: the difficulty window keeps the game's levels")
    return
  end
  if MENU_DEF.OpenSubWindow == F.opener then
    return
  end
  local previous = MENU_DEF.OpenSubWindow
  F.opener = function(callback, focus_callback, count, texts, size, title, grey, focus, b1, b2, kind, x0, icons, check, ...)
    if callback == F.CALLBACK then
      local ok, n, ids, code, at, checked = pcall(VictoryRoadDeluxe.battle_bay_difficulty_window, "free")
      if ok then
        count, texts, size, focus, check = n, ids, code, at, checked
      else
        VictoryRoadDeluxe.battle_bay_difficulty_log("difficulty window: the game's levels (" .. tostring(n) .. ")")
      end
    end
    return previous(callback, focus_callback, count, texts, size, title, grey, focus, b1, b2, kind, x0, icons, check, ...)
  end
  MENU_DEF.OpenSubWindow = F.opener
end

do
  -- The menu opens: the level window's opener is wrapped; a level asked for an earlier free match that never started
  -- is taken back first (the game asks the difficulty again when it starts one).
  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_free", "OnInit", { around = function(init, ...)
    pcall(VictoryRoadDeluxe.battle_bay_difficulty_play, false)
    local r = table.pack(init(...))
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_difficulty_free_wrap_opener)
    if not ok then
      VictoryRoadDeluxe.battle_bay_difficulty_log("difficulty window error", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end })

  -- The «Dificultad» row shows the chosen level's name; the other rows are the game's.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_free", "UpdateMenuTextSoccerGameOptionListItem", { around = function(update, row, ...)
    if row == VictoryRoadDeluxe.battle_bay_difficulty_free.ROW then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_difficulty_free_row_text)
      if ok then
        return
      end
      VictoryRoadDeluxe.battle_bay_difficulty_log("difficulty row: the game's text (" .. tostring(err) .. ")")
    end
    return update(row, ...)
  end })

  -- A level picked in the window is kept for the save slot; the game's own handling (the check mark, the close) runs.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_free", "CallbackCloseCondSelectDifficultySubWin", { around = function(callback, index, ...)
    if type(index) == "number" and index >= 0 then
      VictoryRoadDeluxe.battle_bay_difficulty_keep(index, "free")
    end
    return callback(index, ...)
  end })

  -- The game reads the difficulty of the free match it starts: the level's AI index, and the level on the row «Rival
  -- difficulty» for that match.
  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_free", "GetSelectDifficultyIdx", { around = function(getter, ...)
    local ok, L = pcall(VictoryRoadDeluxe.battle_bay_difficulty_levels, "free")
    if not ok or L.game < 0 then
      VictoryRoadDeluxe.battle_bay_difficulty_log("match difficulty: the game's (" .. tostring(ok and "no game index" or L) .. ")")
      return getter(...)
    end
    VictoryRoadDeluxe.battle_bay_difficulty_play(L.names[L.index + 1])
    return L.game
  end })
end
