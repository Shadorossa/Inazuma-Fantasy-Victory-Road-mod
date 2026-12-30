-- BasicQOL title info card (title_info_card.toml): the «X Información» pill's word goes (its plate is now the key
-- square beside the card), and a mouse click on that square opens what X opens. The «Roadmap» card left of it is a
-- card of VRFW.title_cards (docs/framework/title-card.md): a click on it or Select opens the same screen showing the
-- roadmap (VRFW.news_list, the side list of Features/Roadmap/roadmap.toml); while the roadmap is closed
-- (roadmap_opens = false) the card is drawn disabled. Left of it, the advent calendar's button (title_advent_card.toml).
BasicQOL = BasicQOL or {}
if BasicQOL.info_card == nil then
  local C = VRFW.commands
  local I = {
    PILL = VRFW.crc32("title02_06_information_banner"),
    WORD = VRFW.crc32("_text_info01"),
    -- The game's X on the title (title cfg CMD_FUNC4 rows -> CMD_FUNCTION 0x29791883): its OnFunction opens the
    -- information.
    INFO = 695801987,
  }
  BasicQOL.info_card = I
  local log = VRFW.logger.new("BasicQOL info_card")

  local function config(name, kind)
    return VRFW.host.config("BasicQOL", "title_info_card." .. name, kind)
  end

  VRFW.host.on("title_menu_2", "OnOpenLayer", {
    id = "BasicQOL.info_card.word",
    phase = "after",
    fn = function(_, layer, index)
      if layer == I.PILL then
        VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, I.PILL, I.WORD, " ", index or 0)   -- a blank: the retail never sets an empty text
      end
    end,
  })

  VRFW.title_cards.anchor("center")   -- title_info_card.toml: the cards' group is centred across the screen
  VRFW.title_cards.zone({
    layer = I.PILL,
    place = function()
      local half = config("key_half", "number")
      return config("key_x", "number"), config("key_y", "number"), half, half
    end,
    press = function(nxt, ...)
      log("click on the key square: the information opens")
      return nxt(I.INFO, ...)
    end,
  })

  VRFW.title_cards.add({
    id = "BasicQOL.advent",
    layer = "basicqol_title_advent_card",
    small = true,
    atlas = "#/menu/55_information/info01/basicqol_title_info_card/basicqol_title_advent_card.g4tx",
    picture = "basicqol_title_advent_card_picture",
    word = "basicqol_title_advent_word",
    word_atlas = "#/menu/55_information/info01/basicqol_title_info_card/<LG>/basicqol_title_advent_word.g4tx",
    key = "CMD_FUNCL1",
    key_side = "left",
    press = "basicqol_title_advent_key",
    -- The calendar ends on a black screen and does not save the day's prize: «Información», which opens it in the game,
    -- fades back in and saves as it closes.
    open = function()
      VRFW.title_row.open_menu(VRFW.crc32("advent_calendar_menu"), function() VRFW.reset.save(false) end, true)
    end,
  })

  VRFW.title_cards.add({
    id = "BasicQOL.roadmap",
    layer = "basicqol_title_roadmap_card",
    atlas = "#/menu/55_information/info01/basicqol_title_info_card/basicqol_title_roadmap_card.g4tx",
    picture = "basicqol_title_roadmap_card_picture",
    word = "basicqol_title_roadmap_word",
    word_atlas = "#/menu/55_information/info01/basicqol_title_info_card/<LG>/basicqol_title_roadmap_word.g4tx",
    badge = "basicqol_title_roadmap_card_badge",
    icon = "basicqol_title_roadmap_card_icon",
    key = "CMD_FUNC2",
    key_side = "left",
    press = "basicqol_title_roadmap_key",
    opens = function()
      return config("roadmap_opens", "boolean")
    end,
    -- «Información» on the roadmap: the game's X with the roadmap's side list on
    open = function(nxt, ...)
      VRFW.news_list.open(config("roadmap_list", "string"), config("roadmap_title", "string"))
      return nxt(I.INFO, ...)
    end,
  })

  -- The roadmap's flag is save data: off after every game the title loads (only «Información» opened from the card
  -- turns it on, and its close turns it off).
  VRFW.flag_watch.watch(function()
    return { [config("roadmap_list", "string")] = false }
  end)
end
