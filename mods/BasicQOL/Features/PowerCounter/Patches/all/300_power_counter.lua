-- lua_patch.scope: lazy

-- The power counters' shared parts (duel screen basicqol_power_counter_menu, shot readout soccer_shoot_catch_info_menu).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.power_counter == nil then
  local Crc = VRFW.ids.crc32
  local P = {}

  -- the retail plates: 1 = the self layer (left), 2 = the enemy layer (right)
  P.PLATES = {
    { layer = "soccer10_25_at_kp_power_info_telop_self", number_node = "_num_total_at01", slide = "_pos_slide01_l",
      picture_slot = "gtxt_total_at01_dmy01" },
    { layer = "soccer10_25_at_kp_power_info_telop_enemy", number_node = "_num_total_at02", slide = "_pos_slide01_r",
      picture_slot = "gtxt_total_at02_dmy01" },
  }
  -- the plate pictures: attacker TOTAL AT (retail), defender TOTAL DF (images\menu\00_soccer\power_counter.toml)
  P.PICTURES = {
    attack = { atlas = "#/menu/00_soccer/soccer10/soccer10_25/<LG>/soccer10_25.g4tx", sprite = "gtxt_br_total_at01" },
    defense = { atlas = "#/menu/00_soccer/basicqol_power_counter/basicqol_power_counter.g4tx", sprite = "basicqol_gtxt_total_df01" },
  }
  -- the «critical» and «fumble» tags: one instance per plate of a basicqol_power_counter_label layer, its plate mesh showing the tag sprite
  P.TAG_LAYER = "basicqol_power_counter_crit"
  local TAG = { atlas = "#/menu/00_soccer/basicqol_power_counter/<LG>/basicqol_power_counter_crit.g4tx",
    slot = "cmd_back_base01", mesh = "_cmd_back_base01", glow = "_cmd_back_base01_add",
    text = "_text_cmd_back01" }

  local CMD_SPRITE = VRFW.commands.SET_SPRITE
  -- what the roll of a move can be, each with its tag's sprite and the command that answers its power multiplier, or false
  local ROLLS = {
    critical = { sprite = "basicqol_gtxt_critical01", command = "CMND_VRFW_CRITICAL" },
    fumble = { sprite = "basicqol_gtxt_fumble01", command = "CMND_VRFW_FUMBLE" },
  }

  local function command(name, ...)
    return VRFW.host.menu_command(Crc(name), ...)
  end

  -- The roll of player `chara`'s execution of `move` (a key of ROLLS: "critical", "fumble"), or nil when it was neither.
  function P.Roll(chara, move)
    if type(chara) ~= "number" or chara == 0 or type(move) ~= "number" or move == 0 then
      return nil
    end
    for roll, of in pairs(ROLLS) do
      if type(VRFW.host.command(Crc(of.command), chara, move)) == "number" then
        return roll
      end
    end
    return nil
  end

  -- plate `i`'s picture: "attack" or "defense"
  function P.ShowPicture(i, layer, index, kind)
    local picture = P.PICTURES[kind]
    local plate = P.PLATES[i]
    if picture == nil or plate == nil then
      return
    end
    VRFW.host.menu_command(CMD_SPRITE, layer, Crc(picture.atlas), Crc(picture.sprite), Crc(plate.picture_slot), 0, index)
  end

  -- Where tag `i`'s centre goes, in layout px of soccer10_25 (anchored to the screen centre, y up): `tag_gap` px right of
  -- the total's right end `digits_end`, on the total's middle line. Without `digits_end` the total is the retail one,
  -- `tag_default_digits` digits centred on the retail number node.
  local function TagCentre(i, layout, digits_end)
    if digits_end == nil then
      local node_x = i == 1 and layout.left_retail_number_x or layout.right_retail_number_x
      digits_end = node_x + layout.tag_default_digits * layout.digit_width / 2
    end
    return digits_end + layout.tag_gap + layout.tag_width * layout.tag_scale / 2, layout.digits_mid_y
  end

  -- Shows tag instance `i - 1` with the picture of `roll` and its centre on layout point (x, y). The tag layer has no anchor, so its origin is the
  -- layout's top-left corner with y up, and its scale applies around that origin together with the mesh centre
  -- (`tag_centre_x`, `tag_centre_y` in its object).
  local function PlaceTag(i, roll, layout, x, y)
    local layer, instance, scale = Crc(P.TAG_LAYER), i - 1, layout.tag_scale
    command("CMND_SET_LAYER_LOCAL_SCALE", layer, scale, scale, 1, instance)
    VRFW.host.menu_command(CMD_SPRITE, layer, Crc(TAG.atlas), Crc(ROLLS[roll].sprite), Crc(TAG.slot), 0, instance)
    command("CMND_SET_MESH_VISIBLE", layer, Crc(TAG.mesh), true, instance)
    command("CMND_SET_MESH_VISIBLE", layer, Crc(TAG.glow), false, instance)
    command("CMND_SET_MENU_TEXT_STRING", layer, Crc(TAG.text), "", instance)
    local local_x = layout.layout_width / 2 + x - layout.tag_centre_x * scale
    local local_y = y - layout.layout_height / 2 - layout.tag_centre_y * scale
    command("CMND_SET_LAYER_LOCAL_POS", layer, local_x, local_y, 0, instance)
    command("CMND_SET_LAYER_VISIBLE", layer, instance, true)
  end

  -- A tag set: `rolls` = per plate the roll of its player's move (P.Roll), nil = no tag. `ends` (optional) holds each total's right end in
  -- layout px; without it the totals are the retail ones.
  function P.NewTags(rolls, layout, log, ends)
    return { rolls = rolls, layout = layout, ends = ends or {}, log = log, done = false, opened = false }
  end

  -- Places every tag of the set (a plate with a roll shows its tag, the other plate hides its instance).
  local function PlaceAll(t)
    local layer = Crc(P.TAG_LAYER)
    for i = 1, #P.PLATES do
      if t.rolls[i] then
        PlaceTag(i, t.rolls[i], t.layout, TagCentre(i, t.layout, t.ends[i]))
      else
        command("CMND_SET_LAYER_VISIBLE", layer, i - 1, false)
      end
    end
    t.done = true
  end

  -- Shows the tag set: placed at once when the tag layer stands open; otherwise the layer is opened and the set is
  -- placed when it ends opening (P.TagLayerOpened from the screen's OnOpenEndLayer). No frame asks anything meanwhile.
  function P.ShowTags(t)
    if t.done then
      return
    end
    if type(t.layout) ~= "table" then
      t.done = true
      return
    end
    local layer = Crc(P.TAG_LAYER)
    if command("CMND_IS_OPEN_LAYER", layer) == true and command("CMND_IS_LOADING_LAYER", layer) ~= true then
      PlaceAll(t)
    elseif not t.opened then
      t.opened = true
      command("CMND_OPEN_LAYER_ARRAY", layer)
    end
  end

  -- A layer of the screen ended opening (its OnOpenEndLayer): the tag layer places the waiting set `t` (nil = none).
  function P.TagLayerOpened(t, layer)
    if t ~= nil and not t.done and type(t.layout) == "table" and layer == Crc(P.TAG_LAYER) then
      PlaceAll(t)
    end
  end

  function P.HideTags(t)
    for i = 1, #P.PLATES do
      command("CMND_SET_LAYER_VISIBLE", Crc(P.TAG_LAYER), i - 1, false)
    end
    t.done = true
  end

  BasicQOL.power_counter = P
end
