-- Internal: mod_options (VRFW): option hook "title_opening".
-- Nothing runs at chunk load but the handler registration (every engine call is inside it).
--
-- The title plays an opening on three paths (retail title_main, docs/framework/opening.md §6):
--   LogoStart (cold boot) and SwitchCaseTitleInputWait (idle attract loop) ask the global GetPlayOpeningEventId
--   (the idle one stores the answer in the main-chunk local n24, which SwitchCaseTitleWaitFade then plays);
--   TitleStart replays n24 when command 3758215895 answers true, WITHOUT asking: n24 starts as OP1 at chunk load,
--   so that path played OP1 whatever the row said.
-- Both ways go through the one choice below: GetPlayOpeningEventId answers it, and TitleStart writes it into n24
-- (the host's local: the retail upvalue, or a patch's promoted copy when a graft redefines the title functions)
-- before its body runs. With «as the game» nothing is written and the retail pick stays.
-- The profile maps n24 once, as upvalue 4 of SwitchCaseTitleWaitFade: TitleStart, InputWait and WaitFade all capture
-- that one main-chunk local, so the write through WaitFade's closure is the value TitleStart reads. A graft that
-- promotes n24 (VictoryRoadDeluxe inarogue) shares one copy among its redefined functions; the host finds it by the
-- upvalue name (loader.log host note «local n24: served from a patch's promoted copy»).

VRFW.title_opening = VRFW.title_opening or {}
--- Internal: command id of the title opening option hook.
VRFW.title_opening.COMMAND = VRFW.commands.VRFW_OPTION_HOOK
--- Internal: command id that reads movie info.
VRFW.title_opening.INFO = VRFW.commands.GET_MOVIE_INFO
--- Internal: command id that reads the language code.
VRFW.title_opening.LANG = VRFW.commands.GET_LANGUAGE_CODE
--- Internal: the title_main host local that holds the opening the title replays (retail main-chunk local, profile lua.toml).
VRFW.title_opening.LOCAL = "n24"

-- Internal: One line in loader.log per opening decision and per title movie (a few per title: never per frame).
function VRFW.title_opening.log(...)
  VRFW.title_opening.logger = VRFW.title_opening.logger or VRFW.logger.new("title_opening")
  VRFW.title_opening.logger(...)
end

-- Internal: The movie id chosen by the option row, or nil (no row / "as the game" / unknown movie). `path` names the
-- title path that asks (log only).
function VRFW.title_opening.choice(path)
  local lang = VRFW.host.command(VRFW.title_opening.LANG)
  if type(lang) ~= "number" then
    lang = nil
  end
  local v, key = VRFW.host.command(VRFW.title_opening.COMMAND, "title_opening", lang)
  if type(v) ~= "number" or v == 0 then
    VRFW.title_opening.log(path .. ": row", tostring(key), "answers", tostring(v), "(language", tostring(lang) .. "): the game's own pick")
    return nil
  end
  local info = VRFW.host.command(VRFW.title_opening.INFO, v)
  if info == false or info == nil then
    VRFW.title_opening.log(path .. ": row", tostring(key), "answers", v, "but CMND_GET_MOVIE_INFO has no movie for it: the game's own pick")
    return nil
  end
  VRFW.title_opening.log(path .. ": row", tostring(key), "answers", v, "(language", tostring(lang) .. "): played")
  return v
end

-- Internal: TitleStart replays the host local n24 without asking GetPlayOpeningEventId: the chosen opening goes into it
-- first (once per title start).
function VRFW.title_opening.at_title_start()
  local v = VRFW.title_opening.choice("TitleStart")
  if v == nil then
    return
  end
  local L = VRFW.host.locals("title_main")
  if L == nil then
    VRFW.title_opening.log("TitleStart: no title_main host locals: the title keeps its own opening")
    return
  end
  local name = VRFW.title_opening.LOCAL
  local before = L[name]
  if type(before) ~= "number" then
    VRFW.title_opening.log("TitleStart: host local", name, "not served (" .. tostring(before) .. "): the title keeps its own opening")
    return
  end
  L[name] = v
  local after = L[name]
  if after ~= v then
    VRFW.title_opening.log("TitleStart: host local", name, "read back", tostring(after), "after writing", v, "(was", tostring(before) .. "): not written")
    return
  end
  VRFW.title_opening.log("TitleStart: the title's opening", before, "->", v)
end

if VRFW.host ~= nil then
  VRFW.host.on("title_main", "GetPlayOpeningEventId", {
    id = "mod_options.title_opening", phase = "around",
    fn = function(nxt, ...)
      local v = VRFW.title_opening.choice("GetPlayOpeningEventId")
      if v ~= nil then
        return v
      end
      local id = nxt(...)
      VRFW.title_opening.log("GetPlayOpeningEventId: the game's own pick", tostring(id))
      return id
    end,
  })
  VRFW.host.on("title_main", "TitleStart", {
    id = "mod_options.title_opening_start", phase = "before",
    fn = function()
      VRFW.title_opening.at_title_start()
    end,
  })
  -- The movie each title path plays: proves in loader.log which id reached the player.
  VRFW.host.on("title_main", "PlayTitleMovie", {
    id = "mod_options.title_opening_trace", phase = "before",
    fn = function(id)
      VRFW.title_opening.log("PlayTitleMovie", tostring(id))
    end,
  })
end
