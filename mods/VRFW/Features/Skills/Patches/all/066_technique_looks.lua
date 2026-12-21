-- lua_patch.scope: lazy
-- VRFW › technique looks, menu side (docs/framework/technique-look.md): the look of a move's kind (CMND_VRFW_TECHNIQUE_LOOK,
-- declarations VRFW.TechniqueLook) drawn over the game's own fill of a move row and of the move detail card. The hooks
-- that call it are 066_technique_look_hooks.lua. No engine call at load.
if VRFW.technique_looks == nil then
  local C = VRFW.commands
  local TL = {
    LOOK = C.VRFW_TECHNIQUE_LOOK,     -- (move) -> has, card plate, row plate, icon, power, tension, levelable
    ICON_ATLAS = VRFW.crc32(VRFW.atlases.ICON_COMMON),
    ICON_SLOT = VRFW.name_ids.icon_sp_area_dmy01,       -- the type icon's sprite slot (row and card)
    ICON_MESH = VRFW.name_ids._icon_sp_area_dmy01,
    -- a move row (personal_plate_inc SetupCharaSkillItem, the VRFW move plates)
    ROW_ATLAS = VRFW.crc32("#/menu/00_soccer/soccer11/soccer11_09/<LG>/soccer11_09.g4tx"),
    ROW_PLATE_SLOT = VRFW.name_ids.cmd_base_sp01,
    ROW_POWER_NODE = VRFW.name_ids._pos_at01,           -- the AT / DF tag and the power number
    ROW_POWER = 2467766246,                             -- the row's power number primitive
    ROW_TAG = VRFW.name_ids._gtxt_at01,                 -- the row's AT / DF tag mesh
    SKILL_INFO = C.GET_SOCCER_SKILL_INFO,               -- (move, 9) -> known, category (1, 2 AT; 3, 4 DF)
    TAGGED = {[1] = true, [2] = true, [3] = true, [4] = true},   -- the categories retail tags AT / DF
    categories = {},  -- [move] = its category, read once per move
    -- the move detail card (personal_plate_inc SetupPersonalPlateSkillDetailInfo, team02_02)
    CARD_ATLAS = VRFW.crc32("#/menu/102_team/team02/team02_02/<LG>/team02_02.g4tx"),
    CARD_PLATE_SLOT = VRFW.name_ids.sp_base01,
    CARD_TAG = VRFW.name_ids._gtxt_cmd_at01,
    CARD_TENSION = VRFW.name_ids._pos_tension01,
    -- The card's number primitives (power, tension cost). They are hidden one by one: the power's locator _pos_at01 is
    -- never switched (showing it again shows its placeholder mesh _num_at_dmy01, a white square over the last digit).
    CARD_POWER = VRFW.card_prims.PAGE1_NUMBER,
    CARD_TENSION_NUMBER = VRFW.card_prims.TENSION_NUMBER,
    -- What a shot takes from a keeper's barrier, drawn as a glyph and its number («✸ 25») in [config.barrier_badge]'s
    -- look: on the card's type pill (its word, no plate), or on a screen's own row (TL.barrier_drawn_here).
    BARRIER_DAMAGE = C.VRFW_BARRIER_SHOT_DAMAGE,   -- (move, grade, kick + control) -> that number, 0 = no shot or no barrier
    BADGE_CONFIG = "barrier_badge.",
    BADGE_KEYS = {icon = "string", colour = "number", size = "number", gap = "number", icon_gap = "number"},
    CARD_PILL_LOCATOR = VRFW.name_ids._pos_area01,
    CARD_PILL_PLATE = VRFW.name_ids._area_base01,
    CARD_PILL_TEXT = VRFW.name_ids._text_area01,
    PILL_GAP = "  ",                               -- between the difficulty and the barrier damage on the pill
    -- How hard a technique is («Dif. 120»), a plain text on a screen's own row, or before the barrier damage on the
    -- card's pill («Dif. 170  ✸25», owner 2026-12-18).
    DIFFICULTY = C.VRFW_TECHNIQUE_DIFFICULTY,      -- (move) -> 0 .. 999, false = it has none
    DIFFICULTY_TEXT = "vrfw_technique_difficulty", -- menu_text row, {1} = the number
    looks = {},       -- [move] = its look, or false: read once per move
    badge = nil,      -- the barrier damage's look, false when a value is missing: read once
    drawn_here = false,   -- this screen draws the barrier damage itself: its cards keep the game's pill
    inked = {},       -- ["layer:instance"] = true: a card whose pill word this library coloured
    hidden = {},      -- ["layer:instance"] = { [number primitive] = true } this library hid on that card
  }

  --- Advanced: Technique looks: a move kind's card look on the game's move rows and detail card.
  VRFW.technique_looks = TL

  --- Advanced: The look of `move` ({ card_plate, row_plate, icon (sprite crc32, 0 = the game's), power, tension,
  --- levelable }), nil when its kind has none. Call only from a callback.
  function TL.of(move)
    if type(move) ~= "number" or move == 0 then
      return nil
    end
    local known = TL.looks[move]
    if known ~= nil then
      return known or nil
    end
    local ok, has, card, row, icon, power, tension, levelable = VRFW.host.try_command(TL.LOOK, move)
    local look = false
    if ok and has == true then
      look = { card_plate = tonumber(card) or 0, row_plate = tonumber(row) or 0, icon = tonumber(icon) or 0,
        power = power ~= false, tension = tension ~= false, levelable = levelable ~= false }
    end
    -- a failed call (the command not up yet) is asked again next time
    if ok then
      TL.looks[move] = look
    end
    return look or nil
  end

  --- Advanced: False when `move` is of a kind that never gains a grade (no level up is offered for it).
  function TL.levelable(move)
    local look = TL.of(move)
    return look == nil or look.levelable
  end

  --- Advanced: False when `move` is of a kind whose cards show no tension row.
  function TL.shows_tension(move)
    local look = TL.of(move)
    return look == nil or look.tension
  end

  local function sprite(layer, atlas, name, slot, inst)
    if name ~= 0 then
      VRFW.host.try_menu_command(C.SET_SPRITE, layer, atlas, name, slot, 0, inst)
    end
  end

  --- Advanced: True when `move` is of a category the game tags AT / DF (shot, dribble, block, catch).
  function TL.tagged(move)
    if type(move) ~= "number" or move == 0 then
      return false
    end
    local known = TL.categories[move]
    if known == nil then
      local ok, has, category = VRFW.host.try_command(TL.SKILL_INFO, move, 9)
      if not ok then
        return false
      end
      known = has == true and tonumber(category) or 0
      TL.categories[move] = known
    end
    return TL.TAGGED[known] == true
  end

  --- Advanced: Draws the look of `move` on move row (layer, inst) after the game's fill: the AT / DF tag mesh only on
  --- a category that has one (retail hides it by its node alone, which a later show of the plate base brings back with
  --- the instance's last tag), then its plate, its type icon in `icon_slot` (the row's own, default
  --- icon_sp_area_dmy01), and no power number. The game's next fill of the row sets all of them again.
  function TL.dress_row(layer, inst, move, icon_slot)
    VRFW.host.try_menu_command(C.SET_MESH_VISIBLE, layer, TL.ROW_TAG, TL.tagged(move), inst)
    local look = TL.of(move)
    if look == nil then
      return
    end
    sprite(layer, TL.ROW_ATLAS, look.row_plate, TL.ROW_PLATE_SLOT, inst)
    sprite(layer, TL.ICON_ATLAS, look.icon, icon_slot or TL.ICON_SLOT, inst)
    if not look.power then
      VRFW.host.try_menu_command(C.NODE_VISIBLE, layer, TL.ROW_POWER_NODE, false, inst)
      VRFW.host.try_menu_command(C.PRIM_VISIBLE, layer, inst, TL.ROW_POWER, false)
    end
  end

  --- Advanced: The look of a shot's barrier damage ([config.barrier_badge] of VRFW's options): { icon (a gaiji name), glyph
  --- (its text tag), colour (0xRRGGBB, glyph and number), size (1 = the text's own), gap (to what stands right of it),
  --- icon_gap (glyph to number) }; nil when a value is missing (logged once). Call only from a callback.
  function TL.barrier_look()
    if TL.badge == nil then
      local look = {}
      for key, kind in pairs(TL.BADGE_KEYS) do
        look[key] = VRFW.host.config_or_warn("VRFW", TL.BADGE_CONFIG .. key, kind)
        if look[key] == nil then
          look = false
          break
        end
      end
      if look then
        look.glyph = "[$" .. look.icon .. "]"
      end
      TL.badge = look
    end
    return TL.badge or nil
  end

  --- Advanced: What shot `move` takes from a keeper's barrier at `grade` (0 without it) when player `chara` (a status
  --- handle) shoots it, the number the match uses: without him, or without VRFW.technique_look_hooks.set_shooter_stats, the
  --- technique's own part alone. Nil when it is no shot, the barrier's row is off or the look is missing.
  function TL.barrier(move, grade, chara)
    if TL.barrier_look() == nil then
      return nil
    end
    local stats = type(chara) == "number" and chara ~= 0 and VRFW.technique_look_hooks.shooter_stats(chara) or 0
    local ok, damage = VRFW.host.try_command(TL.BARRIER_DAMAGE, move, grade or 0, stats)
    if not ok or type(damage) ~= "number" or damage <= 0 then
      return nil
    end
    return math.floor(damage + 0.5)
  end

  --- Advanced: How hard technique `move` is (0 .. 999), the number the match uses; nil when it has none (a passive, an
  --- aura, or no mod uses difficulties). Call only from a callback.
  function TL.difficulty(move)
    if type(move) ~= "number" or move == 0 then
      return nil
    end
    local ok, difficulty = VRFW.host.try_command(TL.DIFFICULTY, move)
    if not ok or type(difficulty) ~= "number" then
      return nil
    end
    return math.floor(difficulty + 0.5)
  end

  --- Advanced: The difficulty of `move` in the player's language («Dif. 120»); nil when it has none. Call only from a callback.
  function TL.difficulty_text(move)
    local difficulty = TL.difficulty(move)
    if difficulty == nil then
      return nil
    end
    return VRFW.text_fold.fill_template(VRFW.host.text(TL.DIFFICULTY_TEXT), tostring(difficulty))
  end

  --- Advanced: This screen draws the barrier damage on a row of its own (in TL.barrier_look's look): its detail cards
  --- keep the game's pill. Call from its OnInit.
  function TL.barrier_drawn_here()
    TL.drawn_here = true
  end

  --- Advanced: The text of the detail card's pill for `move` at `grade` (0 without it) of player `chara`: the move's
  --- difficulty (TL.difficulty_text), then a shot's barrier damage as the glyph and the number
  --- («Dif. 170  [$gaiji_icon_favorite01]25»); either alone when the move has only that one. Nil when it has neither, or
  --- when the screen draws them itself (TL.barrier_drawn_here): the card keeps the game's pill. A mod that hides the
  --- pill leaves such a card alone.
  function TL.pill(move, grade, chara)
    if TL.drawn_here then
      return nil
    end
    local parts = {}
    parts[#parts + 1] = TL.difficulty_text(move)
    local damage = TL.barrier(move, grade, chara)
    if damage ~= nil then
      parts[#parts + 1] = TL.badge.glyph .. tostring(damage)
    end
    if #parts == 0 then
      return nil
    end
    return table.concat(parts, TL.PILL_GAP)
  end

  --- Advanced: Writes the pill of `move` at `grade` of player `chara` (TL.pill) on the move detail card (layer, inst) after the game's
  --- fill: its word in the look's colour, no plate; the pill's own text style fits a long text to the pill's box as it does the
  --- game's longer words (not checked in game). A card of another move gets its word's own colour back.
  function TL.dress_pill(layer, inst, move, grade, chara)
    local key = tostring(layer) .. ":" .. tostring(inst)
    local text = TL.barrier_look() ~= nil and TL.pill(move, grade, chara) or nil
    if text == nil then
      if TL.inked[key] then
        VRFW.host.try_menu_command(C.TEXT_COLOUR, layer, inst, TL.CARD_PILL_TEXT, false, 0)
        TL.inked[key] = nil
      end
      return
    end
    VRFW.host.try_menu_command(C.NODE_VISIBLE, layer, TL.CARD_PILL_LOCATOR, true, inst)
    VRFW.host.try_menu_command(C.SET_MESH_VISIBLE, layer, TL.CARD_PILL_PLATE, false, inst)
    VRFW.host.try_menu_command(C.SET_MENU_TEXT_STRING, layer, TL.CARD_PILL_TEXT, text, inst)
    VRFW.host.try_menu_command(C.TEXT_VISIBLE, layer, TL.CARD_PILL_TEXT, true, inst)
    VRFW.host.try_menu_command(C.TEXT_COLOUR, layer, inst, TL.CARD_PILL_TEXT, true, VRFW.text_colour(TL.badge.colour))
    TL.inked[key] = true
  end

  local function hide_number(layer, inst, key, number)
    VRFW.host.try_menu_command(C.PRIM_VISIBLE, layer, inst, number, false)
    TL.hidden[key] = TL.hidden[key] or {}
    TL.hidden[key][number] = true
  end

  --- Advanced: Draws the look of `move` (at `grade`, of player `chara`) on the move detail card (layer, inst) after the game's fill: its band, its type
  --- icon, no power number or tag, no tension row; a shot's pill (TL.dress_pill); a card of another move gets back the numbers this library hid on it
  --- (the game shows the tension row's locator on every draw, never its number).
  function TL.dress_card(layer, inst, move, grade, chara)
    TL.dress_pill(layer, inst, move, grade, chara)
    local key = tostring(layer) .. ":" .. tostring(inst)
    local look = TL.of(move)
    if look == nil then
      for number in pairs(TL.hidden[key] or {}) do
        VRFW.host.try_menu_command(C.PRIM_VISIBLE, layer, inst, number, true)
      end
      TL.hidden[key] = nil
      return
    end
    sprite(layer, TL.CARD_ATLAS, look.card_plate, TL.CARD_PLATE_SLOT, inst)
    if look.icon ~= 0 then
      sprite(layer, TL.ICON_ATLAS, look.icon, TL.ICON_SLOT, inst)
      VRFW.host.try_menu_command(C.SET_MESH_VISIBLE, layer, TL.ICON_MESH, true, inst)
    end
    if not look.power then
      VRFW.host.try_menu_command(C.SET_MESH_VISIBLE, layer, TL.CARD_TAG, false, inst)
      hide_number(layer, inst, key, TL.CARD_POWER)
    end
    if not look.tension then
      VRFW.host.try_menu_command(C.NODE_VISIBLE, layer, TL.CARD_TENSION, false, inst)
      hide_number(layer, inst, key, TL.CARD_TENSION_NUMBER)
    end
  end
end
