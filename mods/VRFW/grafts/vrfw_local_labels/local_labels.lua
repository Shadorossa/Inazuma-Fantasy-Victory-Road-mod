-- The labels of the people of a local multiplayer match: instance n of each of the two layers is person n + 1, a
-- badge in the person's colour and the name J1, J2, ... on it, placed over the head of the player that person moves
-- (VRFW.player_head), or over the game's face bubble when one is there.
-- An include patch runs before the menu's own patch files, so VRFW.host and VRFW.commands are read at call time and the
-- wrap is queued.
@EARLY_WRAP@
local LocalLabels = {
  PLATE = @crc:vrfw_local_label_plate@,
  NAME = @crc:vrfw_local_label_name@,
  ATLAS = "#/menu/220_img/vrfw_local_people/vrfw_local_people.g4tx",
  BADGE = @crc:vrfw_local_badge@,
  NAME_SPRITE = "vrfw_local_name_%d",
  -- the game's face bubbles: the controlled player's and the rival's
  FACES = { @crc:soccer02_22_chara_face_balloon@, @crc:soccer02_22_chara_face_balloon_enemy@ },
  FEED = "VRFW.local_people",
  TAG = "vrfw_local_labels",
  NUMBERS = { "badge_size", "lift", "face_radius", "face_gap" },
  config = nil,       -- [config.local_people], read at the first label
  listened = false,
  men = {},           -- person -> the handle of their player
  shown = {},         -- person -> true while the label is on screen
  ready = false,      -- both layers are open and every instance has its look
  failed = false,     -- a failed frame was logged
}

function LocalLabels.menu(...)
  return VRFW.host.menu_command(...)
end

function LocalLabels.show(person, on)
  if LocalLabels.shown[person] == on then
    return
  end
  LocalLabels.shown[person] = on
  LocalLabels.menu(VRFW.commands.SET_LAYER_VISIBLE, LocalLabels.PLATE, person - 1, on)
  LocalLabels.menu(VRFW.commands.SET_LAYER_VISIBLE, LocalLabels.NAME, person - 1, on)
end

-- The feed's delivery: person, handle, person, handle, ... (nothing = no labels).
function LocalLabels.heard(...)
  local values, men = { ... }, {}
  for i = 1, #values - 1, 2 do
    men[values[i]] = values[i + 1]
  end
  LocalLabels.men = men
end

function LocalLabels.read_config()
  local config = {}
  for _, name in ipairs(LocalLabels.NUMBERS) do
    config[name] = VRFW.host.config("VRFW", "local_people." .. name, "number")
  end
  return config
end

-- The badge in the person's colour, their name and the size of both.
function LocalLabels.dress(person)
  local kit, i = VRFW.screen_kit, person - 1
  local rgb, atlas = VRFW.local_people.colour(person), VRFW.crc32(LocalLabels.ATLAS)
  local name = VRFW.crc32(string.format(LocalLabels.NAME_SPRITE, person))
  LocalLabels.menu(kit.C.SPRITE, LocalLabels.PLATE, atlas, LocalLabels.BADGE, kit.QUAD_SLOT, 0, i)
  kit.tint(LocalLabels.PLATE, i, rgb[1], rgb[2], rgb[3])
  LocalLabels.menu(kit.C.SPRITE, LocalLabels.NAME, atlas, name, kit.QUAD_SLOT, 0, i)
  local scale = LocalLabels.config.badge_size / kit.QUAD_SIDE
  LocalLabels.menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, LocalLabels.PLATE, scale, scale, 1, i)
  LocalLabels.menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, LocalLabels.NAME, scale, scale, 1, i)
end

-- The badge's centre (x, y) moved over a face bubble on screen that it would touch.
function LocalLabels.clear_of_faces(x, y)
  local c = LocalLabels.config
  local reach = c.face_radius + c.badge_size / 2
  for _, face in ipairs(LocalLabels.FACES) do
    if VRFW.host.layers.open(face) == true and LocalLabels.menu(VRFW.commands.IS_LAYER_VISIBLE, face, 0) == true then
      local fx, fy = LocalLabels.menu(VRFW.commands.GET_LAYER_LOCAL_POS, face, 0)
      if type(fx) == "number" and type(fy) == "number" and math.abs(x - fx) < reach and math.abs(y - fy) < reach then
        x, y = fx, fy + reach + c.face_gap
      end
    end
  end
  return x, y
end

-- One frame of a person's label: over the head, hidden while the player is off camera.
function LocalLabels.follow(person, handle)
  local x, y = VRFW.player_head(handle)
  if x == nil then
    LocalLabels.show(person, false)
    return
  end
  local c = LocalLabels.config
  x, y = LocalLabels.clear_of_faces(x, y + c.lift + c.badge_size / 2)
  LocalLabels.menu(VRFW.commands.SET_LAYER_LOCAL_POS, LocalLabels.PLATE, x, y, 0, person - 1)
  LocalLabels.menu(VRFW.commands.SET_LAYER_LOCAL_POS, LocalLabels.NAME, x, y, 0, person - 1)
  LocalLabels.show(person, true)
end

-- Opens both layers; true once they are open and loaded and every instance has its look, hidden.
function LocalLabels.open()
  for _, layer in ipairs({ LocalLabels.PLATE, LocalLabels.NAME }) do
    if VRFW.host.layers.open(layer) ~= true then
      LocalLabels.ready, LocalLabels.shown = false, {}
      LocalLabels.menu(VRFW.commands.OPEN_LAYER_ARRAY, layer)
      return false
    end
  end
  if LocalLabels.ready then
    return true
  end
  if LocalLabels.menu(VRFW.commands.IS_LOADING_LAYER, LocalLabels.PLATE) == true
    or LocalLabels.menu(VRFW.commands.IS_LOADING_LAYER, LocalLabels.NAME) == true then
    return false
  end
  LocalLabels.config = LocalLabels.config or LocalLabels.read_config()
  for person = 1, VRFW.host.layers.count(LocalLabels.PLATE) do
    LocalLabels.dress(person)
    LocalLabels.show(person, false)
  end
  LocalLabels.ready = true
  return true
end

function LocalLabels.step()
  if not LocalLabels.listened then
    LocalLabels.listened = true
    if not VRFW.menu_event.listen(LocalLabels.FEED, LocalLabels.TAG, LocalLabels.heard) then
      VRFW.logger.new(LocalLabels.TAG)("no menu feed reaches this menu: no labels here")
    end
  end
  for person, on in pairs(LocalLabels.shown) do
    if on and LocalLabels.men[person] == nil then
      LocalLabels.show(person, false)
    end
  end
  if next(LocalLabels.men) == nil or not LocalLabels.open() then
    return
  end
  for person, handle in pairs(LocalLabels.men) do
    LocalLabels.follow(person, handle)
  end
end

-- frame-calls: per label on screen the player's head (two commands), the two face bubbles and two places; nothing without a local multiplayer
-- match. A failure is logged once and the match goes on.
wrap_when_hosted("PostStep", function(retail)
  return function(...)
    local result = table.pack(retail(...))
    local ok, problem = pcall(LocalLabels.step)
    if not ok and not LocalLabels.failed then
      LocalLabels.failed = true
      VRFW.logger.new(LocalLabels.TAG)("step failed:", tostring(problem))
    end
    return table.unpack(result, 1, result.n)
  end
end, { id = LocalLabels.TAG .. ".PostStep" })
