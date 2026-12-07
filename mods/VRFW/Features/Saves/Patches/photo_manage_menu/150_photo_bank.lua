-- Photo bank (docs/framework/photo-bank.md): «Gestión de fotos» turns photo pages with L3 / R3 (the key rows of
-- ../../Menus/photo_bank.toml), shows the page in its title and every photo in its counter. A turn asked here closes
-- the menu as Back does; the script that opened it does the turn and opens it again (../*/150_photo_bank_reopen.lua).
if VRFW.host ~= nil and VRFW.photo_bank == nil then
  local STEM = "photo_manage_menu"
  local K = {
    MENU = VRFW.crc32(STEM),
    LIST = VRFW.crc32("system02_01_photo_list_locator"),
    HEADER = VRFW.crc32("mainmenu90_01_header"),
    SUB_TITLE = VRFW.crc32("_text_sub_title02"),
    COUNT_LAYER = VRFW.crc32("system02_03_photo_possession_num"),
    COUNT_NODE = 3337105590,        -- the counter's number primitive of the photos (retail SetViewPhotoNum)
    MAX_NODE = 1608605964,          -- the counter's number primitive of the most photos (retail SetViewPhotoNum)
    TITLE = 1645722955,             -- menu_text of the retail «Gestión de fotos» title (retail OnOpenLayer)
    PREV = VRFW.crc32("vrfw_photo_bank_prev"),
    NEXT = VRFW.crc32("vrfw_photo_bank_next"),
    INFO = VRFW.crc32("CMND_VRFW_PHOTO_BANK_INFO"),
    REQUEST = VRFW.crc32("CMND_VRFW_PHOTO_BANK_REQUEST"),
    PRIM_INDEX = VRFW.commands.PRIM_INDEX,
    PRIM_VALUE = VRFW.commands.PRIM_VALUE,
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    CLOSE = VRFW.commands.CLOSE_MENU_OBJECT,
    SOUND = VRFW.commands.SND_PLAY_SE,
    SE_DECIDE = VRFW.name_ids.sy0000,
    SE_REFUSED = VRFW.name_ids.sy0003,
  }
  local B = {}
  VRFW.photo_bank = B
  local log = VRFW.logger.new("VRFW photo bank")
  -- the guide mode of the retail SetButtonGuide (0 = the photo list)
  local guide_mode = 0

  --- VRFW.photo_bank.info(): active, page, pages, total photos, the most photos. Call only from OnInit, Step or another callback.
  function B.info()
    local active, page, pages, total, most = VRFW.host.command(K.INFO)
    return active == true, page, pages, total, most
  end

  -- The counter shows every photo of the bank and the bank's size.
  local function show_count()
    local active, _, _, total, most = B.info()
    if not active then return end
    for node, value in pairs({ [K.COUNT_NODE] = total, [K.MAX_NODE] = most }) do
      local prim = VRFW.host.menu_command(K.PRIM_INDEX, K.COUNT_LAYER, 0, node)
      VRFW.host.menu_command(K.PRIM_VALUE, K.COUNT_LAYER, 0, prim, value)
    end
  end

  -- The title names the page shown.
  local function show_page(layer, inst)
    local active, page, pages = B.info()
    if not active then return end
    local title = VRFW.text_fold.fill_template(VRFW.host.text("vrfw_photo_bank_title"), VRFW.host.text(K.TITLE), page, pages)
    VRFW.host.menu_command(K.SET_TEXT, layer, K.SUB_TITLE, title, inst)
  end

  -- Asks the turn by `step`; accepted, the menu closes as Back does, else the player is told why.
  local function ask(step)
    local code, detail = VRFW.host.command(K.REQUEST, step)
    if code == 0 then
      VRFW.host.command(K.SOUND, K.SE_DECIDE)
      OnBack(K.LIST)
      VRFW.host.command(K.CLOSE, K.MENU)
      return
    end
    log("turn by", step, "refused:", tostring(code), tostring(detail))
    VRFW.host.command(K.SOUND, K.SE_REFUSED)
    VRFW.question.notice(VRFW.text_fold.fill_template(VRFW.host.text("vrfw_photo_bank_refused_" .. tostring(code)), detail))
  end

  VRFW.host.on(STEM, "OnFunction", { id = "VRFW.photo_bank.turn", phase = "around", fn = function(nxt, a1, ...)
    if a1 == K.PREV then return ask(-1) end
    if a1 == K.NEXT then return ask(1) end
    return nxt(a1, ...)
  end })
  VRFW.host.on(STEM, "SetViewPhotoNum", { id = "VRFW.photo_bank.count", phase = "after", fn = show_count })
  VRFW.host.on(STEM, "OnOpenLayer", { id = "VRFW.photo_bank.page", phase = "after", fn = function(_, layer, inst)
    if layer == K.HEADER then show_page(layer, inst) end
  end })
  VRFW.host.on(STEM, "SetButtonGuide", { id = "VRFW.photo_bank.guide_mode", phase = "before", fn = function(mode)
    guide_mode = mode
  end })

  if VRFW.footer_prompts ~= nil then
    local function on_list()
      return guide_mode == 0 and (B.info())
    end
    for _, p in ipairs({ { "prev", "CMD_FUNC5", 900 }, { "next", "CMD_FUNC6", 901 } }) do
      VRFW.footer_prompts.add({
        name = "VRFW.PhotoBank." .. p[1],
        menu = STEM,
        text = VRFW.crc32("vrfw_photo_bank_" .. p[1]),
        icon = VRFW.crc32("vrfw_photo_bank_glyph_" .. p[1]),
        command = VRFW.name_ids[p[2]],
        order = p[3],
        when = on_list,
      })
    end
    VRFW.footer_prompts.attach(STEM, "SetButtonGuide")
  end
end
