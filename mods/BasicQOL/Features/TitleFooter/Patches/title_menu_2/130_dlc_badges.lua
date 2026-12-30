-- BasicQOL title footer: the two big DLC logos join the game's four DLC badges as badges five and six (art
-- dlc_badges.image.toml, places title_footer.toml); the hover balloon shows the logo over the middle of the row, with no tail. The whole row takes
-- its places when its locator is set up too (the game asks for them only at each badge's setup).
BasicQOL = BasicQOL or {}
if BasicQOL.dlc_badges == nil then
  local B = {
    -- The new badges, left to right: their sprite and the big logo their balloon shows.
    BADGES = {
      { sprite = VRFW.crc32("basicqol_dlc_badge_glory"), logo = VRFW.crc32("logo_dlc_700") },
      { sprite = VRFW.crc32("basicqol_dlc_badge_kickoff"), logo = VRFW.crc32("logo_dlc_600") },
    },
    -- The locator joints of the new badges (title_footer.toml) and of the game's last badge.
    JOINTS = { "_atc_logo_icon05", "_atc_logo_icon06" },
    LAST_GAME_JOINT = "_atc_logo_icon04",
    -- The badges' layer and the locator layer that places them.
    ROW = VRFW.crc32("title02_23_dlc_logo_simple"),
    LOCATOR = VRFW.crc32("title02_20_dlc_buy_btn_atc_locator"),
    icons = {},               -- the title's badge rows ({textureName, locatorName}), the game's and the new ones
    -- A balloon tail mesh that does not exist: no tail is drawn.
    NO_TAIL = VRFW.crc32("basicqol_dlc_badge_no_tail"),
  }
  BasicQOL.dlc_badges = B
  local log = VRFW.logger.new("BasicQOL dlc_badges")

  -- The locator row name the build gives a joint: the joint's name when the game's rows use joint names, else without
  -- its leading «_» (VRFW menu attach_slots).
  local function joint_names(icons)
    local last = icons[#icons]
    return last ~= nil and last.locatorName == VRFW.crc32(B.LAST_GAME_JOINT)
  end

  local function locator_name(joint, keep_underscore)
    return VRFW.crc32(keep_underscore and joint or joint:sub(2))
  end

  local function logo_row(banners, logo)
    for _, row in ipairs(banners) do
      if row.textureName == logo then
        return row
      end
    end
    return nil
  end

  VRFW.host.on("title_menu_2", "@edit", {
    id = "BasicQOL.dlc_badges",
    fn = function(L)
      local banners, icons, tails, pictures = L.t17, L.t18, L.t19, L.t20
      if type(banners) ~= "table" or type(icons) ~= "table" or type(tails) ~= "table" or type(pictures) ~= "table" then
        log("title DLC tables not found: the two DLC badges stay empty")
        return
      end
      local added, keep_underscore = 0, joint_names(icons)
      for n, badge in ipairs(B.BADGES) do
        local logo = logo_row(banners, badge.logo)
        if logo == nil then
          log("big DLC logo", n, "not in the title's banner list: its badge stays empty")
        else
          table.insert(icons, { textureName = badge.sprite, locatorName = locator_name(B.JOINTS[n], keep_underscore) })
          table.insert(pictures, { textureName = logo.textureName, texturePath = logo.texturePath })
          added = added + 1
        end
      end
      -- The game's four tails are drawn for a row of four badges: in the middle of six they point at the wrong ones.
      for n = 1, #icons do
        tails[n] = B.NO_TAIL
      end
      B.icons = icons
      log(added, "DLC badge(s) added,", #icons, "badges in the row")
    end,
  })

  -- The game turns a badge's place on from the badge's own setup; a locator that is not loaded yet drops the command, and
  -- the badge then stays at the screen's top left corner. The locator's setup turns every place on again.
  VRFW.paint.every("BasicQOL.dlc_badges.places", function(layer, inst)
    if layer ~= B.LOCATOR then
      return
    end
    for _, row in ipairs(B.icons) do
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, inst, row.locatorName, true)
    end
    if VRFW.paint.ready(B.ROW, 0) then
      log("the badges were set up before their locator: their places are turned on at its setup")
    end
  end)
end
