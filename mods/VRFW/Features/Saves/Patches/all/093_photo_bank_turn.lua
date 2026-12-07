-- lua_patch.scope: lazy
-- Photo bank (docs/framework/photo-bank.md): a script that opens «Gestión de fotos» does the page turn asked in it once
-- it closed, then opens it again (../*/150_photo_bank_reopen.lua).
if VRFW.photo_bank_turn == nil then
  local T = {
    MENU = VRFW.crc32("photo_manage_menu"),
    TURN = VRFW.crc32("CMND_VRFW_PHOTO_BANK_TURN"),
    REOPEN = 1,     -- the turn ran (or failed and was logged): open the menu again
    WAIT = 2,       -- the game still loads photos: ask again next frame
  }
  --- Advanced: Namespace: the page turn of the photo bank, run by the scripts that open the photo menu.
  VRFW.photo_bank_turn = T

  --- Internal: Does the turn asked in the closed photo menu; answers true when the menu opens again. Call only from a coroutine.
  function T.done()
    local answer = VRFW.host.command(T.TURN)
    while answer == T.WAIT do
      coroutine.yield()
      answer = VRFW.host.command(T.TURN)
    end
    return answer == T.REOPEN
  end

  --- VRFW.photo_bank_turn.reopen(stem, point): wraps the function `point` of `stem` that opens a menu and waits for it
  --- (its first argument the menu): after the photo menu closed for a page turn, the turn is done and the menu opened
  --- again the same way. Safe at load.
  function T.reopen(stem, point)
    return VRFW.host.on(stem, point, { id = "VRFW.photo_bank.reopen", phase = "around", fn = function(nxt, menu, ...)
      local results = table.pack(nxt(menu, ...))
      while menu == T.MENU and T.done() do
        results = table.pack(nxt(menu, ...))
      end
      return table.unpack(results, 1, results.n)
    end })
  end
end
