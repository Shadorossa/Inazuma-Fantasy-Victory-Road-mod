-- BasicQOL's combo partner picker on VictoryRoadDeluxe's skill board (victoryroaddeluxe_skill_board_menu), which takes
-- the place of the retail ability board while that mod is on. The board offers extension points (its parts/host.lua):
-- VictoryRoadDeluxe's Techniques/SkillBoard/combo_partners_board.toml (if_mod = "BasicQOL") declares this file's X action and move detail
-- entry on them and adds the picker's layers and the performer faces to the screen. The picker, its save blob and its texts are this
-- mod's; the shared picker is basicqol_cp_core.lua, which graft.toml includes below.
--   X on a move row whose move needs partners: the partner list over the board, then the confirm popup with the
--   performer cards (basicqol_cp_gw.lua) and CMND_BASICQOL_COMBO_SET.
--   The move detail: one face per performer right of the learn level tab (the player, the move's fixed partners, the
--   chosen ones, «?» for a free slot the match picks at random).
-- Definitions and handler registrations only at chunk load: the framework is read when a handler or the action runs.
do
@CORE@

  BasicQOL.combo_partners.SKILL_BOARD = {
    STEM = "victoryroaddeluxe_skill_board_menu",
    OWNER = "BasicQOL.combo_partners_skill_board",
    -- The board's help line under the rows.
    HELP_LINE = @crc:mainmenu90_05_content_guide_line01@,
    HELP_TEXT = @crc:_text_guide01@,
    -- The picker draws over the move panel (657, 658) and the performer faces.
    PRIO = {BG = 700, LIST = 701, ITEM = 702},
    FACES = {
      LAYER = @crc:basicqol_cp_face@,
      -- The faces' size on screen, the space between two faces and the gap after the learn level tab.
      SIZE = 60, SPACE = 8, GAP = 12,
      -- The object's face (Interface/Menus/combo_partners.toml): 96 units wide, its centre 40 units above the layer origin.
      FACE_WIDTH = 96, FACE_CENTRE_Y = 40,
      -- Over the move detail windows (656-658), under the picker.
      PRIORITY = 690,
      -- The dark rounded square behind each face: the plate row's teambuff_base01 of soccer11_20.g4tx.
      PLATE_TEXTURE = 4021797290,
      PLATE_SPRITE = @crc:teambuff_base01@,
      PLATE_SLOT = @crc:icon_cmd_type_base01@,
      PLATE_MESH = @crc:_icon_cmd_type_base01@,
      -- The list row parts the object keeps from the technique list row and never shows.
      ROW_MESHES = {@crc:_list_base_xs01_on@, @crc:_list_base_xs01_off@, @crc:_list_base_xs01_ol@, @crc:_list_base_xs01_ok@,
        @crc:_icon_check01@, @crc:_icon_have01@, @crc:_icon_cmd_type_dmy01@, @crc:_icon_sixth_dmy01@},
      ROW_LOCATORS = {@crc:_pos_equip01@, @crc:_pos_have01@},
      ROW_NUMBERS = {@crc:num_equip01@, @crc:num_have01@},
      ROW_TEXTS = {@crc:_text_list01_on@, @crc:_text_list01_off@},
    },
  }
  -- The performers the move detail wants (nil = none), the board's helpers, the face instances set up so far and the
  -- last drawn line written to the log.
  BasicQOL.combo_partners.board_faces = {want = nil, screen = nil, ready = {}, logged = nil}

  -- The picker's screen table (basicqol_cp_core.lua's open) for the board's X action context `ctx`.
  function BasicQOL.combo_partners.skill_board_screen(ctx)
    local P = BasicQOL.combo_partners
    local B = P.SKILL_BOARD
    local board = ctx.screen
    local function cursor_visible(visible)
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, board.cursor_layer(), 0, visible)
    end
    return {
      player = P.U32(ctx.chara),
      backdrop = true,
      members = function()
        return P.dock_members(ctx.dock_number, ctx.dock_type, ctx.formation)
      end,
      begin = function()
        P.board_faces_hide()
        VRFW.menu_input.set(board.menu(), false)
        cursor_visible(false)
      end,
      finish = function()
        cursor_visible(true)
        VRFW.menu_input.set(board.menu(), true)
        board.refresh()
      end,
      help = function(text)
        VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, B.HELP_LINE, B.HELP_TEXT, text, 0)
      end,
      guide_menu = P.parent_menu,
    }
  end

  --- The board's X action (VictoryRoadDeluxe.skill_board.x_action): available on a move row whose move needs partners;
  --- "press" runs the picker as the board's action coroutine.
  function BasicQOL.combo_partners.skill_board_action(phase, ctx)
    local P = BasicQOL.combo_partners
    if type(ctx) ~= "table" then
      return nil
    end
    if phase == "available" then
      return type(ctx.row) == "number" and ctx.row >= 1 and (ctx.move or 0) ~= 0 and P.combo_info(ctx.move) ~= nil
    elseif phase == "guide" then
      return true
    elseif phase ~= "press" then
      return nil
    end
    local skill = P.U32(ctx.move)
    local info = P.combo_info(skill)
    if info == nil then
      ctx.screen.sound("REFUSED")
      return nil
    end
    P.open(P.skill_board_screen(ctx), skill, info)
    return nil
  end

  -- The performer face instances the screen made (the add_layer count of combo_partners_board.toml); 0 before.
  local function face_count()
    local n = VRFW.host.menu_command(@crc:CMND_GET_CREATE_LAYER_NUM@, BasicQOL.combo_partners.SKILL_BOARD.FACES.LAYER)
    return type(n) == "number" and n or 0
  end

  -- Whether every face instance has been set up by the screen.
  local function faces_ready()
    local F = BasicQOL.combo_partners.SKILL_BOARD.FACES
    if face_count() == 0 then
      return false
    end
    for i = 0, face_count() - 1 do
      if not BasicQOL.combo_partners.board_faces.ready[i] then
        return false
      end
    end
    return true
  end

  --- Hides the performer faces (the wanted performers stay for the next draw).
  function BasicQOL.combo_partners.board_faces_hide()
    local F = BasicQOL.combo_partners.SKILL_BOARD.FACES
    for i = 0, face_count() - 1 do
      if BasicQOL.combo_partners.board_faces.ready[i] then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, F.LAYER, i, false)
      end
    end
  end

  -- Face instance `i` as a bare face in its dark frame: the list row parts of the object hidden.
  local function face_fill(i, e)
    local P = BasicQOL.combo_partners
    local F, R = P.SKILL_BOARD.FACES, P.R
    local L = F.LAYER
    for _, mesh in ipairs(F.ROW_MESHES) do
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, mesh, false, i)
    end
    for _, locator in ipairs(F.ROW_LOCATORS) do
      VRFW.host.menu_command(R.INSTANCE_MESH_VISIBLE, L, locator, false, i)
    end
    for _, number in ipairs(F.ROW_NUMBERS) do
      VRFW.host.menu_command(R.INSTANCE_NUMBER_VISIBLE, L, i, number, false)
    end
    for _, text in ipairs(F.ROW_TEXTS) do
      VRFW.host.menu_command(R.INSTANCE_TEXT_VISIBLE, L, text, false, i)
    end
    P.face(L, i, e, R.FACE, R.FACE_SLOT)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, R.FACE, true, i)
    VRFW.host.menu_command(R.SET_SPRITE, L, F.PLATE_TEXTURE, F.PLATE_SPRITE, F.PLATE_SLOT, 0, i)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, F.PLATE_MESH, true, i)
  end

  --- Draws the wanted performers right of the move detail's learn level tab, once every instance is set up.
  function BasicQOL.combo_partners.board_faces_draw()
    local P = BasicQOL.combo_partners
    local S, F = P.board_faces, P.SKILL_BOARD.FACES
    if S.want == nil or S.screen == nil or not faces_ready() then
      return
    end
    local x0, y0, after_tab = S.screen.level_tab_end()
    if type(x0) ~= "number" or type(y0) ~= "number" then
      P.board_faces_hide()
      return
    end
    local scale = F.SIZE / F.FACE_WIDTH
    local drawn = {}
    for i = 0, face_count() - 1 do
      local e = S.want[i + 1]
      if e ~= nil then
        local x = x0 + F.GAP + F.SIZE / 2 + i * (F.SIZE + F.SPACE)
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, F.LAYER, x, y0 - F.FACE_CENTRE_Y * scale, 0, i)
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, F.LAYER, scale, scale, 1, i)
        face_fill(i, e)
        drawn[#drawn + 1] = string.format("%08X", P.U32(e.hdl or 0))
      end
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, F.LAYER, i, e ~= nil)
    end
    local line = table.concat(drawn, " ") .. (after_tab and " after the level tab" or " after the AI use tag")
    if line ~= S.logged then
      S.logged = line
      P.log("board faces", line)
    end
  end

  -- The performers of `move` for the board's player: the player, the move's fixed partners in the squad, the chosen
  -- partners (0 = the match's random pick).
  local function board_performers(board, player, move, info)
    local P = BasicQOL.combo_partners
    local squad = {}
    for _, m in ipairs(P.dock_members(board.dock()) or {}) do
      local chara = VRFW.host.command(P.CHARA_INFO, m.hdl, 1)
      squad[#squad + 1] = {hdl = m.hdl, chara = P.U32(chara)}
    end
    return P.performers(player, squad, P.get(player, move), info)
  end

  --- The move detail now shows `move` (0 = hidden): the faces follow it.
  function BasicQOL.combo_partners.board_faces_for(board, move)
    local P = BasicQOL.combo_partners
    local S = P.board_faces
    S.screen = board
    local info = (move ~= 0 and not P.picking) and P.combo_info(move) or nil
    local player = P.U32(board.chara())
    if info == nil or player == 0 then
      S.want = nil
      P.board_faces_hide()
      return
    end
    S.want = board_performers(board, player, P.U32(move), info)
    P.board_faces_draw()
  end

  local B = BasicQOL.combo_partners.SKILL_BOARD

  -- The picker's layers and the faces start hidden; a face instance is drawn only once the screen has set it up.
  VRFW.host.on(B.STEM, "OnSetupLayer", {id = B.OWNER .. ".setup", phase = "after", fn = function(_, layer, instance)
    local P = BasicQOL.combo_partners
    if P.ours(layer) then
      P.setup_layer(layer, instance, B.PRIO)
    elseif layer == B.FACES.LAYER and type(instance) == "number" then
      VRFW.host.menu_command(@crc:CMND_SET_DRAW_PRIORITY@, layer, instance, B.FACES.PRIORITY, true)
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, false)
      P.face_forget(layer, instance)
      P.board_faces.ready[instance] = true
      P.board_faces_draw()
    end
  end})

  -- The picker's layers open hidden while no picker runs.
  VRFW.host.on(B.STEM, "OnOpenLayer", {id = B.OWNER .. ".open", phase = "after", fn = function(_, layer, instance)
    local P = BasicQOL.combo_partners
    if P.ours(layer) and not P.picking then
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, false)
    end
  end})

  -- Each opening of the screen starts with no faces wanted.
  VRFW.host.on(B.STEM, "OnInit", {id = B.OWNER .. ".faces_reset", phase = "before", fn = function()
    BasicQOL.combo_partners.board_faces.want = nil
  end})

  --- The board's move detail entry (declared beside the X action): the board tells which move its move detail shows
  --- (ctx.move, 0 while it is hidden) and its helpers (ctx.screen); the performer faces follow it.
  function BasicQOL.combo_partners.skill_board_move_detail(phase, ctx)
    if phase == "move_detail" and type(ctx) == "table" and type(ctx.screen) == "table" then
      BasicQOL.combo_partners.board_faces_for(ctx.screen, ctx.move or 0)
    end
  end
end
