-- lua_patch.scope: lazy

-- VRFW.card_style: the one composer of a player card's 2D look (card frame, plates, rarity title, spirit icon, drop band).
-- Mods declare layers as data, the VRFW.Card.Style type; Features/CharacterBank/Scripts/card_style.lua serves them checked and ordered (docs/framework/card-style.md).
-- A library: 088_card_style_attach.lua hooks the first menu command of every VM and attaches it (S.attach) only in a
-- VM whose script draws cards, so the other menus never load it.
if VRFW.card_style == nil then
  local Cmd = VRFW.commands
  local Crc = VRFW.crc32
  local S = {
    layers = nil,                      -- the declared layers, highest order first; nil until this VM read them
    frames = nil,                      -- saved rarity -> the frame group the engine draws it with; nil until read
    named = false,
    wrapped = {},                      -- The game functions already wrapped, by name.
    plate_position = nil,              -- the position type of the plate being filled (false = unknown)
    last_position = nil,               -- the position type of the last rarity query
    plate_depth = 0,
    spirit_position = nil,             -- the position type of the spirit icon being set up
    staff_swapped = {},                -- "layer:idx" -> a leader fill left the staff frame on this card
    skins = nil,                       -- the card skins' looks: { version, map = { [handle] = rarity }, at }; nil until read
    skin_depth = 0,                    -- > 0 while a plate of a card wearing a skin is filled: its retail look is drawn
    asked_look = nil,                  -- while VRFW.card_style.in_look runs: { look } (look false = the card's own look)
    stored_depth = 0,                  -- > 0 while a card is drawn with the rarity it was given (VRFW.card_style.stored)
    frame_sprites = {},
    sprite_ids = {},
    animations = {},                   -- chara param id -> its animated frame { large = {ids}, small = {ids}, frames, frame_ms }
    animated = {},                     -- "layer:idx" -> { layer, idx, animation, shown } of a card instance drawn with one
    moving_frames = {},                -- chara param id -> the sprite of the game moving frame its card shows
    facts = nil,                       -- what the cards' data answers, kept until it can change (Facts); nil = not kept
    listening = nil,                   -- true once the menu news reaches this VM, false when it cannot; nil = not asked
    look_listeners = {},               -- owner -> fn(handle): runs after a skin command of this VM changed a card's look
    skin_hooked = false,               -- the skin commands of this VM are hooked (HookSkinCommands)
  }
  --- Advanced: Namespace of the card style composer: layers mods register, and the look a card gets from them.
  VRFW.card_style = S

  -- The position types of the header row (VRFW.ui_plates.header_row) and the layer key of each.
  local POSITION_KEYS = {[0] = "goalkeeper", [1] = "defender", [2] = "midfielder", [3] = "forward"}
  local ANY_RARITY = "any"
  local FLATTENED_RARITIES = "flattened"   -- a layer's `rarity`: it holds for the rarities the effective rarity table touches
  local RARITY_REGISTRY, GAME_PROVIDER = "rarity", "game"
  local SLOT_POSITION_BITS = {{16, 0}, {32, 1}, {64, 2}, {128, 3}}   -- a formation slot's position bit -> position type

  -- The card commands (named in 002_commands.lua): the same arguments from an owned player, a chara param id or a table.
  local CARD_BY_STATUS = Cmd.FILL_PLAYER_CARD_BY_STATUS
  local CARD_BY_PARAM = Cmd.FILL_PLAYER_CARD
  local CARD_BY_TABLE = Cmd.FILL_PLAYER_CARD_BY_TABLE
  local LEADER_BY_SOCCER_HANDLE = Cmd.FILL_LEADER_CARD_BY_SOCCER_HANDLE
  local LEADER_OF_TEAM = Cmd.FILL_LEADER_CARD_OF_TEAM
  local HAS_ABILITY = Cmd.CHARA_HAS_ABILITY
  local CHARA_INFO = Cmd.GET_CHARA_INFO    -- (chara param id, 8) -> the card's rarity
  local STATUS_RARITY_FIELD, PARAM_RARITY_FIELD = 12, 8
  -- The retail values of a card command's arguments a caller may leave out (the formation fills of
  -- soccer_formation_menu_inc pass them so): 4 big card, 5 coach, 6 slot position, 7-8 0, 9-10 false, 11 rarity (0 = the
  -- card's own), 12 0, 13 false, 14 main member (false off a team's player places), 15 0, 16-17 false.
  local CARD_DEFAULTS = {nil, nil, nil, true, false, 0, 0, 0, false, false, 0, 0, false, false, 0, false, false}
  local LAST_DEFAULTED_ARGUMENT, LAST_STAFF_DEFAULTED_ARGUMENT = 10, 17
  local CARD_COACH_ARGUMENT, CARD_SLOT_ARGUMENT, CARD_RARITY_ARGUMENT, CARD_MANAGER_ARGUMENT = 5, 6, 11, 18
  -- A card command's main member flag (a starter's place: retail IsMainMember of the slot) and its forced player
  -- uniform flag (retail: on when the card is no staff card).
  local CARD_MAIN_MEMBER_ARGUMENT, CARD_PLAYER_UNIFORM_ARGUMENT = 14, 23
  -- The status plate fill UpdateCharaStatusPlateInfoByCharaStHdl's coach and manager arguments (its A13 / A18: retail
  -- passes CheckEnableSetDirector / CheckEnableSetManager; a staff plate hides the position badge and dresses the
  -- portrait in the role's outfit).
  local PLATE_COACH_ARGUMENT, PLATE_MANAGER_ARGUMENT = 14, 19
  -- The card nodes the game hides after it fills a coach card (retail UpdateMemberCharaIconInfoByChrStHdl: a fill with
  -- isForceLeader hides both; they hold the team leader marks of the card object, big and small).
  local COACH_HIDDEN_NODES = {"_pos_leader01", "_pos_leader02"}
  -- The card layers whose fills place a player on a formation slot (the slot's position bits in argument 6): the
  -- formation screens' and the Estadio BB team pick's mini pitches (enjoy_team_select_menu UpdateFormation, left / right).
  local FORMATION_LAYER_NAMES = {"team00_01_chara_card_for_soccer", "team00_01_chara_card_for_leader",
    "team00_01_chara_card_for_move", "team00_01_chara_card_left", "team00_01_chara_card_right"}
  local CARD_MESHES = {{"icon_chr_base01_l01", "icon_chr_base01_l%02d"}, {"icon_chr_base01_s01", "icon_chr_base01_s%02d"},
    {"icon_chr_color01_l01", "icon_chr_color01_l%02d"}, {"icon_chr_color01_s01", "icon_chr_color01_s%02d"}}
  local DIRECTOR_ABILITY, MANAGER_ABILITY = "abl_000002", "abl_000003"
  -- The lowest rarity's title has one sprite per element.
  local ELEMENT_TITLE_FORMAT, ELEMENT_TITLE_COUNT, ELEMENT_TITLE_RARITY = "gtxt_rarity01_01_type%02d", 5, 0
  -- The rarity titles: their atlas and the sprite of frame group NN.
  local TITLE_ATLAS, TITLE_FORMAT = "#/menu/200_icon/05_icon_rarity/<LG>/icon_rarity.g4tx", "gtxt_rarity01_%02d"
  -- The size in px of every rarity title sprite of that atlas.
  local TITLE_WIDTH, TITLE_HEIGHT = 800, 128
  -- The status plate's band (the player header's band) of frame group NN, on the game's soccer11_04 atlas.
  local STATUS_PLATE_FORMAT = "status_chr_base01_s%02d"
  local SPIRIT_PARTS = {flame = "spirit_ef%02d", frame = "spirit_frame%02d", base = "spirit_base%02d"}
  local HOOK_OWNER = "VRFW.card_style"
  local UNSIGNED_RANGE = 4294967296            -- ids are compared as unsigned 32-bit numbers
  local ANIMATED_MESHES = {large = "icon_chr_base01_l01", small = "icon_chr_base01_s01"}   -- the base sprites a frame animation cycles
  -- The game's moving card frame (nie.exe 0x10F37C0): a card object's mesh `_avatar_frame_{l,s}01` (one by card size)
  -- shows the sprite put on its slot `avatar_ef01` of the card atlas: avatar_ef01 for the avatars' cards, basara_ef01 for
  -- a card sent at rarity value 8 (the engine's own Basara rule, which a moving frame never overrides).
  local MOVING_FRAME_SPRITES = {avatar = "avatar_ef01", basara = "basara_ef01"}
  local MOVING_FRAME_SLOT = "avatar_ef01"
  local MOVING_FRAME_MESHES = {large = "_avatar_frame_l01", small = "_avatar_frame_s01"}
  local ENGINE_BASARA_RARITY = 8
  local CARD_SIZE_ARGUMENT = 4                 -- a card command's big-card flag (nil = big, its default)

  -- The skin commands of this VM: after one, the skin looks are asked again (docs/framework/card-skins.md).
  local SKIN_COMMANDS = {Cmd.VRFW_CARD_SKIN_WEAR, Cmd.VRFW_CARD_SKIN_USE_TOKEN}

  local function Pack(...)
    return {n = select("#", ...), ...}
  end

  local function Finish(result)
    if not result[1] then
      error(result[2], 0)
    end
    return table.unpack(result, 2, result.n)
  end

  local function SpriteId(name)
    local id = S.sprite_ids[name]
    if id == nil then
      id = Crc(name)
      S.sprite_ids[name] = id
    end
    return id
  end

  -- Layers and rarity frames: read once per VM from the framework.

  local function Unsigned(id)
    return type(id) == "number" and id % UNSIGNED_RANGE or nil
  end

  -- A layer with `cards` and `frame_animation`: its frames' sprite ids, one entry per card it names.
  local function AddAnimation(layer)
    local animation = layer.frame_animation
    local frames = math.floor(tonumber(animation.frames) or 0)
    local seconds = tonumber(animation.seconds) or 0
    if frames < 2 or seconds <= 0 or type(animation.large) ~= "string" or type(animation.small) ~= "string" then
      return
    end
    local entry = {large = {}, small = {}, frames = frames, frame_ms = seconds * 1000 / frames}
    for k = 1, frames do
      entry.large[k] = Crc(string.format(animation.large, k))
      entry.small[k] = Crc(string.format(animation.small, k))
    end
    for _, id in ipairs(layer.card_ids) do
      S.animations[id] = entry
    end
  end

  -- A layer with `cards` / `series` and `moving_frame`: its cards show that game moving frame (the higher layer first).
  local function AddMovingFrame(layer)
    local sprite = MOVING_FRAME_SPRITES[layer.moving_frame]
    if sprite == nil then
      return
    end
    for _, id in ipairs(layer.card_ids) do
      if S.moving_frames[id] == nil then
        S.moving_frames[id] = sprite
      end
    end
  end

  -- What the cards' data answers (saved rarities, own positions, staff abilities), the effective rarity table and the skin looks are
  -- asked once and kept until they can change: a menu opens or closes anywhere (rarity upgrades, abilities, the rarity
  -- option and the skin screen all run in other menus: VRFW.menu.presence.on_change) or a skin command of this VM runs.
  -- A bank open drew each card's facts again per card fill, with a clock read per fill (owner log 2026-12-03).
  local function NewFacts()
    return {rarity = {}, param_rarity = {}, ability = {}, card = {}, position = {}, param_position = {}, staff_role = {},
      flattening = nil}
  end

  local function Forget()
    if S.facts ~= nil then
      S.facts = NewFacts()
    end
    if S.skins ~= nil then
      S.skins.fresh = false
    end
  end

  --- Advanced: Drops the kept card facts of this VM (saved rarities, positions, abilities, the card a handle holds, staff
  --- roles) and the skin looks: call it when a handle may hold another card without a menu opening or closing (the
  --- players-universe plate re-creates its temporary member on the freed handle for each player it shows).
  function S.forget_facts()
    Forget()
  end

  -- The kept facts; nil when no menu news reaches this VM (then every fact is asked when needed). Call only from a menu
  -- callback: the first call subscribes to the menu news.
  local function Facts()
    if S.listening == nil then
      local presence = VRFW.menu and VRFW.menu.presence
      S.listening = presence ~= nil and presence.on_change(HOOK_OWNER, Forget) == true
      S.facts = S.listening and NewFacts() or nil
    end
    return S.facts
  end

  -- The kept answer `key` of fact table `kind`, else ask() kept (false stands for nil).
  local function Fact(kind, key, ask)
    local facts = Facts()
    local answers = facts ~= nil and facts[kind] or nil
    local kept = answers ~= nil and answers[key] or nil
    if kept ~= nil then
      return kept or nil
    end
    local value = ask()
    if answers ~= nil then
      answers[key] = value == nil and false or value
    end
    return value
  end

  -- The declared layers, highest order first (CMND_VRFW_CARD_STYLES); nil while this VM cannot call commands yet. The
  -- card layers (`cards` / `series`) go to S.animations and S.moving_frames and are not look layers.
  local function Layers()
    if S.layers == nil then
      if type(funcLuaCommand) ~= "function" then
        return nil
      end
      local layers = VRFW.host.command(Cmd.VRFW_CARD_STYLES)
      S.layers = {}
      for _, layer in ipairs(type(layers) == "table" and layers or {}) do
        if type(layer.card_ids) == "table" then
          if type(layer.frame_animation) == "table" then
            AddAnimation(layer)
          end
          if type(layer.moving_frame) == "string" then
            AddMovingFrame(layer)
          end
        else
          S.layers[#S.layers + 1] = layer
        end
      end
    end
    return S.layers
  end

  -- Saved rarity -> the frame group the engine draws it with (CMND_VRFW_RARITY_FRAMES: value, frame, value, frame, ...).
  local function Frames()
    if S.frames == nil then
      local answer = Pack(VRFW.host.command(Cmd.VRFW_RARITY_FRAMES))
      local frames = {}
      for i = 1, answer.n - 1, 2 do
        if type(answer[i]) == "number" and type(answer[i + 1]) == "number" then
          frames[answer[i]] = answer[i + 1]
        end
      end
      S.frames = frames
    end
    return S.frames
  end

  -- The effective rarity table as two sets: the saved rarities it replaces and the rarities they are used as.
  local function Flattening()
    local facts = Facts()
    local memo = facts ~= nil and facts.flattening or nil
    if memo ~= nil then
      return memo
    end
    memo = {used = {}, target = {}, any = false}
    for rarity in pairs(Frames()) do
      local used = VRFW.host.command(Cmd.VRFW_RARITY_USED, rarity)
      if type(used) == "number" and used ~= rarity then
        memo.used[rarity] = used
        memo.target[used] = true
        memo.any = true
      end
    end
    if facts ~= nil then
      facts.flattening = memo
    end
    return memo
  end

  --- Advanced: True when the effective rarity table replaces `rarity` or uses it in place of another one.
  function S.rarity_flattened(rarity)
    local flattening = Flattening()
    if rarity == ANY_RARITY then
      return flattening.any
    end
    return type(rarity) == "number" and (flattening.used[rarity] ~= nil or flattening.target[rarity] == true)
  end

  --- Advanced: The rarity a saved rarity is used as (the effective rarity table), or the rarity itself.
  function S.effective_rarity(rarity)
    return Flattening().used[rarity] or rarity
  end

  -- True when `layer` holds for a card of `rarity` (ANY_RARITY: for some rarity).
  local function Holds(layer, rarity)
    if layer.rarity == FLATTENED_RARITIES then
      return S.rarity_flattened(rarity)
    end
    return true
  end

  -- The value the highest layer holding for `rarity` gives to a scalar property, or to `key` of a keyed one.
  local function Value(rarity, property, key)
    for _, layer in ipairs(Layers() or {}) do
      local value = layer[property]
      if key ~= nil and type(value) == "table" then
        value = value[key]
      elseif key ~= nil then
        value = nil
      end
      if value ~= nil and Holds(layer, rarity) then
        return value
      end
    end
    return nil
  end

  --- Advanced: True when some layer changes the look of a card of `rarity`.
  function S.styles(rarity)
    for _, layer in ipairs(Layers() or {}) do
      if Holds(layer, rarity) then
        return true
      end
    end
    return false
  end

  -- Card facts: rarity and position.

  local function StatusRarity(hdl)
    return Fact("rarity", hdl, function()
      local rarity = VRFW.host.command(Cmd.CHARA_STATUS, hdl, STATUS_RARITY_FIELD)
      return type(rarity) == "number" and rarity or nil
    end)
  end

  local function ParamRarity(param)
    return Fact("param_rarity", param, function()
      local first, second = VRFW.host.command(CHARA_INFO, param, PARAM_RARITY_FIELD)
      if not first then
        return nil
      end
      if type(second) == "number" then
        return second
      end
      return type(first) == "number" and first or nil
    end)
  end

  local function SavedRarity(hdl, param)
    if hdl ~= nil then
      return StatusRarity(hdl)
    elseif param ~= nil then
      return ParamRarity(param)
    end
    return nil
  end

  local function IsId(value)
    return type(value) == "number" and value ~= 0
  end

  -- A card given as a status handle or as a table of card fields: handle, param id, rarity, slot position bits.
  local function CardFields(card)
    if type(card) == "number" then
      return card, nil, nil, nil
    end
    if type(card) ~= "table" then
      return nil, nil, nil, nil
    end
    local hdl = card.charaStHdl or card.hdl
    local param = card.charaParamId or card.param
    return IsId(hdl) and hdl or nil, IsId(param) and param or nil, card.rarity, card.overwritePosType
  end

  -- The card skins: handle -> the rarity whose retail look the card wears (CMND_VRFW_CARD_SKIN_LOOKS); none online.
  local function SkinLooks()
    local online = rawget(VRFW, "online_play")
    if type(online) == "function" and online() == true then
      return nil
    end
    local memo = S.skins
    if memo ~= nil and memo.fresh and Facts() ~= nil then
      return memo.map
    end
    memo = memo or {version = nil, map = {}, fresh = false}
    local version, map = VRFW.host.command(Cmd.VRFW_CARD_SKIN_LOOKS, memo.version)
    if type(map) == "table" then
      memo.map = map
    end
    memo.version = version
    memo.fresh = true
    S.skins = memo
    return memo.map
  end

  --- Advanced: The rarity whose retail look the card behind status handle `hdl` wears as a card skin; nil = none.
  function S.skin_look(hdl)
    if not IsId(hdl) then
      return nil
    end
    local looks = SkinLooks()
    local look = looks ~= nil and looks[hdl] or nil
    return type(look) == "number" and look or nil
  end

  --- Advanced: The rarity value the owned card behind status handle `hdl` is drawn in now: the look
  --- VRFW.card_style.in_look asks for while it runs, else the card skin he wears; nil = his own look. No handle (a card
  --- drawn by param id off the player's own side) is no owned card: nil.
  function S.drawn_look(hdl)
    if not IsId(hdl) then
      return nil
    end
    local asked = S.asked_look
    if asked ~= nil then
      return asked.look or nil
    end
    return S.skin_look(hdl)
  end

  --- Advanced: Runs fn(...) with every owned card it draws in the look of rarity value `look` (a card skin's look; nil or
  --- false = the card's own look, whatever skin he wears) instead of the skin he wears: the card commands draw that
  --- look's frame and its rarity frame effect. Answers fn's results. Call only from a menu callback.
  function S.in_look(look, fn, ...)
    local previous = S.asked_look
    S.asked_look = {look = type(look) == "number" and look or false}
    local results = table.pack(pcall(fn, ...))
    S.asked_look = previous
    if not results[1] then
      error(results[2], 0)
    end
    return table.unpack(results, 2, results.n)
  end

  local function TypeOfSlotBits(bits)
    if type(bits) ~= "number" or bits <= 0 then
      return nil
    end
    for _, pair in ipairs(SLOT_POSITION_BITS) do
      local bit = pair[1]
      if bits % (bit + bit) >= bit then
        return pair[2]
      end
    end
    return nil
  end

  -- The player's own position type, kept as a card fact (a bank fill asked it of every card again: 2-3 status
  -- commands each, owner log 2026-12-03).
  local function OwnType(hdl, param)
    local rows = type(VRFW.ui_plates) == "table" and VRFW.ui_plates.header_row or nil
    if type(rows) ~= "table" then
      return nil
    end
    if hdl ~= nil then
      return Fact("position", hdl, function()
        local ok, positionType = pcall(rows.natural_type, hdl)
        return ok and positionType or nil
      end)
    end
    return Fact("param_position", param, function()
      local ok, positionType = pcall(rows.param_type, param)
      return ok and positionType or nil
    end)
  end

  --- Advanced: The rarity a card is saved with: the one its fields give, else the one of its handle or param id.
  function S.card_rarity(card)
    local hdl, param, rarity = CardFields(card)
    if hdl == nil and param == nil then
      return nil
    end
    if type(rarity) ~= "number" or rarity == 0 then
      rarity = SavedRarity(hdl, param)
    end
    return rarity
  end

  --- Advanced: The position type a card is drawn for: its formation slot's, else the player's own; nil when unknown.
  function S.card_position_type(card)
    local hdl, param, _, slotBits = CardFields(card)
    if hdl == nil and param == nil then
      return nil
    end
    local slotType = TypeOfSlotBits(slotBits)
    if slotType ~= nil then
      return slotType
    end
    return OwnType(hdl, param)
  end

  -- The rarity of a card some layer restyles, nil for a card that keeps its retail look.
  local function StyledRarity(card)
    local rarity = S.card_rarity(card)
    if rarity ~= nil and S.styles(rarity) then
      return rarity
    end
    return nil
  end

  -- The card commands: the frame group a card is drawn with.

  local function FrameOfRarity(rarity)
    return Frames()[rarity]
  end

  -- The sprites of a rarity sprite family (`format` takes the frame group) -> the saved rarity each one is drawn for.
  local function RaritySprites(format)
    local sprites = {}
    for rarity, frame in pairs(Frames()) do
      sprites[Crc(string.format(format, frame))] = rarity
    end
    return sprites
  end

  local function Ready()
    if S.named then
      return true
    end
    S.named = true
    S.STATUS_TEXTURE = Crc("#/menu/00_soccer/soccer11/soccer11_04/<LG>/soccer11_04.g4tx")
    S.STATUS_SLOT = Crc("status_chr_base01_s01")
    S.PERSONAL_TEXTURE = Crc("#/menu/102_team/team11/team11_01/team11_01.g4tx")
    S.PERSONAL_SLOT = Crc("status_chr_plate01_01")
    S.TITLE_TEXTURE = Crc(TITLE_ATLAS)
    S.CARD_TEXTURE = Crc("#/menu/102_team/team00/team00_01/<LG>/team00_01.g4tx")
    S.BASE_LARGE_SLOT, S.BASE_SMALL_SLOT = Crc(ANIMATED_MESHES.large), Crc(ANIMATED_MESHES.small)
    S.SPIRIT_TEXTURE = Crc("#/menu/20_cmn/cmn01/cmn01_07/cmn01_07.g4tx")
    S.DROP_ROW_TEXTURE = Crc("#/menu/10_win/win05/win05_38/<LG>/win05_38.g4tx")
    S.DROP_BAND_SLOT = Crc("list_drop_chr_rarity01")
    S.STATUS_RARITY_PLATES = RaritySprites(STATUS_PLATE_FORMAT)
    S.PERSONAL_RARITY_PLATES = RaritySprites("status_chr_plate01_%02d")
    S.RARITY_TITLES = RaritySprites(TITLE_FORMAT)
    for element = 1, ELEMENT_TITLE_COUNT do
      S.RARITY_TITLES[Crc(string.format(ELEMENT_TITLE_FORMAT, element))] = ELEMENT_TITLE_RARITY
    end
    S.SPIRIT_SLOTS, S.SPIRIT_RARITY_SPRITES = {}, {}
    for part, format in pairs(SPIRIT_PARTS) do
      S.SPIRIT_SLOTS[Crc(string.format(format, 1))] = part
      S.SPIRIT_RARITY_SPRITES[part] = RaritySprites(format)
    end
    S.FORMATION_LAYERS = {}
    for _, name in ipairs(FORMATION_LAYER_NAMES) do
      S.FORMATION_LAYERS[Crc(name)] = true
    end
    S.DIRECTOR_ABILITY, S.MANAGER_ABILITY = Crc(DIRECTOR_ABILITY), Crc(MANAGER_ABILITY)
    return true
  end

  local function FrameSprites(frame)
    local sprites = S.frame_sprites[frame]
    if sprites == nil then
      sprites = {}
      for _, mesh in ipairs(CARD_MESHES) do
        sprites[#sprites + 1] = {Crc(mesh[1]), Crc(string.format(mesh[2], frame))}
      end
      S.frame_sprites[frame] = sprites
    end
    return sprites
  end

  local function SwapCardFrame(raw, layer, idx, frame)
    for _, pair in ipairs(FrameSprites(frame)) do
      pcall(raw, Cmd.SET_SPRITE, layer, S.CARD_TEXTURE, pair[2], pair[1], 0, idx or 0)
    end
  end

  local function CardKey(layer, idx)
    return tostring(layer) .. ":" .. tostring(idx or 0)
  end

  -- The card (chara param id) a card command drew: its param id, else the card of its status handle.
  local function DrawnCard(hdl, param)
    if IsId(param) then
      return Unsigned(param)
    end
    if not IsId(hdl) then
      return nil
    end
    return Fact("card", hdl, function()
      local card = VRFW.host.command(Cmd.CHARA_STATUS, hdl, VRFW.chara_status.CARD)
      return IsId(card) and Unsigned(card) or nil
    end)
  end

  -- The frame group of a card's own rarity when it is not the frame of its saved value and that rarity applies now
  -- (CMND_VRFW_CARD_FILTER_CARD_FRAME: the creator's rarity, else the one whose `cells` hold on the card); nil = none.
  -- Asked on each draw, not kept: the answer follows the mode running.
  local function OwnFrame(card)
    local hdl, param = CardFields(card)
    local id = DrawnCard(hdl, param)
    if id == nil then
      return nil
    end
    local ok, frame = pcall(VRFW.host.command, Cmd.VRFW_CARD_FILTER_CARD_FRAME, id)
    return ok and type(frame) == "number" and frame > 0 and frame or nil
  end

  -- The saved player a card drawn by param id on `layer` stands for, or nil. Only a layer the screen declares as the
  -- player's own side (VRFW.own_side_card_layers: a team the player plays drawn by param id, the Chronicle VS screen's
  -- own team) has one: the saved player of that param id wearing a skin, whose skin and board role the card takes. A
  -- rival, a preview or a list keeps its own look. Kept per answer of the skin looks; with no skin worn it asks nothing.
  local function OwnSideOwner(layer, param)
    local own = rawget(VRFW, "own_side_card_layers")
    if type(own) ~= "table" or own[layer] ~= true or not IsId(param) then
      return nil
    end
    local looks = SkinLooks()
    if looks == nil or next(looks) == nil then
      return nil
    end
    local memo = S.skin_owners
    if memo == nil or memo.looks ~= looks then
      memo = {looks = looks, by_card = {}}
      for hdl in pairs(looks) do
        local card = DrawnCard(hdl, nil)
        if card ~= nil then
          memo.by_card[card] = hdl
        end
      end
      S.skin_owners = memo
    end
    return memo.by_card[Unsigned(param)]
  end

  -- After a card command drew on (layer, idx): the instance cycles its card's frame animation, or stops cycling one.
  local function TrackAnimation(layer, idx, hdl, param)
    if next(S.animations) == nil then
      return
    end
    local key = CardKey(layer, idx)
    local animation = S.animations[DrawnCard(hdl, param) or 0]
    if animation == nil then
      S.animated[key] = nil
      return
    end
    S.animated[key] = {layer = layer, idx = idx or 0, animation = animation, shown = nil}
  end

  -- Once per menu frame: each animated card instance shows the picture of the clock; one whose layer closed is forgotten.
  local function AnimateFrames()
    if next(S.animated) == nil or not Ready() then
      return
    end
    local now = VRFW.host.command(Cmd.VRFW_CLOCK_MS)
    if type(now) ~= "number" then
      return
    end
    for key, card in pairs(S.animated) do
      local animation = card.animation
      local picture = math.floor(now / animation.frame_ms) % animation.frames + 1
      if card.shown ~= picture then
        if VRFW.host.menu_command(Cmd.IS_OPEN_LAYER, card.layer, card.idx) ~= true then
          S.animated[key] = nil
        else
          card.shown = picture
          pcall(VRFW.host.menu_command, Cmd.SET_SPRITE, card.layer, S.CARD_TEXTURE, animation.large[picture],
            S.BASE_LARGE_SLOT, 0, card.idx)
          pcall(VRFW.host.menu_command, Cmd.SET_SPRITE, card.layer, S.CARD_TEXTURE, animation.small[picture],
            S.BASE_SMALL_SLOT, 0, card.idx)
        end
      end
    end
  end

  -- A card on the pitch or the bench of a formation: it takes the position of its slot.
  local function IsFormationCard(layer)
    return S.FORMATION_LAYERS[layer] == true
      or (type(VRFW.formation_card_extra) == "table" and VRFW.formation_card_extra[layer] == true)
  end

  local function HasAbility(hdl, ability)
    if not IsId(hdl) then
      return false
    end
    return Fact("ability", tostring(hdl) .. ":" .. tostring(ability), function()
      local found, has = VRFW.host.command(HAS_ABILITY, hdl, ability)
      return found ~= false and has == true
    end) == true
  end

  local function StaffRole(coach, manager, hdl)
    if coach == true then
      return "coach"
    elseif manager == true then
      return "manager"
    elseif HasAbility(hdl, S.DIRECTOR_ABILITY) then
      return "coach"
    elseif HasAbility(hdl, S.MANAGER_ABILITY) then
      return "manager"
    end
    return nil
  end

  --- Advanced: The staff role of a card's data: "coach" (chara_param flag_37), "manager" (flag_38), nil for a player
  --- card. `card` is a status handle or a table of card fields (charaStHdl / charaParamId). A staff card is drawn as the
  --- game's staff card of that role everywhere but on a player place of a team (docs/framework/card-style.md «Staff
  --- cards»), whatever badge he wears.
  function S.staff_role(card)
    local hdl, param = CardFields(card)
    local id = DrawnCard(hdl, param)
    if id == nil then
      return nil
    end
    -- VRFW.character is a script VM table: a menu VM asks the script VM (CMND_VRFW_CARD_STAFF_ROLE)
    return Fact("staff_role", id, function()
      return VRFW.host.command(Cmd.VRFW_CARD_STAFF_ROLE, id)
    end) or nil
  end

  -- The team slot of a team set's member (TEAM_SET_MEMBER field), and its playing team.
  local MEMBER_SLOT_FIELD, PLAYING_TEAM = 1, 0

  -- True when saved player `hdl` stands on a starter place (a slot below the starter count) of the team set in use
  -- (VRFW.team_loadout_setup.playing_set: the team a lineup shows, else the active one). Asked at a plate fill, never kept:
  -- a lineup moves players without a menu change.
  local function PlaysAsStarter(hdl)
    local setup = VRFW.team_loadout_setup
    local set = type(setup) == "table" and setup.playing_set() or nil
    local members = set ~= nil and setup.members(set) or nil
    if members == nil then
      return false
    end
    for i, member in ipairs(members) do
      if member == hdl then
        local ok, slot = VRFW.host.command(Cmd.TEAM_SET_MEMBER, set, PLAYING_TEAM, i - 1, MEMBER_SLOT_FIELD)
        return ok == true and type(slot) == "number" and slot >= 0 and slot < VRFW.team_slots().STARTER_COUNT
      end
    end
    return false
  end

  --- Advanced: The staff role the player header of saved player `hdl` shows: his card's (S.staff_role), except while he
  --- plays as a starter of the team set in use, where his header shows the player he plays as, like his pitch card
  --- (owner 2026-12-09). Nil for a player. Call only from a menu callback.
  function S.header_staff_role(hdl)
    local role = S.staff_role(hdl)
    if role == nil or PlaysAsStarter(hdl) then
      return nil
    end
    return role
  end

  -- After a fill that drew a card as the coach card because of its data: the nodes the game's own coach fill hides, so
  -- the card is the game's coach card (a caller that sends the coach flag hides them itself).
  local function HideCoachNodes(raw, layer, idx)
    for _, node in ipairs(COACH_HIDDEN_NODES) do
      pcall(raw, Cmd.NODE_VISIBLE, layer, Crc(node), false, idx or 0)
    end
  end

  -- The coach / manager flags a card command draws a card with, and whether they changed: the caller's when it gives
  -- one (a badge, a staff slot) or when the card stands on a player place of a team (a formation layer's card that is
  -- not a bench card: the game draws it as the player he plays as there); else the role of the card's data.
  local function StaffFlags(card, layer, coach, manager, mainMember)
    if coach == true or manager == true or (IsFormationCard(layer) and mainMember ~= false) then
      return coach, manager, false
    end
    local role = S.staff_role(card)
    if role == nil then
      return coach, manager, false
    end
    return role == "coach", role == "manager", true
  end

  -- The layer key of a card's position; an unknown position takes the layers' `unknown_position`.
  local function PositionKey(rarity, positionType)
    return POSITION_KEYS[positionType or -1] or Value(rarity, "unknown_position")
  end

  --- Advanced: The card frame group NN (icon_chr_base01_lNN) a player card is drawn with while it wears the look of
  --- rarity `look` (a card skin's rarity value); with no look, his own: the frame of his own rarity when it is not the
  --- one of his saved value (OwnFrame), else the layers' frame of his position when some layer restyles his rarity,
  --- else the frame of his saved rarity. Nil when unknown.
  function S.look_frame(card, look)
    if look ~= nil then
      return FrameOfRarity(look)
    end
    local own = OwnFrame(card)
    if own ~= nil then
      return own
    end
    local rarity = S.card_rarity(card)
    if rarity == nil then
      return nil
    end
    if S.styles(rarity) then
      local key = PositionKey(rarity, S.card_position_type(card))
      local frame = key ~= nil and Value(rarity, "frame", key) or nil
      if frame ~= nil then
        return frame
      end
    end
    return FrameOfRarity(rarity)
  end

  --- Advanced: The card frame group NN (icon_chr_base01_lNN) a player card is drawn with: the frame of the skin he
  --- wears, else his own (S.look_frame); nil when unknown.
  function S.card_frame(card)
    return S.look_frame(card, S.skin_look((CardFields(card))))
  end

  --- Advanced: The game's rarity title of the look of rarity value `look` (a card skin's look): its atlas path and its
  --- sprite name (gtxt_rarity01_<frame>) and the sprite's own size in px; nil when the look has no frame. Call only from a menu callback.
  function S.look_title(look)
    local frame = type(look) == "number" and FrameOfRarity(look) or nil
    if frame == nil then
      return nil
    end
    return TITLE_ATLAS, string.format(TITLE_FORMAT, frame), TITLE_WIDTH, TITLE_HEIGHT
  end

  --- Advanced: Runs fn(...) with the card styles off: the sprites it sends are the game's own (a look's retail title or
  --- plate, as a skin draws it); answers fn's results. Call only from a menu callback.
  function S.retail(fn, ...)
    S.skin_depth = S.skin_depth + 1
    local results = table.pack(pcall(fn, ...))
    S.skin_depth = S.skin_depth - 1
    if not results[1] then
      error(results[2], 0)
    end
    return table.unpack(results, 2, results.n)
  end

  --- Advanced: Runs fn(...) with every card style off, card commands included: a card is drawn with the rarity its
  --- caller gives (a stored record's own rarity, as the hidden card box shows it); answers fn's results. Call only from
  --- a menu callback.
  function S.stored(fn, ...)
    S.stored_depth, S.skin_depth = S.stored_depth + 1, S.skin_depth + 1
    local results = table.pack(pcall(fn, ...))
    S.stored_depth, S.skin_depth = S.stored_depth - 1, S.skin_depth - 1
    if not results[1] then
      error(results[2], 0)
    end
    return table.unpack(results, 2, results.n)
  end

  -- The rarity argument that makes the engine draw the frame the layers give the card; nil = the retail frame.
  local function StyledRarityArgument(card, layer, coach, manager, hdl)
    if S.stored_depth > 0 then
      return nil
    end
    -- A look is sent as its own rarity value: the engine takes the frame group AND the rarity frame effect from it
    -- (Fabled 8: frame group 10 and the effects ega1450a_1 / _3 hung on the card; 9, its frame minus one, draws
    -- frame group 10 with no effect: docs/framework/card-skins.md «Drawing»).
    local look = S.drawn_look(hdl)
    if look ~= nil and FrameOfRarity(look) ~= nil and StaffRole(coach, manager, hdl) == nil then
      return look
    end
    -- A card whose own rarity draws another frame than its saved value (a rarity told by the card's cells) is sent as
    -- that frame minus one, as the layers' frames are; a coach or manager keeps the staff frame.
    local own = StaffRole(coach, manager, hdl) == nil and OwnFrame(card) or nil
    if own ~= nil then
      return own - 1
    end
    local rarity = StyledRarity(card)
    if rarity == nil then
      return nil
    end
    local role = StaffRole(coach, manager, hdl)
    local frame = role ~= nil and Value(rarity, "frame", role) or nil
    if frame == nil then
      if not IsFormationCard(layer) then
        card.overwritePosType = nil
      end
      local key = PositionKey(rarity, S.card_position_type(card))
      frame = key ~= nil and Value(rarity, "frame", key) or nil
    end
    return frame ~= nil and frame - 1 or nil
  end

  -- The rarity value a card command drew a card with: the one sent, else the caller's, else the card's saved one.
  local function DrawnRarity(card, sentRarity)
    local rarity = sentRarity
    if type(rarity) ~= "number" or rarity == 0 then
      rarity = card.rarity
    end
    if type(rarity) ~= "number" or rarity == 0 then
      rarity = SavedRarity(card.charaStHdl, card.charaParamId) or rarity
    end
    return type(rarity) == "number" and rarity or nil
  end

  local function DrawnFrame(card, sentRarity)
    local rarity = DrawnRarity(card, sentRarity)
    return rarity ~= nil and FrameOfRarity(rarity) or nil
  end

  -- After a card command drew on (layer, idx): a card a layer gives a moving frame shows it on the mesh of its size, as
  -- the engine does for its avatars' cards. A card drawn at the engine's Basara rarity keeps the Basara frame the engine
  -- drew; any other card keeps what the engine drew (no moving frame, or its own).
  local function ShowMovingFrame(raw, layer, idx, card, sentRarity, big)
    if next(S.moving_frames) == nil then
      return
    end
    local sprite = S.moving_frames[DrawnCard(card.charaStHdl, card.charaParamId) or 0]
    if sprite == nil or DrawnRarity(card, sentRarity) == ENGINE_BASARA_RARITY then
      return
    end
    if big == nil then
      big = CARD_DEFAULTS[CARD_SIZE_ARGUMENT]
    end
    idx = idx or 0
    pcall(raw, Cmd.SET_MESH_VISIBLE, layer, SpriteId(MOVING_FRAME_MESHES.large), big == true, idx)
    pcall(raw, Cmd.SET_MESH_VISIBLE, layer, SpriteId(MOVING_FRAME_MESHES.small), big ~= true, idx)
    pcall(raw, Cmd.SET_SPRITE, layer, S.CARD_TEXTURE, SpriteId(sprite), SpriteId(MOVING_FRAME_SLOT), 0, idx)
  end

  -- A card instance a leader fill left with the staff frame gets the frame of the card now drawn on it.
  local function UndoStaffSwap(raw, layer, idx, card, sentRarity)
    local key = CardKey(layer, idx)
    if not S.staff_swapped[key] then
      return
    end
    S.staff_swapped[key] = nil
    local frame = DrawnFrame(card, sentRarity)
    if frame ~= nil then
      SwapCardFrame(raw, layer, idx, frame)
    end
  end

  -- A starter card of a formation layer sent with no slot position bits falls back to the player's own position (the
  -- game shows no position badge then): logged once per layer, so a team whose formation answers no bits shows up.
  local slotless_told = {}
  local function TellSlotless(layer, param, mainMember)
    if mainMember == false or slotless_told[layer] or not IsFormationCard(layer) then
      return
    end
    slotless_told[layer] = true
    VRFW.logger.new("VRFW.card_style")("formation card with no slot position bits: layer", layer, "card", param,
      "(drawn by the player's own position)")
  end

  local function CardCommand(raw, id, ...)
    local args = Pack(...)
    local card = {rarity = args[CARD_RARITY_ARGUMENT], overwritePosType = args[CARD_SLOT_ARGUMENT]}
    if TypeOfSlotBits(card.overwritePosType) == nil then
      TellSlotless(args[1], args[3], args[CARD_MAIN_MEMBER_ARGUMENT])
    end
    -- A card by param id carries no saved player: only on a layer of the player's own side it takes the skin and board
    -- role of his saved player of that character (OwnSideOwner); a rival of the same character never does.
    local hdl = nil
    if id == CARD_BY_STATUS then
      card.charaStHdl = args[3]
      hdl = args[3]
    else
      card.charaParamId = args[3]
      hdl = OwnSideOwner(args[1], args[3])
    end
    local coach, manager, staffed = StaffFlags(card, args[1], args[CARD_COACH_ARGUMENT], args[CARD_MANAGER_ARGUMENT],
      args[CARD_MAIN_MEMBER_ARGUMENT])
    local rarity = StyledRarityArgument(card, args[1], coach, manager, hdl)
    local result
    if rarity == nil and not staffed then
      result = Pack(pcall(raw, id, ...))
    else
      local count = args.n
      local last = staffed and CARD_MANAGER_ARGUMENT or CARD_RARITY_ARGUMENT
      for i = count + 1, staffed and LAST_STAFF_DEFAULTED_ARGUMENT or LAST_DEFAULTED_ARGUMENT do
        args[i] = CARD_DEFAULTS[i]
      end
      if rarity ~= nil then
        args[CARD_RARITY_ARGUMENT] = rarity
      end
      if staffed then
        args[CARD_COACH_ARGUMENT], args[CARD_MANAGER_ARGUMENT] = coach, manager
        if count >= CARD_PLAYER_UNIFORM_ARGUMENT then
          args[CARD_PLAYER_UNIFORM_ARGUMENT] = false
        end
      end
      if count < last then
        count = last
      end
      result = Pack(pcall(raw, id, table.unpack(args, 1, count)))
    end
    if result[1] then
      if staffed and coach then
        HideCoachNodes(raw, args[1], args[2])
      end
      UndoStaffSwap(raw, args[1], args[2], card, rarity)
      TrackAnimation(args[1], args[2], card.charaStHdl, card.charaParamId)
      ShowMovingFrame(raw, args[1], args[2], card, rarity, args[CARD_SIZE_ARGUMENT])
    end
    return Finish(result)
  end

  local function TableCardCommand(raw, id, ...)
    local given = ...
    if type(given) ~= "table" then
      return raw(id, ...)
    end
    local card = {charaStHdl = given.charaStHdl, charaParamId = given.charaParamId, rarity = given.rarity,
      overwritePosType = given.overwritePosType}
    local hdl = IsId(given.charaStHdl) and given.charaStHdl or OwnSideOwner(given.layerName, given.charaParamId)
    local coach, manager, staffed = StaffFlags(card, given.layerName, given.isForceLeader, given.isManager,
      given.isMainMember)
    local rarity = StyledRarityArgument(card, given.layerName, coach, manager, hdl)
    local givenRarity, givenCoach, givenManager, givenUniform = given.rarity, given.isForceLeader, given.isManager,
      given.isForcePlayerUniform
    if rarity ~= nil then
      given.rarity = rarity
    end
    if staffed then
      given.isForceLeader, given.isManager, given.isForcePlayerUniform = coach, manager, false
    end
    local result = Pack(pcall(raw, id, ...))
    -- the caller's table back as it gave it
    given.rarity, given.isForceLeader, given.isManager = givenRarity, givenCoach, givenManager
    given.isForcePlayerUniform = givenUniform
    if result[1] then
      if staffed and coach then
        HideCoachNodes(raw, given.layerName, given.layerIdx)
      end
      UndoStaffSwap(raw, given.layerName, given.layerIdx, card, rarity)
      TrackAnimation(given.layerName, given.layerIdx, card.charaStHdl, card.charaParamId)
      ShowMovingFrame(raw, given.layerName, given.layerIdx, card, rarity, given.isBigCardType)
    end
    return Finish(result)
  end

  local function LeaderCommand(raw, id, ...)
    local result = Pack(pcall(raw, id, ...))
    local frame = result[1] and Value(ANY_RARITY, "frame", "coach") or nil
    if result[1] then
      local layer, idx = ...
      S.animated[CardKey(layer, idx)] = nil
    end
    if frame ~= nil then
      local layer, idx = ...
      SwapCardFrame(raw, layer, idx, frame)
      S.staff_swapped[CardKey(layer, idx)] = true
    end
    return Finish(result)
  end

  -- The sprite swaps: plates, rarity title and spirit icon.

  local function PlatePosition()
    if S.plate_position ~= nil then
      return S.plate_position or nil
    end
    return S.last_position
  end

  -- The plate sprite the layers give for the position of the plate being filled; `plain` when it is unknown.
  local function PlateSprite(rarity, property, plain)
    if not S.styles(rarity) then
      return nil
    end
    local key = POSITION_KEYS[PlatePosition() or -1]
    local name = key ~= nil and Value(rarity, property, key) or nil
    return name ~= nil and SpriteId(name) or plain
  end

  local function SpiritSprite(rarity, part)
    local set = Value(rarity, "spirit_set", PositionKey(rarity, S.spirit_position) or "")
    return set ~= nil and Crc(string.format(SPIRIT_PARTS[part], set)) or nil
  end

  local function SwapTarget(texture, sprite, slot)
    if S.skin_depth > 0 then
      return nil
    end
    if texture == S.STATUS_TEXTURE and slot == S.STATUS_SLOT and S.STATUS_RARITY_PLATES[sprite] ~= nil then
      return PlateSprite(S.STATUS_RARITY_PLATES[sprite], "status_plate", S.STATUS_SLOT)
    elseif texture == S.PERSONAL_TEXTURE and slot == S.PERSONAL_SLOT and S.PERSONAL_RARITY_PLATES[sprite] ~= nil then
      return PlateSprite(S.PERSONAL_RARITY_PLATES[sprite], "personal_plate", S.PERSONAL_SLOT)
    elseif texture == S.TITLE_TEXTURE and S.RARITY_TITLES[sprite] ~= nil then
      local name = Value(S.RARITY_TITLES[sprite], "title_sprite")
      return name ~= nil and SpriteId(name) or nil
    elseif texture == S.SPIRIT_TEXTURE and S.SPIRIT_SLOTS[slot] ~= nil then
      local part = S.SPIRIT_SLOTS[slot]
      local rarity = S.SPIRIT_RARITY_SPRITES[part][sprite]
      return rarity ~= nil and SpiritSprite(rarity, part) or nil
    end
    return nil
  end

  local function SwapCommand(raw, id, ...)
    local args = Pack(...)
    local target = SwapTarget(args[2], args[3], args[4])
    if target == nil then
      return raw(id, ...)
    end
    args[3] = target
    return raw(id, table.unpack(args, 1, args.n))
  end

  local HANDLERS = {[CARD_BY_STATUS] = CardCommand, [CARD_BY_PARAM] = CardCommand, [CARD_BY_TABLE] = TableCardCommand,
    [LEADER_BY_SOCCER_HANDLE] = LeaderCommand, [LEADER_OF_TEAM] = LeaderCommand, [Cmd.SET_SPRITE] = SwapCommand}

  -- The game's plate functions: the plate's position while it is filled, its rarity and its title.

  local function StatusType(hdl)
    return S.card_position_type({charaStHdl = hdl})
  end

  local function ParamType(param)
    return S.card_position_type({charaParamId = param})
  end

  local PLATE_HANDLE_ARGUMENT = 3   -- a plate function's status handle / param id, unless its entry names another

  local PLATE_FUNCTIONS = {
    {name = "UpdateCharaStatusPlateInfoByCharaStHdl", position = StatusType, rarity_argument = 8,
      title_rarity = "GetCharaStatusRarity", staff = "arguments"},
    {name = "UpdateCharaStatusPlateInfoByCharaStHdlUseAttributeBg", position = StatusType, rarity_argument = 8,
      title_rarity = "GetCharaStatusRarity"},
    {name = "UpdateCharaStatusPlateInfoByCharaParamId", position = ParamType, rarity_argument = 7,
      title_rarity = "GetCharaParamRarity", staff = "position_mesh"},
    {name = "UpdateCharaStatusPlateInfoByCharaId", rarity_argument = 8},
    -- SwapPersonalPlateTexture(hdl, layer, inst): the personal plate (team11_01) of an owned player, in the look he wears
    {name = "SwapPersonalPlateTexture", position = StatusType, handle_argument = 1},
    {name = "SwapPersonalPlateTextureByCharaParamId"},
  }

  -- A plate of a staff card's data is the game's staff plate wherever it is drawn (the player page, the bank, the album):
  -- a fill by handle takes the role as its coach / manager arguments (a caller's own role is kept; none while he plays as
  -- a starter of the team set in use: S.header_staff_role); a fill by param id,
  -- which has none, answers the role so the position badge goes after it, as the game's staff plate has none.
  local function StaffPlate(entry, args, card)
    if entry.staff == "arguments" then
      if args[PLATE_COACH_ARGUMENT] == true or args[PLATE_MANAGER_ARGUMENT] == true then
        return nil
      end
      local role = S.header_staff_role(card)
      if role ~= nil then
        args[PLATE_COACH_ARGUMENT], args[PLATE_MANAGER_ARGUMENT] = role == "coach", role == "manager"
        if args.n < PLATE_MANAGER_ARGUMENT then
          args.n = PLATE_MANAGER_ARGUMENT
        end
      end
      return nil
    elseif entry.staff == "position_mesh" and IsId(card) then
      return S.staff_role({charaParamId = card})
    end
    return nil
  end

  -- The rarity a plate is filled with: a restyled rarity is drawn as the rarity it is used as.
  local function PlateRarity(rarity)
    if S.styles(rarity) then
      return S.effective_rarity(rarity)
    end
    return rarity
  end

  local function HeaderRow()
    local ui = VRFW.ui_plates
    local row = type(ui) == "table" and ui.header_row or nil
    if type(row) == "table" and type(row.without_title) == "function" and type(row.RARITY) == "table" then
      return row
    end
    return nil
  end

  local function TitleRemoved(entry, args)
    if entry.title_rarity == nil then
      return false
    end
    local rarity = args[entry.rarity_argument]
    if type(rarity) ~= "number" then
      local query = rawget(_ENV, entry.title_rarity)
      if type(query) ~= "function" then
        return false
      end
      local ok, value = pcall(query, args[3])
      rarity = ok and value or nil
    end
    return type(rarity) == "number" and Value(rarity, "title_sprite") ~= nil
  end

  local function PlateFill(entry)
    return function(original)
      return function(...)
        local args = Pack(...)
        local previousPosition, previousDepth = S.plate_position, S.plate_depth
        local card = args[entry.handle_argument or PLATE_HANDLE_ARGUMENT]
        local staffRole = StaffPlate(entry, args, card)
        if entry.position ~= nil then
          local ok, positionType = pcall(entry.position, card)
          S.plate_position = (ok and positionType ~= nil) and positionType or false
        end
        local index = entry.rarity_argument
        local look = entry.position == StatusType and S.drawn_look(card) or nil
        local titleOff = look == nil and TitleRemoved(entry, args)
        if index ~= nil and type(args[index]) == "number" then
          args[index] = look or PlateRarity(args[index])
        end
        local previousSkin, previousLook = S.skin_depth, S.plate_look
        if look ~= nil then
          S.skin_depth, S.plate_look = previousSkin + 1, look
        end
        S.plate_depth = previousDepth + 1
        local result
        local row = titleOff and HeaderRow() or nil
        if row ~= nil then
          result = Pack(row.without_title(original, table.unpack(args, 1, args.n)))
          VRFW.host.menu_command(Cmd.SET_MESH_VISIBLE, args[1], row.RARITY.MESH, false, args[2] or 0)
        else
          result = Pack(pcall(original, table.unpack(args, 1, args.n)))
        end
        local rows = staffRole ~= nil and result[1] and type(VRFW.ui_plates) == "table" and VRFW.ui_plates.header_row
        if type(rows) == "table" then
          VRFW.host.menu_command(Cmd.SET_MESH_VISIBLE, args[1], rows.POS, false, args[2] or 0)   -- the position badge
        end
        S.plate_position, S.plate_depth = previousPosition, previousDepth
        S.skin_depth, S.plate_look = previousSkin, previousLook
        return Finish(result)
      end
    end
  end

  -- The game's rarity queries: they tell the position of the plate about to be drawn, and answer the drawn rarity inside a fill.
  local function RarityQuery(ownType)
    return function(original)
      return function(key, ...)
        local ok, positionType = pcall(ownType, key)
        S.last_position = ok and positionType or nil
        if S.plate_depth > 0 then
          if S.skin_depth > 0 then
            return S.plate_look
          end
          return PlateRarity(original(key, ...))
        end
        return original(key, ...)
      end
    end
  end

  -- MENU_DEF.SetupSpritIcon(layer, idx, chara, rarity, ...): the spirit icon takes the position of the spirit's card.
  local function SpiritFill(original)
    return function(...)
      local args = Pack(...)
      local previous = S.spirit_position
      local positionType = nil
      if IsId(args[3]) then
        local param = VRFW.host.command(Cmd.GET_SPIRIT_CHARA_PARAM_ID, args[3], args[4] or 0)
        if IsId(param) then
          positionType = ParamType(param)
        end
      end
      S.spirit_position = positionType
      local result = Pack(pcall(original, ...))
      S.spirit_position = previous
      return Finish(result)
    end
  end

  --- Advanced: Paints the band of a drop list row for the position of the dropped player; true when painted.
  function S.paint_drop_band(layer, instance, chara, rarity)
    if not IsId(chara) or type(rarity) ~= "number" or not Ready() or not S.styles(rarity) then
      return false
    end
    local card = VRFW.host.command(Cmd.GET_SPIRIT_CHARA_PARAM_ID, chara, rarity)
    local key = IsId(card) and POSITION_KEYS[S.card_position_type({charaParamId = card, rarity = rarity}) or -1] or nil
    local band = key ~= nil and Value(rarity, "drop_band", key) or nil
    if band == nil then
      return false
    end
    return (pcall(VRFW.host.real_menu_command, Cmd.SET_SPRITE, layer, S.DROP_ROW_TEXTURE, SpriteId(band),
      S.DROP_BAND_SLOT, 0, instance))
  end

  -- True while the drop list redraws its focused row once after a tab change (the flag of the vrfw_drop_list graft).
  local function FocusedRowRedrawn()
    local list = rawget(VRFW, "drop_list")
    return type(list) == "table" and list.forced == true
  end

  -- UpdateListItem_DropChara(layer, instance, dirty, focused, chara, _, _, rarity, ...): the retail row repaints its band
  -- when dirty, and on the focused row after a tab change; the row clears that flag, so it is read before the row runs.
  local function DropRowFill(original)
    return function(layer, instance, dirty, focused, chara, a6, a7, rarity, ...)
      local redrawn = dirty or (focused and FocusedRowRedrawn())
      local result = Pack(original(layer, instance, dirty, focused, chara, a6, a7, rarity, ...))
      if redrawn then
        pcall(S.paint_drop_band, layer, instance, chara, rarity)
      end
      return table.unpack(result, 1, result.n)
    end
  end

  -- Wraps a game function of this script once; one the script has not defined yet is wrapped at the next try.
  local function WrapOnce(name, make)
    if not S.wrapped[name] and VRFW.host.wrap(name, make, {id = HOOK_OWNER .. "." .. name}) == true then
      S.wrapped[name] = true
    end
  end

  local function WrapGameFunctions()
    for _, entry in ipairs(PLATE_FUNCTIONS) do
      WrapOnce(entry.name, PlateFill(entry))
    end
    WrapOnce("MENU_DEF.SetupSpritIcon", SpiritFill)
    WrapOnce("GetCharaStatusRarity", RarityQuery(StatusType))
    WrapOnce("GetCharaParamRarity", RarityQuery(ParamType))
    WrapOnce("UpdateListItem_DropChara", DropRowFill)
  end

  -- Install: the command hooks sit closest to the game, so every other hook sees the card as its caller sent it.

  local function CommandUnder(nxt, handled)
    return function(id, ...)
      if id == handled then
        return nxt(id, ...)
      end
      return VRFW.host.real_menu_command(id, ...)
    end
  end

  local function MenuFilter(nxt, ...)
    local id = ...
    local handler = HANDLERS[id]
    if handler ~= nil and Ready() then
      return handler(CommandUnder(nxt, id), ...)
    end
    return nxt(...)
  end

  -- The animated card frames step once per frame after the menu's Step (the menu's own script stem, as face icons do).
  local function HookAnimationStep()
    local script = type(VRFW.patch) == "table" and VRFW.patch.script or nil
    local stem = type(script) == "string" and script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "") or nil
    if type(stem) == "string" and type(VRFW.host.on) == "function" then
      -- frame-calls: animated card frames: one VRFW_CLOCK_MS a frame while an animated card is drawn, sprites set
      -- only when its picture changes; with no animated card it calls nothing
      VRFW.host.on(stem, "Step", {id = "VRFW.card_style_frames", phase = "after", fn = AnimateFrames})
    end
  end

  -- A skin command of this VM (wear, unlock) forgets the kept looks; a wear that went through (true) tells the
  -- look listeners (S.on_look_change) with the card's handle. Hooked once, by the attach or the first listener.
  local function HookSkinCommands()
    if S.skin_hooked then
      return
    end
    S.skin_hooked = true
    VRFW.host.hook_command(SKIN_COMMANDS, function(nxt, id, handle, ...)
      local result = Pack(nxt(id, handle, ...))
      Forget()
      if id == Cmd.VRFW_CARD_SKIN_WEAR and result[1] == true then
        for owner, fn in pairs(S.look_listeners) do
          local ok, err = pcall(fn, handle)
          if not ok then
            VRFW.host.command(Cmd.VRFW_LOG, HOOK_OWNER, "look listener " .. tostring(owner) .. " failed: " .. tostring(err))
          end
        end
      end
      return table.unpack(result, 1, result.n)
    end, HOOK_OWNER .. ".skins")
  end

  --- Advanced: Runs fn(handle) each time a card skin wear of this menu VM (the card skin screen's pick, run by the
  --- screen that opened it) changed the look of the owned card behind status handle `handle`: a screen that draws
  --- that card or its player header draws it again there, on the event (no per-frame check). One fn per owner; fn nil
  --- drops it. Call only from a menu callback.
  function S.on_look_change(owner, fn)
    S.look_listeners[owner] = fn
    if fn ~= nil then
      HookSkinCommands()
    end
  end

  --- Internal: At the first menu command of a VM whose script draws cards (088_card_style_attach.lua): the card
  --- commands are hooked and the game functions (the ones defined after the patch files loaded too) are wrapped, with
  --- or without a declared layer (staff cards are drawn as the game's staff cards in every such VM).
  function S.attach()
    if Layers() ~= nil then
      local ids = {}
      for id in pairs(HANDLERS) do
        ids[#ids + 1] = id
      end
      VRFW.host.hook_command(ids, MenuFilter, HOOK_OWNER, {menu = true, priority = VRFW.host.INNERMOST})
      HookSkinCommands()
      pcall(WrapGameFunctions)
      if next(S.animations) ~= nil then
        HookAnimationStep()
      end
    end
  end

  -- The player header's pieces (functions a header's extension points name).

  --- Advanced: Paints the header band (layer, inst) of the player behind status handle `hdl`: the band of the look he is
  --- drawn in (VRFW.card_style.drawn_look: the card skin he wears, or the look VRFW.card_style.in_look asks for), else
  --- the status plate the layers give his position; true when painted. Every screen that draws the player header paints
  --- its band through this one path, after the plate fill (docs/framework/card-style.md «Player header»).
  function S.header_band(layer, inst, hdl)
    if not IsId(hdl) or Layers() == nil or not Ready() then
      return false
    end
    local look = S.drawn_look(hdl)
    if look ~= nil then
      -- The look's own band, past the sprite swap filter: whether the plate fill ran inside a skinned fill or not
      -- (until 2026-12-07 a skinned card answered false here and the band fell to his saved rarity, which the filter
      -- turned into the position colour: the skill board's header lost the worn look's band, owner report).
      local frame = FrameOfRarity(look)
      if frame == nil then
        return false
      end
      return (pcall(VRFW.host.real_menu_command, Cmd.SET_SPRITE, layer, S.STATUS_TEXTURE,
        Crc(string.format(STATUS_PLATE_FORMAT, frame)), S.STATUS_SLOT, 0, inst or 0))
    end
    local rarity = StyledRarity(hdl)
    local key = rarity ~= nil and POSITION_KEYS[S.card_position_type(hdl) or -1] or nil
    local plate = key ~= nil and Value(rarity, "status_plate", key) or nil
    if plate == nil then
      return false
    end
    -- the band is not a rarity plate: past the sprite swap filter
    return (pcall(VRFW.host.real_menu_command, Cmd.SET_SPRITE, layer, S.STATUS_TEXTURE, SpriteId(plate), S.STATUS_SLOT, 0,
      inst or 0))
  end

  -- The key and the provider of the rarity a saved rarity value is; false when the mods removed it, nil when unknown.
  local function RarityKey(rarity)
    local index = VRFW.host.command(Cmd.VRFW_RARITY_OF_CARD, rarity, 0)
    if type(index) ~= "number" then
      return nil
    elseif index < 0 then
      return false
    end
    local key, _, _, provider = VRFW.host.command(Cmd.VRFW_REG_GET, RARITY_REGISTRY, index)
    if type(key) ~= "string" or key == "" then
      return nil
    end
    return key, provider
  end

  local function Lists(names, wanted)
    for _, name in ipairs(names) do
      if name == wanted then
        return true
      end
    end
    return false
  end

  -- False when a layer in force keeps the header title to a list of game rarities that leaves `rarity` out.
  local function HeaderKeepsTitle(rarity)
    local key, provider, asked = nil, nil, false
    for _, layer in ipairs(Layers() or {}) do
      local titled = layer.header_title_rarities
      if type(titled) == "table" and Holds(layer, ANY_RARITY) then
        if not asked then
          key, provider = RarityKey(rarity)
          asked = true
        end
        if key == false then
          return false
        elseif key == nil then
          return true
        elseif provider == GAME_PROVIDER and not Lists(titled, key) then
          return false
        end
      end
    end
    return true
  end

  --- Advanced: False when the layers take the rarity title off the player's header; true otherwise.
  function S.header_shows_rarity(hdl)
    if not IsId(hdl) or Layers() == nil then
      return true
    end
    if S.drawn_look(hdl) ~= nil then
      return true
    end
    local rarity = S.card_rarity(hdl)
    if rarity == nil then
      return true
    end
    return Value(rarity, "title_sprite") == nil and HeaderKeepsTitle(rarity)
  end
end
