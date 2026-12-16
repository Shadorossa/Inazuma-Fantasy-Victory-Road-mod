-- BasicQOL's combo partner picker on VictoryRoadDeluxe's skill board (victoryroaddeluxe_skill_board_menu), which takes
-- the place of the retail ability board while that mod is on. The board offers extension points (its parts/host.lua):
-- Features/ComboPartners/skill_board_action.toml (if_mod = "VictoryRoadDeluxe") declares this file's X action and move detail
-- entry on them; skill_board_layers.toml adds the picker's layers and the partner row to the screen. The picker, its save blob and its texts are this
-- mod's; the shared picker is basicqol_cp_core.lua, which graft.toml includes below.
--   X on a move row whose move needs partners: the partner list over the board, then the confirm popup with the
--   performer cards (basicqol_cp_gw.lua) and CMND_BASICQOL_COMBO_SET.
--   The move detail: the partner row under the move window's «IA activada» tag, one face per partner (the
--   chosen ones, a fixed partner of the move in the squad for a slot with no choice); nothing for a solo move or while
--   every slot is left to the match's random pick. Layout: partner_row_layout.toml. A partner who shouts the move (his
--   voice bank has its call-out: BasicQOL.shout_badge, the microphone of the move rows) gets that microphone in his
--   face's top-right corner, worked out once per move detail change, never per frame.
-- Definitions and handler registrations only at chunk load: the framework is read when a handler or the action runs.
do
@CORE@

  BasicQOL.combo_partners.SKILL_BOARD = {
    STEM = "victoryroaddeluxe_skill_board_menu",
    OWNER = "BasicQOL.combo_partners_skill_board",
    -- The board's help line under the rows.
    HELP_LINE = @crc:mainmenu90_05_content_guide_line01@,
    HELP_TEXT = @crc:_text_guide01@,
    -- The picker draws over the move panel (657, 658) and the partner row.
    PRIO = {BG = 700, BACK = 701, LIST = 702, ITEM = 703},
    FACES = {
      LAYER = @crc:basicqol_cp_face@,
      -- Where the row goes under the tag and the object's frame (partner_row_layout.toml).
      ROW = @PARTNER_ROW@,
      -- The dark rounded square behind each face: the plate row's teambuff_base01 of soccer11_20.g4tx.
      PLATE_TEXTURE = VRFW.crc32("#/menu/00_soccer/soccer11/soccer11_20/soccer11_20.g4tx"),
      PLATE_SPRITE = @crc:teambuff_base01@,
      PLATE_SLOT = @crc:icon_cmd_type_base01@,
      PLATE_MESH = @crc:_icon_cmd_type_base01@,
      -- The list row parts the object keeps from the technique list row and never shows.
      ROW_MESHES = {@crc:_list_base_xs01_on@, @crc:_list_base_xs01_off@, @crc:_list_base_xs01_ol@, @crc:_list_base_xs01_ok@,
        @crc:_icon_check01@, @crc:_icon_have01@, @crc:_icon_cmd_type_dmy01@},
      -- The shout microphone: the row's unused «sixth» icon quad, moved to the frame's top-right corner by the
      -- object's layout (combo_partners.toml).
      VOICE_MESH = @crc:_icon_sixth_dmy01@,
      VOICE_SLOT = @crc:icon_sixth_dmy01@,
      ROW_LOCATORS = {@crc:_pos_equip01@, @crc:_pos_have01@},
      ROW_NUMBERS = {@crc:num_equip01@, @crc:num_have01@},
      ROW_TEXTS = {@crc:_text_list01_on@, @crc:_text_list01_off@},
    },
  }
  -- The partners the move detail wants (nil = none), the screen's helpers, the face instances set up so far and the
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

  -- The partner row face instances the screen made (the add_layer count of combo_partners_board.toml); 0 before.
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

  --- Hides the partner row (the wanted partners stay for the next draw).
  function BasicQOL.combo_partners.board_faces_hide()
    local F = BasicQOL.combo_partners.SKILL_BOARD.FACES
    for i = 0, face_count() - 1 do
      if BasicQOL.combo_partners.board_faces.ready[i] then
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, F.LAYER, i, false)
      end
    end
  end

  -- Face instance `i` as partner `e`: his face in its dark frame, the list row parts of the object hidden.
  local function face_fill(i, e)
    local P = BasicQOL.combo_partners
    local F, R = P.SKILL_BOARD.FACES, P.R
    local L = F.LAYER
    for _, mesh in ipairs(F.ROW_MESHES) do
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, mesh, false, i)
    end
    for _, locator in ipairs(F.ROW_LOCATORS) do
      VRFW.host.menu_command(R.NODE_VISIBLE, L, locator, false, i)
    end
    for _, number in ipairs(F.ROW_NUMBERS) do
      VRFW.host.menu_command(R.PRIM_VISIBLE, L, i, number, false)
    end
    for _, text in ipairs(F.ROW_TEXTS) do
      VRFW.host.menu_command(R.TEXT_VISIBLE, L, text, false, i)
    end
    P.face(L, i, e, R.FACE, R.FACE_SLOT)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, R.FACE, true, i)
    VRFW.host.menu_command(R.SET_SPRITE, L, F.PLATE_TEXTURE, F.PLATE_SPRITE, F.PLATE_SLOT, 0, i)
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, F.PLATE_MESH, true, i)
    if e.voice ~= nil then
      VRFW.host.menu_command(R.SET_SPRITE, L, VRFW.move_badges.ICON_TEX, e.voice, F.VOICE_SLOT, 0, i)
    end
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, F.VOICE_MESH, e.voice ~= nil, i)
  end

  --- Draws the wanted partners in a row under the move window's «IA activada» tag (the screen's ai_tag_place), once
  --- every face instance is set up; hides the row while the tag is hidden.
  function BasicQOL.combo_partners.board_faces_draw()
    local P = BasicQOL.combo_partners
    local S, F = P.board_faces, P.SKILL_BOARD.FACES
    if S.want == nil or S.screen == nil or not faces_ready() then
      return
    end
    local tag_x, tag_y = S.screen.ai_tag_place()
    if type(tag_x) ~= "number" or type(tag_y) ~= "number" then
      P.board_faces_hide()
      return
    end
    local row, object = F.ROW, F.ROW.object
    local scale = row.frame / object.frame_side
    local drawn = {}
    for i = 0, face_count() - 1 do
      local e = S.want[i + 1]
      if e ~= nil then
        local x = tag_x + row.left + i * row.pitch - object.frame_left * scale
        local y = tag_y - row.below_tag - object.frame_top * scale
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, F.LAYER, x, y, 0, i)
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, F.LAYER, scale, scale, 1, i)
        face_fill(i, e)
        drawn[#drawn + 1] = string.format("%08X", P.U32(e.hdl)) .. (e.voice ~= nil and "+shout" or "")
      end
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, F.LAYER, i, e ~= nil)
    end
    local line = table.concat(drawn, " ") .. string.format(" under the AI tag at %.0f, %.0f", tag_x, tag_y)
    if line ~= S.logged then
      S.logged = line
      P.log("partner row", line)
    end
  end

  -- The partners of `move` who play it with the board's player: each slot's chosen partner, else the move's fixed
  -- partner of that slot when he is in the squad; a slot left to the match's random pick shows nobody.
  local function board_partners(board, player, move, info)
    local P = BasicQOL.combo_partners
    local squad = {}
    for _, m in ipairs(P.dock_members(board.dock()) or {}) do
      local chara = VRFW.host.command(VRFW.commands.CHARA_STATUS, m.hdl, 1)
      squad[#squad + 1] = {hdl = m.hdl, chara = P.U32(chara)}
    end
    local partners = {}
    for k, e in ipairs(P.performers(player, squad, P.get(player, move), info)) do
      if k > 1 and P.U32(e.hdl) ~= 0 then
        partners[#partners + 1] = e
      end
    end
    return partners
  end

  --- The move detail now shows `move` (0 = hidden) on `board` (a screen that answers chara, dock and ai_tag_place):
  --- the partner row follows it, and shows nothing for a solo move or a move with no partner set.
  function BasicQOL.combo_partners.board_faces_for(board, move)
    local P = BasicQOL.combo_partners
    local S = P.board_faces
    S.screen = board
    local info = (move ~= 0 and not P.picking) and P.combo_info(move) or nil
    local player = P.U32(board.chara())
    local partners = (info ~= nil and player ~= 0) and board_partners(board, player, P.U32(move), info) or {}
    if #partners == 0 then
      S.want = nil
      P.board_faces_hide()
      return
    end
    -- The shout microphone of each partner (BasicQOL.shout_badge, graft basicqol_shout_badges in this VM's soccer_common).
    local shout = BasicQOL.shout_badge
    for _, e in ipairs(partners) do
      e.voice = shout.has(P.U32(move), e.hdl) and shout.sprite or nil
    end
    S.want = partners
    P.board_faces_draw()
  end

  local B = BasicQOL.combo_partners.SKILL_BOARD

  -- The picker's layers and the faces start hidden; a face instance is drawn only once the screen has set it up.
  VRFW.host.on(B.STEM, "OnSetupLayer", {id = B.OWNER .. ".setup", phase = "after", fn = function(_, layer, instance)
    local P = BasicQOL.combo_partners
    if P.ours(layer) then
      P.setup_layer(layer, instance, B.PRIO)
    elseif layer == B.FACES.LAYER and type(instance) == "number" then
      VRFW.host.menu_command(@crc:CMND_SET_DRAW_PRIORITY@, layer, instance, B.FACES.ROW.priority, true)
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
  --- (ctx.move, 0 while it is hidden) and its helpers (ctx.screen); the partner row follows it.
  function BasicQOL.combo_partners.skill_board_move_detail(phase, ctx)
    if phase == "move_detail" and type(ctx) == "table" and type(ctx.screen) == "table" then
      BasicQOL.combo_partners.board_faces_for(ctx.screen, ctx.move or 0)
    end
  end
end
