-- Avatar attribute screen («Atributos de avatar»): Select (the key row of ../../menus.toml, the guide entry of
-- ../chara_edit_menu/400_avatar_file_prompt.lua) writes the avatar being edited to a player file (.vrpl, VRFW.share kind
-- "player") and tells the player where it went (docs/mods/basicqol.md «Avatar file»). As the screen's own «Código de
-- avatar» does (retail OpenCharaCodeWindow), the editor's parts are written to the saved editor entry first and the game
-- makes the avatar code from it; the script command writes the file from the game's records. The OnFunction handler
-- runs through the framework host of this script (profile [[host]] chara_edit_recipe_menu.Host).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.avatar_file == nil then
  local STEM = "chara_edit_recipe_menu"
  local NAME = "basicqol_avatar_file_export"
  local K = {
    FUNCTION = VRFW.crc32(NAME),                                  -- OnFunction of the Select row
    MENU = VRFW.crc32(STEM),
    EXPORT = VRFW.crc32("CMND_BASICQOL_AVATAR_FILE_EXPORT"),
    UPDATE_PARTS = VRFW.commands.UPDATE_CHARA_EDIT_PARTS_PARAM,   -- menu (mode id): the editor's parts into the saved entry
    PARTS_DONE = VRFW.commands.CHARA_EDIT_PARTS_DONE,             -- menu () -> true once that write is done
    MAKE_CODE = VRFW.commands.CHARA_EDIT_CODE,                    -- menu (mode id) -> ok, the avatar code text
    SOUND = VRFW.commands.SND_PLAY_SE,
    SE_DECIDE = VRFW.name_ids.sy0000,
    SE_REFUSED = VRFW.name_ids.sy0003,
  }
  local F = {}
  BasicQOL.avatar_file = F
  local log = VRFW.logger.new("BasicQOL avatar file")

  -- The text of row `key` with {1} filled with `value`.
  local function text(key, value)
    return VRFW.text_fold.fill_template(VRFW.host.text("basicqol_avatar_file_" .. key), value)
  end

  -- The avatar being edited and the editor's mode id (the retail editor helpers of this script); nil when there is none.
  local function edited()
    local editor = rawget(_ENV, "CHARA_EDIT_MENU")
    if type(editor) ~= "table" then return nil end
    local handle = editor.GetTempEditCharaStHdl()
    local mode = editor.GetCharaEditModeId(handle)
    if type(handle) ~= "number" or handle == 0 or type(mode) ~= "number" or mode == 0 then return nil end
    return handle, mode
  end

  -- The avatar code of the saved editor entry of `mode`, after the editor's parts are written to it; nil and the reason
  -- when refused. The write gets options.toml [config.avatar_file] parts_write_seconds of real time (asked once a frame
  -- while it runs, as the retail code window does).
  local function avatar_code(mode)
    local seconds = VRFW.host.config("BasicQOL", "avatar_file.parts_write_seconds", "number")
    local wait = VRFW.key_repeat.wait_seconds(seconds)
    VRFW.host.menu_command(K.UPDATE_PARTS, mode)
    wait:start()
    while VRFW.host.menu_command(K.PARTS_DONE) ~= true do
      if wait:over() then
        return nil, "the editor did not write its parts within " .. tostring(seconds) .. " s"
      end
      coroutine.yield()
    end
    local ok, code = VRFW.host.menu_command(K.MAKE_CODE, mode)
    if ok ~= true or type(code) ~= "string" then
      return nil, "the game made no avatar code"
    end
    return code
  end

  -- Logs why the export did not happen, plays the refusal sound and shows the failure notice; answers false.
  local function refuse(...)
    log("export refused:", ...)
    VRFW.host.command(K.SOUND, K.SE_REFUSED)
    VRFW.question.notice(text("export_fail"))
    return false
  end

  --- Writes the avatar being edited to a player file and tells the player where it went; true when written.
  function F.export()
    local handle, mode = edited()
    if handle == nil then
      return refuse("no avatar in the editor")
    end
    local code, why = avatar_code(mode)
    if code == nil then
      return refuse(why, tostring(handle), tostring(mode))
    end
    VRFW.host.command(K.SOUND, K.SE_DECIDE)
    local ok, file, _, folder = VRFW.host.command(K.EXPORT, handle, mode, code)
    if ok ~= true then
      return refuse(tostring(file))
    end
    VRFW.question.notice(text("export_done", tostring(folder) .. "/" .. tostring(file)))
    return true
  end

  VRFW.host.on(STEM, "OnFunction", {id = "BasicQOL.avatar_file", phase = "around", fn = function(nxt, a1, ...)
    if a1 ~= K.FUNCTION then return nxt(a1, ...) end
    local ok, err = pcall(VRFW.menu_input.while_off, K.MENU, F.export)
    if not ok then refuse("error:", tostring(err)) end
  end})
end
