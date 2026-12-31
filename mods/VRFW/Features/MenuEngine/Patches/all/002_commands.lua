-- lua_patch.scope: every (core framework library that the every-VM files use)

-- VRFW.crc32(text): the crc32 of a text as an unsigned 32-bit number (command, parameter and name keys). Safe at load.
-- The loader sets it, natively, before the first patch file of every VM (lua_patch hooks.rs `crc32_of_lua`): the
-- names below are hashed through it, a few hundred at every menu's load.

if VRFW.commands == nil then
  local Crc32 = VRFW.crc32

  --- VRFW.commands.NAME: the hash of command NAME, for funcLuaCommand. Safe at load.
  VRFW.commands = setmetatable({}, {
    __index = function(ids, name)
      if type(name) ~= "string" then
        return nil
      end
      local id = Crc32("CMND_" .. name)
      rawset(ids, name, id)
      return id
    end,
  })
end

if VRFW.name_ids == nil then
  local Crc32 = VRFW.crc32

  --- VRFW.name_ids.NAME: the crc32 of retail or VRFW name NAME (a layer, node, menu, sound or parameter name). Safe at load.
  VRFW.name_ids = setmetatable({}, {
    __index = function(ids, name)
      if type(name) ~= "string" then
        return nil
      end
      local id = Crc32(name)
      rawset(ids, name, id)
      return id
    end,
  })
  -- menu_text of the «Código de avatar» entry, only in the guide of the avatar attribute screen (its row's name is unknown)
  rawset(VRFW.name_ids, "AVATAR_CODE_PROMPT", 844041385)
end

if VRFW.card_prims == nil then
  --- VRFW.card_prims.NAME: the ids of retail card primitives whose names are not known (only their crc32). Safe at load.
  VRFW.card_prims = {
    --- The number primitive on the first page of the retail aura and miximax detail card (a move's power).
    PAGE1_NUMBER = 2223127589,
    --- The tension cost number of a move row and of the move detail card.
    TENSION_NUMBER = 3424269865,
    --- The power number of a move row and of a match command plate.
    POWER_NUMBER = 2467766246,
    --- The second power number of a match command plate (retail SetSkillCmdPowerNumPrim).
    POWER_NUMBER_ALT = 875648615,
  }
end

if VRFW.soccer_chara_info == nil then
  --- VRFW.soccer_chara_info.NAME: the fields of VRFW.commands.SOCCER_CHARA_INFO(handle, field). Safe at load.
  VRFW.soccer_chara_info = {
    --- The attribute of the aura a match player runs.
    AURA = 26,
  }
end

if VRFW.chara_status == nil then
  --- VRFW.chara_status.NAME: the fields of VRFW.commands.CHARA_STATUS(handle, field). Safe at load.
  VRFW.chara_status = {
    --- The card (chara param id) of a status handle.
    CARD = 4,
    --- The save's rarity number of a status handle (values of mods/VRFW/Framework/Profiles/game_rarities.toml).
    RARITY = 12,
    --- The element (chara_element) of a status handle.
    ELEMENT = 8,
  }
end

if rawget(VRFW.commands, "PARAM_HAS") == nil then
  rawset(VRFW.commands, "SOCCER_TEAM_PLAYER", 66484325)  -- (team, place, true) -> ok, handle of a match player
  rawset(VRFW.commands, "PARAM_HAS", 2947612279)
  rawset(VRFW.commands, "PARAM_GET", 3522198769)
  rawset(VRFW.commands, "PARAM_SET", 3860611758)
  rawset(VRFW.commands, "PARAM_DELETE", 3363400568)
end

-- retail commands whose CMND_ names are unknown: one name each (the Rust side: vrfw_base::signatures::lua_command)
if rawget(VRFW.commands, "CHARA_STATUS") == nil then
  rawset(VRFW.commands, "CHARA_STATUS", 1131797651)      -- (handle, field): 0 level, 5 EXP inside the level, 29 level cap
  rawset(VRFW.commands, "CHARA_ADD_EXP", 3105653211)     -- (handle, exp): the retail EXP grant, level-ups included
  rawset(VRFW.commands, "LEVEL_EXP", 2018907327)         -- menu (handle, level): the EXP from `level` to the next one
  rawset(VRFW.commands, "LAYER_VISIBLE_ALL", 2171393651) -- menu (layer, on): shows or hides every instance of a layer
  rawset(VRFW.commands, "SCENE_END_WAIT", 769636339)     -- (seconds): the wait before a scene ends; it starts the field as the Competition menu closes for a match
  rawset(VRFW.commands, "LAYER_ORDER", 2628464193)       -- menu (layer, instance, order): the layer's draw order
  rawset(VRFW.commands, "IN_STORY", 424926145)          -- () -> true in story mode (the team dock's parent is team_dock_menu, else soccer_team_dock_menu)
  rawset(VRFW.commands, "NUM_WINDOW_ITEM", 3694408893)   -- (item, 0, have, false): sent after an amount window opens, as the bag's crate count window does
  rawset(VRFW.commands, "FADE", 609722083)               -- (cover, seconds): the black screen fade, 1 covers and 0 uncovers
  rawset(VRFW.commands, "CROSS_SAVE_DOWNLOAD", 1024007323) -- (): takes the cross-save the player confirmed (retail savedata_management_menu_download)
  rawset(VRFW.commands, "WHITE_FADE", 4011714927)        -- (cover, seconds): the white screen fade
  rawset(VRFW.commands, "FADE_IN_ALL", 710521758)        -- (seconds): every fade layer and transition off (nie.exe 0xC81CE0; retail scene_archive_menu after an event)
  rawset(VRFW.commands, "EVENT_SKIP_SOUND", 155728325)   -- (): the sound of a skipped event (retail event_menu)
  rawset(VRFW.commands, "SET_SPRITE", 558735651)         -- menu (layer, atlas, sprite, mesh, 0, instance): a mesh's sprite
  rawset(VRFW.commands, "TEMP_VALUE_SET", 2565779025)    -- (key, value): sets a temporary value of the running game
  rawset(VRFW.commands, "TEMP_VALUE_GET", 3185911119)    -- (key) -> a temporary value of the running game
  rawset(VRFW.commands, "FOCUS_SET", 1778826357)         -- menu (layer, instance, on): the control focus on or off an instance
  -- 2603265800 had a second name, FOCUSED_INSTANCE (removed): FOCUS_INDEX is its one name
  rawset(VRFW.commands, "FOCUS_INDEX", 2603265800)       -- menu (layer) -> the instance that holds the control focus
  rawset(VRFW.commands, "CTRL_CHARA_HANDLE", 2947575194) -- () -> the controlled walker's character handle (nie.exe 0xC88E00; retail event_common)
  rawset(VRFW.commands, "SCN_CHARA_PLACE", 3555482294)   -- (handle, x, y, z, rot y radians, true, false): places a field character there at once (0xC8C3A0; retail rpg_battle_base)
  -- 3252599449 is also crc32("CMND_RUN_PHOTO_START_INFO"), a dictionary match: neither nie.exe nor the retail data names it
  rawset(VRFW.commands, "FOCUS_COUNT", 3252599449)       -- menu (layer, count): the instances the focus walks
  rawset(VRFW.commands, "FOCUS_MOVE", 3466097042)        -- menu (layer, instance): moves the focus to the instance
  rawset(VRFW.commands, "NODE_SIZE", 2885415772)         -- menu (layer, instance, node, width, height): a quad's size in px
  rawset(VRFW.commands, "TEXT_STYLE", 2333948100)        -- menu (layer, instance, node, style): a text node's style
  rawset(VRFW.commands, "LAYER_WIDTH", 1775716383)       -- menu (layer, instance, true, true) -> the layer's width
  rawset(VRFW.commands, "NODE_VISIBLE", 2158717427)      -- menu (layer, node, visible, instance): a node's visibility
  rawset(VRFW.commands, "NODE_POSITION", 2575768773)     -- menu (layer, instance, node, axis 0 x / 1 y, value): a node's local translation
  rawset(VRFW.commands, "PRIM_VISIBLE", 1233047821)      -- menu (layer, instance, number, visible): a number primitive's visibility
  rawset(VRFW.commands, "PRIM_INDEX", 1927054058)        -- menu (layer, instance, node name) -> the index of that number primitive
  rawset(VRFW.commands, "PRIM_VALUE", 3609943765)        -- menu (layer, instance, number index, value): a number primitive's value
  rawset(VRFW.commands, "GROUP_RESET", 541357333)        -- menu (layer, group, ...): resets a rate group
  rawset(VRFW.commands, "GROUP_RATE", 1595998683)        -- menu (layer, group, 0, rate, 0[, ...]): sets a rate group's rate
  rawset(VRFW.commands, "FACE_ICON", 552280324)         -- menu (layer, instance, face only, mesh, slot, handle, kind, key, ...): a face icon (retail SwapLayerFaceIconTexByCharaStHdl)
  rawset(VRFW.commands, "FACE_ICON_ART", 346643487)     -- menu (layer, instance, mesh, slot, chara, 0, art type, ...): an aura or Mix-Max art portrait (retail SwapLayerFaceIconTex)
  rawset(VRFW.commands, "MODEL_SLOT_RESET", 4176779611)  -- menu (layer, instance, slot or key): resets a menu model slot
  rawset(VRFW.commands, "MODEL_COMPLETE", 1583438030)    -- menu (layer, instance, slot) -> the menu model's build is complete
  rawset(VRFW.commands, "MODEL_HANDLE", 3895705890)      -- menu (layer, instance, slot) -> the menu model's handle (0: none)
  rawset(VRFW.commands, "LIST_COUNT", 2389020234)        -- menu (list layer) -> the rows the list shows
  rawset(VRFW.commands, "FRAME_SECONDS", 1549797111)     -- () -> the seconds of the last frame
  rawset(VRFW.commands, "TEAM_INFO", 2151743654)         -- (team, field) -> has, the field (2 the name, 8 the member count)
  rawset(VRFW.commands, "SKILL_NAME", 720417636)         -- (move name id, variant) -> the name's text
  rawset(VRFW.commands, "SKILL_TEXT", 4113915188)        -- (move description text id) -> the description's text
  rawset(VRFW.commands, "CROSS_CALL", 830228314)         -- (menu, global function name, ...): calls another menu script
  rawset(VRFW.commands, "TEXTURE_LOADING", 1506186496)   -- (texture crc) -> whether the texture is still loading (only VRFW.paint reads it)
  rawset(VRFW.commands, "TEXT_VISIBLE", 2735666188)      -- (layer, text node, on, instance)
  rawset(VRFW.commands, "SET_STRING_BUFFER", 2315959435) -- (index, text): a sub window item string
  rawset(VRFW.commands, "POINTER_POSITION", 558229292)   -- ([align]) -> the pointer position (y down): design px from the screen's left edge, or in the space of a layer of that align (VRFW.screen_space.pointer)
  rawset(VRFW.commands, "SCREEN_SIZE", 4207852906)       -- (what) -> 0 / 1 the screen's width / height in real px, 2 / 3 the menu design's (1920 / 1080)
  rawset(VRFW.commands, "ANALOG_VALUE", 1440697067)      -- (index) -> a stick axis, -1..1 (2 / 3: the right stick x / y, above 0 = up)
  rawset(VRFW.commands, "POINTER_MOVED", 3272825600)     -- () -> whether the pointer moved this frame
  rawset(VRFW.commands, "POINTER_MOVED_BY_MOUSE", 879171363) -- () -> the 7.02 menus' pointer test (chara_bank_menu, information_top_menu «ByMouse», kizuna_menu)
  rawset(VRFW.commands, "POINTER_ON_TOUCH", 2418128616)  -- menu (menu, layer, instance, touch joint) -> whether the pointer is on that touch box (retail stamp palette, camera options)
  rawset(VRFW.commands, "TEAM_MEMBER", 34355761)         -- (team, member, field[, index]) -> a team member's field (0 card, 6 level, 7 place, 10 a move)
  rawset(VRFW.commands, "LAYER_ROTATE", 3476640154)      -- menu (layer, x, y, z radians, instance): a layer's rotation
  rawset(VRFW.commands, "KEYBOARD_OPEN", 962493425)      -- (0, text, title text, 0, max length, 0, ...): opens the text keyboard
  rawset(VRFW.commands, "KEYBOARD_BUSY", 422535539)      -- () -> whether the text keyboard is still open
  rawset(VRFW.commands, "KEYBOARD_TEXT", 1487869455)     -- () -> the text the keyboard gave
  rawset(VRFW.commands, "KEYBOARD_FORCE_END", 3351189333) -- (text): closes an open text keyboard
  rawset(VRFW.commands, "KEYBOARD_CANCELLED", 1447363287) -- () -> whether the text keyboard was cancelled
  rawset(VRFW.commands, "TEXT_LENGTH", 1407583914)       -- (text) -> the characters of the text (retail chara_edit_parts_menu_name)
  rawset(VRFW.commands, "TEXT_ONLY_SPACES", 2431241294)  -- (text) -> whether the text is only spaces
  rawset(VRFW.commands, "FOCUSED_ROW", 1727549139)       -- (list) -> the focused row of a list
  rawset(VRFW.commands, "MAP_MARKER_INFO", 3824563253)   -- menu (marker, field) -> has, the field of a map menu town marker (1 its map id)
  rawset(VRFW.commands, "MEMBER_YELLOW_CARD", 1495839949) -- (handle) -> whether the match member holds a yellow card (retail soccer_formation_menu_inc)
  rawset(VRFW.commands, "MEMBER_SENT_OFF", 193725411)    -- (handle) -> whether the match member was sent off (red card; retail soccer_formation_menu_inc)
  rawset(VRFW.commands, "TEXT_OF_ID", 297699480)         -- (text id[, 0]) -> the text of a text id (a formation's or a tactic's name)
  rawset(VRFW.commands, "MATCH_SPECIAL_TACTIC", 2814934126) -- (match team, slot 0..3, field) -> has, the field (0 the special tactic id; retail GetSpecialTacticsId)
  rawset(VRFW.commands, "UNIFORM_ITEM", 1018497889)      -- (uniform) -> its kit item, the icon id the retail kit unit draws
  rawset(VRFW.commands, "RARITY_NEXT", 568160623)        -- (rarity) -> the rarity a rarity up reaches next (retail soccer_spirit_menu CalcExpAddResult)
end

-- retail menu model, layer and team commands whose CMND_ names are unknown
if rawget(VRFW.commands, "SET_MODEL_CHARA") == nil then
  rawset(VRFW.commands, "SET_MODEL_CHARA", 59611540)     -- menu (layer, idx, chara, slot): the character of a menu 3D model
  rawset(VRFW.commands, "PARAM_TO_CHARA", 347353059)     -- (param id) -> the chara id
  rawset(VRFW.commands, "MODEL_KIT", 3290636356)         -- menu (layer, idx, uniform, motion set, flags, slot)
  rawset(VRFW.commands, "MODEL_BELONG_KIT", 1701330357)  -- menu (layer, idx, true): a team's kit, as the team dock's view
  rawset(VRFW.commands, "MODEL_VISIBLE", 1890282463)     -- (model handle, on)
  rawset(VRFW.commands, "MODEL_LOADING", 2475005551)     -- (chara) -> true while that character's model loads
  rawset(VRFW.commands, "TEAM_SET_MEMBER", 1720957768)   -- (set, team, i, 0 handle / 1 position)
end

-- Menu commands whose CMND_ name is not known, named once here for every menu file (VRFW.commands.<NAME>).
if rawget(VRFW.commands, "SET_FOCUS") == nil then
  rawset(VRFW.commands, "SET_FOCUS", 1778826357)          -- (layer, instance, on): the control focus moves there
  rawset(VRFW.commands, "SET_PRIM_NUMBER", 3609943765)    -- (layer, instance, primitive index, value)
  rawset(VRFW.commands, "TEXT_FILL_VALUE", 910683996)     -- (text, tag, value, ...) -> the text with <tag> filled
  rawset(VRFW.commands, "SET_SUB_WINDOW_POSITION", 63483614) -- (x, y): the open sub window's position
  rawset(VRFW.commands, "TEAM_PLACE_CHECK", 1730898405)   -- (handle, set, slot, from set, type) -> accepted, code
  rawset(VRFW.commands, "TEAM_PLACE", 193693077)          -- (set, slot, from set, handle, type): the game's placement
  rawset(VRFW.commands, "TEAM_MEMBER_CHECK", 1538643580)  -- (set, team, false) -> 0 when no member is missing
  rawset(VRFW.commands, "TEAM_POSITION_MEMBER", 1721292418) -- (set, team, position) -> ok, the member index there
  rawset(VRFW.commands, "FIRST_DOCK_SET", 4017866835)     -- () -> the team set of the first team dock
  rawset(VRFW.commands, "IS_OPENING_MENU_OBJECT", 667479479) -- (menu object) -> true while it opens
  rawset(VRFW.commands, "MATERIAL_COLOR", 801406373)     -- menu (layer, instance, colour preset of the object, r, g, b)
  rawset(VRFW.commands, "BASE_PRIM_COLOR", 3648327470)   -- menu (layer, instance, prim) -> r, g, b: the colour the object gives a primitive
  rawset(VRFW.commands, "TEXT_SHADE", 2484004035)        -- menu (layer, instance, text node, shade): greys a text
  rawset(VRFW.commands, "TEXT_COLOUR", 2055142375)       -- menu (layer, instance, text node, on, VRFW.text_colour(0xRRGGBB)): a text's colour; on false = its own
  rawset(VRFW.commands, "LIST_REFRESH", 4114514990)       -- (list) -> redraws the rows on screen
end

-- VRFW.text_colour(rgb): the colour argument of VRFW.commands.TEXT_COLOUR for colour rgb (0xRRGGBB). The command reads
-- 0xRRGGBBAA with the low byte unused: retail shop_menu_basara_top sends 0x5778C700, so a bare 0xRRGGBB draws as
-- 0x00RRGG (#A83B4C showed green). Every TEXT_COLOUR sender goes through it. Safe at load.
if VRFW.text_colour == nil then
  function VRFW.text_colour(rgb)
    return (math.floor(rgb) % 0x1000000) * 0x100
  end
end

-- Retail commands whose CMND_ names are unknown and that several VRFW and mod menu files or grafts send.
if rawget(VRFW.commands, "FILL_PLAYER_CARD") == nil then
  rawset(VRFW.commands, "SET_ICON_TEXTURE", 3190452549)  -- menu (layer, instance, mesh, texture slot, crest / icon id, 0 / 1): an icon on a mesh
  rawset(VRFW.commands, "FILL_PLAYER_CARD", 2339877830)  -- menu (layer, instance, chara, true, false, position, 0, level, ...): fills a formation player card
  rawset(VRFW.commands, "FILL_PLAYER_CARD_BY_STATUS", 3837561292) -- menu (layer, instance, status handle, ...): the same card from an owned player
  rawset(VRFW.commands, "CARD_EFFECT_PLANE", 2692063727) -- menu (layer, instance, effect, plane, 0, menu): the draw plane of an effect hung on a card (2 = its own, 3 = with the windows)
  rawset(VRFW.commands, "BOARD_NODE_INFO", 4147077179)  -- menu (node index) -> the ability learning board node's fields (layer, position, move, chosen move, category, cost, can learn, learned, locked)
  rawset(VRFW.commands, "FILL_PLAYER_CARD_BY_TABLE", 2329292196)  -- menu (table): the same card from named fields
  rawset(VRFW.commands, "FILL_LEADER_CARD_BY_SOCCER_HANDLE", 1000031904) -- menu (layer, instance, soccer handle, ...): a match team's coach card
  rawset(VRFW.commands, "FILL_LEADER_CARD_OF_TEAM", 3550249130)   -- menu (layer, instance, team, big, true, ...): the team's coach card
  rawset(VRFW.commands, "BANK_RETIRE", 3955826921)       -- menu (status handle) -> ok: the bank's retire of a club player (hands out his spirit)
  rawset(VRFW.commands, "BANK_RELEASE_PICKED", 509675914) -- (status handle) -> true when the bank's quick release list has picked the card
  rawset(VRFW.commands, "SOCCER_CHARA_INFO", 3748253003)  -- (soccer chara handle, field) -> has, value: 1 status handle, 5 chara param id, 6 chara base id, 10 head position
  rawset(VRFW.commands, "CHARA_HAS_ABILITY", 2361903722) -- (status handle, ability) -> found, has
  rawset(VRFW.commands, "PIECE_INFO", 126049514)         -- (piece index, field) -> ok, ...: 6 the statusFlagIndex, 7 the unlock links
  rawset(VRFW.commands, "NODE_TRANSLATION", 1856671416)  -- menu (layer, instance, node, x, y, z): a node's translation
  rawset(VRFW.commands, "TEAM_CAN_BE_ACTIVE", 1104634465) -- (set, team) -> whether the team can play
  rawset(VRFW.commands, "MODEL_HEIGHT", 740963128)       -- (model handle) -> a built character's height in metres
  rawset(VRFW.commands, "MODEL_SET", 2464766630)         -- menu (layer, instance, model or 0): the menu model an instance shows
  rawset(VRFW.commands, "ITEM_TO_SKILL", 901208644)      -- (item or list entry) -> the move it grants
  rawset(VRFW.commands, "STAR_SIGN_INFO", 1112436817)    -- menu (what, sign): 0 -> ok, the name; 4 -> ok, the cards of one pull
  rawset(VRFW.commands, "WINDOWS_FREE_ASK", 218753920)   -- () asks the open general windows to close
  rawset(VRFW.commands, "ITEM_WINDOW", 2127769271)       -- (11, text id, item) -> the retail item window, for RUN_INFO_WIN_STACK
  rawset(VRFW.commands, "CHARA_EDIT_PARTS_DONE", 437368529) -- menu () -> true once UPDATE_CHARA_EDIT_PARTS_PARAM has written the saved editor entry (retail chara_edit_recipe_menu OpenCharaCodeWindow)
  rawset(VRFW.commands, "CHARA_EDIT_CODE", 998518131)    -- menu (edit mode id) -> ok, the avatar code text of the saved editor entry (handler 0xCD6290, docs/formats/avatar-code.md)
  rawset(VRFW.commands, "TEAM_TENSION", 3339985041)      -- (team) -> ok, the team's tension points now (retail soccer_menu_inc UpdateTeamTpRate)
end

-- Retail commands whose CMND_ names are unknown: the way to the title, the list windows and the menu models.
if rawget(VRFW.commands, "NEXT_ROOT_MENU") == nil then
  rawset(VRFW.commands, "NEXT_ROOT_MENU", 3479138216)    -- menu (menu or 0): the root menu of the next state
  rawset(VRFW.commands, "VS_MENU_STATE", 419468738)      -- (on): the next state is the title's VS menu (retail SetupNextStateVsMenu sends both)
  rawset(VRFW.commands, "VS_MENU_STATE_2", 1507811093)   -- (on): its second flag
  rawset(VRFW.commands, "CHRONICLE_TOWN_MENU", 1951539112) -- menu () -> the Chronicle's town map menu now open (0 = none)
  rawset(VRFW.commands, "MENUS_SETTLED", 3050482496)     -- menu () -> false while a menu opens or closes
  rawset(VRFW.commands, "LIST_CHECK", 628044124)         -- (row, on): the check mark of a list window's row
  rawset(VRFW.commands, "LIST_FOCUS", 3647847018)        -- (row, list locator): the focused row of a list window
  rawset(VRFW.commands, "MODEL_TURN", 1195674914)        -- menu (layer, instance, on): the right stick turns the model
  rawset(VRFW.commands, "MODEL_POSE", 2450020144)        -- menu (layer, instance, pose, body type, slot)
  rawset(VRFW.commands, "GET_NODE_TRANSLATION", 2491463760) -- menu (layer, instance, node) -> x, y: a node's translation
end

-- OnFunction keys, menu parameters and text ids of the game's menus whose names are not known (VRFW.menu_keys.<NAME>).
if VRFW.menu_keys == nil then
  --- VRFW.menu_keys.NAME: a hash of the game's menus that is no command, named once for every menu file. Safe at load.
  VRFW.menu_keys = {}
  rawset(VRFW.menu_keys, "NEXT_DOCK", 2294853123)         -- OnFunction of the team screens: L1 / R1, the next squad
  rawset(VRFW.menu_keys, "SET_ACTIVE_TEAM", 4219711668)   -- OnFunction of the team dock: the shown squad becomes active
  rawset(VRFW.menu_keys, "LINEUP_TEAM_SET", 3357163798)   -- Parameter: the lineup screen's team set.
  rawset(VRFW.menu_keys, "GUIDE_OWNER", 115099233)        -- Parameter: the menu whose button guide a child menu writes (the bank's).
  rawset(VRFW.menu_keys, "LINEUP_TEAM_TYPE", 4081600465)  -- Parameter: the team of that set (0 or 1).
  rawset(VRFW.menu_keys, "TEXT_ACCEPT", 1847312674)       -- menu_text «Accept»
  rawset(VRFW.menu_keys, "GLYPH_ENTER", 2750714971)      -- menu_text «<CMD_ENTER>»: the Accept guide glyph
  rawset(VRFW.menu_keys, "GLYPH_FUNC1", 203473330)       -- menu_text «<CMD_FUNC1>»: the CMD_FUNC1 guide glyph
  rawset(VRFW.menu_keys, "GLYPH_FUNC2", 2387151820)      -- menu_text «<CMD_FUNC2>»: the CMD_FUNC2 guide glyph
  rawset(VRFW.menu_keys, "GLYPH_FUNC3", 3794706590)      -- menu_text «<CMD_FUNC3>»: the CMD_FUNC3 guide glyph
  rawset(VRFW.menu_keys, "GLYPH_FUNC4", 2085238077)      -- menu_text «<CMD_FUNC4>»: the CMD_FUNC4 guide glyph
  rawset(VRFW.menu_keys, "HELP_TABS", 3288069995)        -- menu parameter of help_menu: the set of tabs it shows
  rawset(VRFW.menu_keys, "HELP_CLOSER", 633992871)       -- menu parameter of help_menu: the menu that closes it
  rawset(VRFW.menu_keys, "GLYPH_FUNCL1", 3020352056)     -- menu_text «<CMD_FUNCL1>»: the L1 guide glyph
  rawset(VRFW.menu_keys, "GLYPH_FUNCR1", 1596629152)     -- menu_text «<CMD_FUNCR1>»: the R1 guide glyph
  rawset(VRFW.menu_keys, "GLYPH_DOCK_FUNCL1", 3843051068) -- the team dock's L1 guide glyph (no label: the R1 entry after it holds the pair's text)
  rawset(VRFW.menu_keys, "GLYPH_FUNCL2", 619948187)      -- menu_text «<CMD_FUNCL2>»: the L2 guide glyph
  rawset(VRFW.menu_keys, "GLYPH_FUNCR2", 3487556099)     -- menu_text «<CMD_FUNCR2>»: the R2 guide glyph
  rawset(VRFW.menu_keys, "NAME_FORM_KEY", 3702644710)    -- OnFunction of the team screens: X on a card, the game's name form key
  rawset(VRFW.menu_keys, "DROP_WINDOW_GAME", 3946214491)  -- Parameter: the match whose drops the «Drop Rate» window lists
  rawset(VRFW.menu_keys, "DROP_WINDOW_CLASS", 2364681780) -- Parameter: its difficulty
  rawset(VRFW.menu_keys, "TEXT_DROP_RATE", 3042691410)    -- menu_text «Drop Rate»: the title of that window
  rawset(VRFW.menu_keys, "FREE_MATCH_TAB_BYTE", 3683890655) -- the temp byte flag that holds the open tab of the free match list
  rawset(VRFW.menu_keys, "BOARD_PLAYER", 4161869490)     -- Parameter: the player the ability learning board opens on.
  rawset(VRFW.menu_keys, "FORMATION", 813466851)        -- Parameter: the formation the team dock hands to equip_menu and the ability learning board.
  rawset(VRFW.menu_keys, "LIST_TAB_ITEM", 4044286600)    -- layer cmn06_20_list_tab_item: one plate instance per list tab
  rawset(VRFW.menu_keys, "SYNERGY_LIST", 1986515389)     -- layer team05_03_synergy_list: the synergy picker's rows
  rawset(VRFW.menu_keys, "TEXT_DESCRIPTION", 2781839533) -- menu_text «Description»: the guide entry of the key that opens it
  rawset(VRFW.menu_keys, "SHOP_ITEM_Y", 3757123912)      -- OnFunction of shop_menu_buy: Y on the item list (synergy page, description balloon)
  rawset(VRFW.menu_keys, "TOP_MENU_MATCH", 570346750)    -- Parameter: tells soccer_top_menu.OpenList that a match starts (the class select sets it)
  rawset(VRFW.menu_keys, "MAIN_MENU_BALLOON", 3839740869) -- OnFunction of title_menu_2: V (CMD_FUNC3) shows or hides the focused tile's balloon
end

-- Menu keys whose names are not known that several menu files used as numbers.
if rawget(VRFW.menu_keys, "TAB_ICON_ATLAS") == nil then
  rawset(VRFW.menu_keys, "TAB_ICON_ATLAS", 1333035005)     -- the sprite atlas of the list tab icons (the filter and technique tabs)
  rawset(VRFW.menu_keys, "PACK_RESULT_COUNT", 1872993680)  -- Parameter of chara_pack_result_menu: how many cards it shows
  rawset(VRFW.menu_keys, "GO_AHEAD_GUIDE_SPRITE", 3337459067) -- the retail sprite of the go-ahead guide's button
end

-- Retail commands whose CMND_ names are unknown that several menu files sent as numbers.
if rawget(VRFW.commands, "MESSAGE_OPEN") == nil then
  rawset(VRFW.commands, "MESSAGE_OPEN", 2289627655)        -- (message, 0, 0, 0, 0, 0, false): opens a system message window
  rawset(VRFW.commands, "MESSAGE_BUTTONS", 2351835063)     -- (buttons, 0): the open message window's buttons (1 = OK)
  rawset(VRFW.commands, "SKIP_PRESS_START", 937976662)     -- (on): the title skips its press-start screen
  rawset(VRFW.commands, "SET_TITLE_MODE", 3718253404)      -- (mode): the title's mode value
  rawset(VRFW.commands, "IS_SCENE_ROOT", 2119959601)       -- menu () -> whether this menu is its scene's root
  rawset(VRFW.commands, "CHARA_EQUIPPED_SKILL", 903078840) -- (status handle, move slot) -> the move equipped there
  rawset(VRFW.commands, "FIELD_MINIMAP_VISIBLE", 1868910795) -- (on): the field minimap shown or hidden
  rawset(VRFW.commands, "MODEL_PLAY_MOTION", 180466856)    -- menu (layer, instance, clip, 0, 0, 0, 0, slot): a menu model's motion
  rawset(VRFW.commands, "KEY_HELD", 2620918304)            -- menu (key) -> whether the key is held
  rawset(VRFW.commands, "STORY_SAVE_INFO", 3984017190)     -- () -> ok, the story saves, ...
  rawset(VRFW.commands, "LEARNABLE_SKILLS", 3475351727)   -- (status handle) -> ok, {move per slot}, {learn level per slot} (vrfw_base::signatures::skill::CMD_LEARNABLE)
end

-- More retail commands whose CMND_ names are unknown, named once for every menu file (VRFW.commands.<NAME>).
if rawget(VRFW.commands, "FADE_DONE") == nil then
  rawset(VRFW.commands, "FADE_DONE", 2259183189)         -- () -> the screen fade has ended
  rawset(VRFW.commands, "MESSAGE_BUSY", 898725220)       -- () -> a system message window is open
  rawset(VRFW.commands, "SAVE_WORKING", 1979970074)      -- () -> a save or load job runs
  rawset(VRFW.commands, "FADE_BUSY", 2736534827)         -- () -> a screen fade is running
  rawset(VRFW.commands, "MOVIE_LOAD", 2599039586)        -- (path, false) -> movie: a movie file starts loading (the game's LoadMovie)
  rawset(VRFW.commands, "MOVIE_LOADING", 3870845420)     -- (movie) -> it still loads
  rawset(VRFW.commands, "MOVIE_PLAY", 3781494981)        -- (movie, false, -1): plays it, drawn under the menus
  rawset(VRFW.commands, "MOVIE_PLAYING", 1646355130)     -- (movie) -> it plays
  rawset(VRFW.commands, "MOVIE_STOP", 112902345)         -- (movie): stops and frees it
  rawset(VRFW.commands, "GUIDE_TEXTS", 2209673388)       -- menu (menu, guide, texts, glyphs, offsets, spare, spare): the button guide's columns
  rawset(VRFW.commands, "GUIDE_KEYS", 452337289)         -- menu (menu, guide, commands): the button guide's input commands
  rawset(VRFW.commands, "GUIDE_RESET", 467552177)        -- menu (menu, guide, 0): puts the button guide back in its place (its texts stay) before a child menu writes it
  rawset(VRFW.commands, "LAYER_GLOBAL_POSITION", 4002164178) -- menu (layer, instance) -> the instance's screen x, y
  rawset(VRFW.commands, "HAS_MIX_ART", 2208175668)          -- menu (character) -> true when it has Mix-Max portrait art
  rawset(VRFW.commands, "ATTACH_CLEAR", 4233535095)      -- menu (layer, instance, false): every attach row of an instance off
  rawset(VRFW.commands, "LAYER_TEXTURE_LOADING", 1277042906) -- menu (layer, instance) -> true while the instance's texture loads (only VRFW.paint reads it)
  rawset(VRFW.commands, "RESOURCES_BUILT", 2787787510)    -- menu (layer, instance) -> true once a retail model or list layer is built: the retail waits read it; it never answers true for a 2D layer a script paints (VRFW.paint.on)
  rawset(VRFW.commands, "MENU_HIDE", 1670867360)         -- (1, menu): the whole menu goes behind the scene, not drawn (3 = with the windows); effects on its cards stay (CARD_EFFECT_PLANE)
  rawset(VRFW.commands, "MENU_SHOW", 3257327861)         -- (menu): the menu is drawn again
  rawset(VRFW.commands, "MENU_SUSPEND", 369172623)       -- (menu or layer group): its input and steps stop while another menu runs
  rawset(VRFW.commands, "MENU_RESUME", 66378409)         -- (menu or layer group): its input and steps run again
  rawset(VRFW.commands, "MENU_HIDE_SUSPEND", 1129326309) -- (menu): the menu is hidden and stopped while a child menu runs (the game's SuspendPersonalPlate)
  rawset(VRFW.commands, "MENU_SHOW_RESUME", 1453710531)  -- (menu): undoes MENU_HIDE_SUSPEND (the game's OpenPersonalPlate)
  rawset(VRFW.commands, "PLATE_IN_SKILL_DETAIL", 2100229437) -- menu () -> true while the player page's cursor is on its move rows (skill detail mode)
  rawset(VRFW.commands, "ITEM_FITS", 765340069)          -- (item, count) -> the bag has room for count more
  rawset(VRFW.commands, "HAS_ATTRIBUTE", 29506568)       -- (handle, attribute) -> the character has it
  rawset(VRFW.commands, "CHARA_NAME", 523676951)         -- (chara) -> its name
  rawset(VRFW.commands, "DIFFICULTY_HELPER", 1104380539) -- (difficulty): the match's difficulty helper
  rawset(VRFW.commands, "PASSIVE_EFFECT", 4054311845)    -- (passive) -> known, the passive's effect id
  rawset(VRFW.commands, "CHARA_HAS_ABILITY", 2361903722) -- (handle, ability) -> found, the character has learned it
  rawset(VRFW.commands, "ITEM_OF_INVENTORY", 2662166687) -- (inventory handle, 0) -> the item id
  rawset(VRFW.commands, "INVENTORY_OF_SLOT", 128658370)  -- (handle, equipment slot) -> the inventory handle worn there
  rawset(VRFW.commands, "PLATE_SET", 1101551215)         -- menu (param, level, rarity, false): the player page shows that player
  rawset(VRFW.commands, "MENU_CAMERA_SET", 3496771025)   -- (framing): the shared menu camera takes that row of external_camera_config (made when there is none)
  rawset(VRFW.commands, "CAMERA_EYE", 2225733338)        -- (camera) -> has, x, y, z: the menu camera's eye
  rawset(VRFW.commands, "ITEM_PARAM", 1883585771)        -- (item, field) -> a field of the item: 0 its name, 2 its category
  rawset(VRFW.commands, "TOUCH_ENABLE", 3404096044)      -- menu (layer, instance, touch node, on): a touch box takes pointer clicks
end

-- More retail commands whose CMND_ names are unknown, sent by several menu files and grafts.
if rawget(VRFW.commands, "SET_ITEM_ICON") == nil then
  rawset(VRFW.commands, "SET_ITEM_ICON", 3508889864)     -- menu (layer, instance, mesh, node, item): an item's own icon on a quad
  rawset(VRFW.commands, "PASSIVE_DESCRIPTION", 1136033383) -- (passive, 0) -> has, its description "[CPASSIVE01]name[C]\n effect"
  rawset(VRFW.commands, "GENERAL_WINDOW_GONE", 682363669) -- () -> true when no general window is open (an OK window closed)
  rawset(VRFW.commands, "LIST_TAB_SET", 3641246904)      -- menu (index, list): the list shows the tab (an equip type, a rarity) at an index
  rawset(VRFW.commands, "FOCUS_KEY_ENABLE", 2559269762)  -- menu (layer, focus key, on): the focus moves (or not) with that key
  rawset(VRFW.commands, "LIST_FOCUS_ROW", 306610847)     -- menu (list, row): focuses a row of the whole list (the game's sort and search use it)
  rawset(VRFW.commands, "LIST_FOCUS_DATA", 1666448199)    -- menu (field): the focused list's data (0 ok, the focused row's game; 1 the rows it holds)
  rawset(VRFW.commands, "GAME_RIVAL_TEAM", 2204933160)   -- (game, difficulty) -> has, the match row's rival team (no difficulty: the first row's)
end

-- A retail game command whose CMND_ name is unknown: a game's (SOCCER_GAME_INFO) data, read by menu files and grafts.
if rawget(VRFW.commands, "GAME_INFO") == nil then
  rawset(VRFW.commands, "GAME_INFO", 634509816)         -- (game, field[, difficulty]) -> ok, value: 4 the stage, 8 the Chronicle side's team, 10 the row's level sync (0 = none)
end

-- Retail commands whose CMND_ names are unknown that several menu files and grafts sent as numbers.
if rawget(VRFW.commands, "LIST_BIND_TABS") == nil then
  rawset(VRFW.commands, "LIST_BIND_TABS", 1262569306)     -- menu (tab bar layer, list layer): binds a list tab bar to its list (retail CallBackSort)
  rawset(VRFW.commands, "FULL_NAMES_SHOWN", 1332416299)   -- () -> true while the cards show full names, false while they show nicknames
  rawset(VRFW.commands, "EVENT_FRAME_SECONDS", 2839043456) -- () -> the seconds of the last frame, as the match event and cut-in timers count them
end

-- Guide texts of the game's menus whose names are not known that several menu files used as numbers.
if rawget(VRFW.menu_keys, "TEXT_BACK") == nil then
  rawset(VRFW.menu_keys, "TEXT_BACK", 430212020)          -- menu_text «Back»
  rawset(VRFW.menu_keys, "GLYPH_BACK", 1582778933)        -- menu_text «<CMD_BACK>»: the Back guide glyph
end

-- Retail commands of the match HUD whose CMND_ names are unknown (soccer_command_action_menu_inc, soccer_inplay_menu_inc).
if rawget(VRFW.commands, "COMMAND_BUTTON_ACTIVE") == nil then
  rawset(VRFW.commands, "COMMAND_BUTTON_ACTIVE", 1284929827) -- menu (layer, instance, on): whether a command plate's button is live (retail SetVisibleCmdButton)
  rawset(VRFW.commands, "ANIME_INDEX", 1352645570)       -- menu (layer, anime, instance) -> the index of a layer's anime (retail SetupCommandActionBaseGrayout)
  rawset(VRFW.commands, "PLAY_ANIME_ON_TRACK", 1380315136) -- menu (layer, instance, anime, mode, track): plays an anime on a named anime track (retail OnOpenLayerCommon)
  rawset(VRFW.commands, "TEXT_RGB", 2771105252)          -- menu (layer, instance, text node, r, g, b): a text's colour, 0..1 per channel (retail SetSkillCmdGrayout)
  rawset(VRFW.commands, "MESH_RGB", 3676296427)          -- menu (layer, instance, mesh, r, g, b): a mesh's colour, 0..1 per channel (retail SetupTacticsScreenGuide)
  rawset(VRFW.commands, "LAYOUT_TO_LAYER_OFFSET", 1192474820) -- menu (dx, dy) -> ok, x, y: a layout offset as a layer position offset (retail CalcCharaScreenPos)
  rawset(VRFW.commands, "WORLD_TO_SCREEN", 4235687578)   -- (x, y, z, true) -> screen x, y (y down): a point of the match through the camera (retail CalcCharaScreenPos)
  rawset(VRFW.commands, "LAYER_SUSPENDED", 15180)        -- menu (layer) -> whether the layer is suspended (retail soccer_inplay_menu_inc)
  rawset(VRFW.commands, "SKILL_IS_COMMON", 800895612)    -- (skill) -> ok, whether the move is a common move
end

-- Anime names of the retail match command plates whose names are not known (soccer_command_action_menu_inc SetSkillCmdGrayout).
if rawget(VRFW.menu_keys, "COMMAND_GREY_ANIME") == nil then
  rawset(VRFW.menu_keys, "COMMAND_GREY_ANIME", 1633223871)     -- the grey-out anime of a command plate
  rawset(VRFW.menu_keys, "COMMAND_GREY_ANIME_ALT", 846750395)  -- the grey-out anime SetSkillCmdGrayout plays instead when its flag is set
end

-- Hashes of the game's menus whose game names are not known, as the team dock, bank and formation screens use them.
-- These names are DERIVED FROM USE, NOT THE GAME'S NAMES: crc32(name) is not the id, so never build them with
-- @crc: or VRFW.crc32. Replace an entry's id source by its real name when it is found.
if rawget(VRFW.commands, "TEAM_DIRECTOR") == nil then
  rawset(VRFW.commands, "TEAM_DIRECTOR", 1108596907)        -- (set, team[, director id]): the coach id of a team set's team
  rawset(VRFW.commands, "TEAM_AI_ROLE", 748531447)          -- (team, type, index, role): a member's AI role
  rawset(VRFW.commands, "TEAM_BUILD_TYPE", 2595549521)      -- the team build type of a team set's team (engine TeamBuildType)
  rawset(VRFW.commands, "SET_HEADER_TEXT", 2865764598)      -- menu (slot, text): a text of the top header
  rawset(VRFW.commands, "HEADER_DOCK_VISIBLE", 4108281619)  -- menu (menu, dock, slot, on): the header's team dock plate (retail SetVisibleHeaderTeamDoc)
  rawset(VRFW.commands, "SYNERGY_BUTTON_REFRESH", 3964547760) -- menu (layer, ...): redraws a synergy attachment button, beside CMND_UPDATE_SYNERGY_BUTTON
  rawset(VRFW.commands, "QUESTION_OPEN_CUE", 2529383714)    -- (0, 1, 0): sent when a yes / no question opens over the free match list
  rawset(VRFW.commands, "MENU_FADE", 3366565849)            -- (on, fade menu): covers or uncovers the screen with a fade menu (retail BrightFadeAllMenu without its wait)
  rawset(VRFW.commands, "MENU_FADE_RUNNING", 316436678)     -- () -> whether that fade still runs (retail MenuIsFade)
end
if rawget(VRFW.menu_keys, "ACTIVE_DOCK") == nil then
  rawset(VRFW.menu_keys, "ACTIVE_DOCK", 700666421)           -- Parameter: the team dock's active squad
  rawset(VRFW.menu_keys, "PLATE_TEAM_KIND", 2419482555)      -- Parameter of personal_plate_menu: 1 = the 5v5 formation state
  rawset(VRFW.menu_keys, "DOCK_CHILD_TEAM_SET", 2371475758)  -- Parameter: the team set the dock hands its kit and team settings pickers (second pair)
  rawset(VRFW.menu_keys, "DOCK_CHILD_TEAM_TYPE", 2898803562) -- Parameter: the team of that set (0 or 1)
  rawset(VRFW.menu_keys, "FORMATION_SELECT", 2438617231)     -- Parameter: the formation screen opens to pick a formation
  rawset(VRFW.menu_keys, "TEXT_TEAM_ROSTER", 1923260944)     -- menu_text «Plantilla de equipo»: the team dock's header
  rawset(VRFW.menu_keys, "TEXT_KIND_MATCH", 2223863259)      -- menu_text: the name of the 11v11 team kind on the team dock
  rawset(VRFW.menu_keys, "PRIM_DOCK_NUMBER", 2160862211)     -- prim of team14_03_formation_frame: the squad number
  rawset(VRFW.menu_keys, "PRIM_TEAM_ATTACK", 3699456408)     -- prim of mainmenu04_06_team_atdf: the team's attack
  rawset(VRFW.menu_keys, "PRIM_TEAM_DEFENCE", 4110270132)    -- prim of mainmenu04_06_team_atdf: the team's defence
  -- the attach locator labels of team14_03_formation_frame whose trace the 5v5 bank turns off (one per pitch place)
  rawset(VRFW.menu_keys, "FORMATION_FRAME_LABELS", {
    721783728, 2987186698, 3305892508, 1534033727, 745033641, 3043040787, 3261476485, 1389966100,
    635306882, 1159301735, 840874737, 3782874155, 2020820369, 259290375, 2433802404, 3860320306,
    736745326, 3001059028, 3320297026, 1271038294, 3536572652, 2781667450, 1000895961, 1286554959,
    3584431349, 2728469603, 840841714, 1159268708, 635338881, 1389998103, 3419464109, 3168260411,
    582173848, 1437889550, 3434948020, 3149534498, 721750195, 1543649317, 1105693035, 2223394934,
  })
end
