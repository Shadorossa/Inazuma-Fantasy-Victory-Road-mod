-- The 3D model view (player page, album, team editor) plays a card's framework menu pose from the menu motion table (docs/framework/menu-pose.md §5).
local MenuPose = {
  TABLE_MOTION = VRFW.commands.GET_CHARA_MENU_MOTION,   -- CMND_GET_CHARA_MENU_MOTION(id, column) -> motion hash
  IS_CLIP = VRFW.commands.VRFW_MENU_POSE_IS_CLIP,       -- CMND_VRFW_MENU_POSE_IS_CLIP(hash) -> true for a framework clip
  MENU_COLUMN = 0,   -- the table's first data column, motionNameCrc (the menus' pose; retail default: the plain idle)
  MENU_COLUMN_NAME = "motionNameCrc",
  STATUS = VRFW.commands.CHARA_STATUS,   -- CMND_CHARA_STATUS(handle, field)
  STATUS_CARD_FIELD = VRFW.chara_status.CARD,   -- the card (chara param id) of a status handle
  NORMAL_FORM_FIELD = 1,                 -- the view's kind for the normal form (CHARA_STATUS field 1, the character id)
  LOG_TAG = "VRFW menu_pose",
}

-- The script runs again at every 3D view: what lasts the session (the wrappers' record, the log and the view's state)
-- is kept here, so a view only checks its wrappers and refreshes its handlers (this load's functions).
local View = VRFW.menu_pose_view
if View == nil then
  View = {
    ours = setmetatable({}, { __mode = "k" }),   -- the wrappers this patch set (weak keys)
    wraps = {},              -- [global name] = "wrapped" or why not
    log = nil,
    set_motion_add = nil,    -- the retail SetMotionAdd under the wrapper
    added = nil,             -- { motion, args, swapped } of the last SetMotionAdd since the last build, nil when none
    current = nil,           -- { id (the key asked), clip, game_motion } of the model the view built last
    handlers = {},           -- [global name] = this load's handler, which the wrapper calls
  }
  VRFW.menu_pose_view = View
end

local function pose_log()
  View.log = View.log or VRFW.logger.new(MenuPose.LOG_TAG)
  return View.log
end

local function id_text(value)
  if value == nil then
    return "none"
  end
  return type(value) == "number" and VRFW.ids.hex_text(value) or tostring(value)
end

-- The framework clip the menu motion table gives key `id` (a card or a character) (nil when none), and what the table and the framework answered.
local function read_framework_clip(id)
  if type(id) ~= "number" or id == 0 then
    return nil, "no character id (" .. tostring(id) .. ")"
  end
  local asked = "table key " .. id_text(id) .. " column " .. MenuPose.MENU_COLUMN_NAME
  local ok, motion = VRFW.host.try_menu_command(MenuPose.TABLE_MOTION, id, MenuPose.MENU_COLUMN)
  if not ok then
    return nil, asked .. ": call failed: " .. tostring(motion)
  end
  if type(motion) ~= "number" or motion == 0 then
    return nil, asked .. ": no motion (" .. tostring(motion) .. ")"
  end
  local answered = asked .. " answers " .. id_text(motion)
  local known, is_clip = VRFW.host.try_command(MenuPose.IS_CLIP, motion)
  if not known then
    return nil, answered .. ", CMND_VRFW_MENU_POSE_IS_CLIP failed: " .. tostring(is_clip)
  end
  if is_clip ~= true then
    return nil, answered .. ", not a framework clip (IS_CLIP " .. tostring(is_clip) .. ")"
  end
  return motion, answered .. ", a framework clip"
end

-- The answers of read_framework_clip per key (card or character): the table and the clips do not change while the view is up, and the
-- view builds the same character again at every form or page change.
local clip_answers = {}

local function framework_clip(id)
  local known = clip_answers[id]
  if known == nil then
    local clip, how = read_framework_clip(id)
    known = { clip = clip, how = how }
    if type(id) == "number" and id ~= 0 then clip_answers[id] = known end
  end
  return known.clip, known.how
end

-- The table key the view's model asks with: the card of the shown player (its pose is per card), else the id the view
-- passes (a transformation's character, or a model shown without a player).
local function pose_key(kind, id)
  local handle = _ENV["g_modelCharaHdl"]
  if kind ~= MenuPose.NORMAL_FORM_FIELD or type(handle) ~= "number" or handle == 0 then
    return id, "character"
  end
  local ok, card = VRFW.host.try_menu_command(MenuPose.STATUS, handle, MenuPose.STATUS_CARD_FIELD)
  if not ok or type(card) ~= "number" or card == 0 then
    return id, "character (no card: " .. tostring(card) .. ")"
  end
  return card, "card"
end

-- Adds `motion` with the arguments of the screen's call `call` through the retail SetMotionAdd.
local function add_motion(motion, call)
  local set = View.set_motion_add or SetMotionAdd
  if type(set) == "function" then
    set(motion, table.unpack(call.args, 1, call.args.n))
  end
end

-- True when global function `fn` is one of this patch's wrappers, or sits on one through recorded wrappers.
local function wrapped_by_us(fn)
  local seen = {}
  local wrapper_of = VRFW.host.wrapper_of or {}
  while type(fn) == "function" and not seen[fn] do
    if View.ours[fn] then
      return true
    end
    seen[fn] = true
    fn = wrapper_of[fn]
  end
  return false
end

-- Global `name` calls View.handlers[name](previous, ...): chained once (VRFW.host.chain records it); a load that finds the
-- wrapper in place only sets its handler.
local function chain_once(name, handler)
  View.handlers[name] = handler
  local current = _ENV[name]
  if type(current) ~= "function" then
    View.wraps[name] = name .. " is not defined in this script"
    return
  end
  if wrapped_by_us(current) then
    View.wraps[name] = "wrapped"
    return
  end
  local ok, why = VRFW.host.chain(name, function(previous)
    local wrapper = function(...)
      return View.handlers[name](previous, ...)
    end
    View.ours[wrapper] = true
    return wrapper
  end)
  View.wraps[name] = ok and "wrapped" or tostring(why)
  pose_log().once("chain " .. name, name .. ": " .. View.wraps[name])
end

chain_once("ChangeCharaModel", function(change, ...)
  pose_log().once("wraps", "model view up: GetUseMotionName", View.wraps.GetUseMotionName, "SetMotionAdd", View.wraps.SetMotionAdd)
  change(...)
  -- It ran to its end (it yields while the model's files load): whoever waits for this model asks for it now.
  if IsCompleteCharaModelSetUp() then
    VRFW.menu_event.emit(VRFW.menu_event.MODEL_BUILT)
  end
end)

chain_once("SetMotionAdd", function(retail_set_motion_add, motion, ...)
  View.set_motion_add = retail_set_motion_add
  View.added = { motion = motion, args = table.pack(...), swapped = false }
  local current = View.current
  -- After a build, the game's own stand for a character with a framework clip becomes the clip (undone at the next build of another character).
  if current ~= nil and current.clip ~= nil and motion == current.game_motion then
    View.added.swapped = true
    pose_log().once("swap " .. id_text(current.id), "key " .. id_text(current.id) .. ": stand " .. id_text(motion) .. " added after the build: clip " .. id_text(current.clip) .. " added instead")
    return retail_set_motion_add(current.clip, ...)
  end
  return retail_set_motion_add(motion, ...)
end)

-- Called by the build right before it plays the base motion and then the added one; logs one decision line per key and outcome.
chain_once("GetUseMotionName", function(use_motion_name, kind, id, ...)
  local game_motion = use_motion_name(kind, id, ...)
  local added_now = View.added
  View.added = nil
  local key, key_kind = pose_key(kind, id)
  local clip, how = framework_clip(key)
  View.current = { id = key, clip = clip, game_motion = game_motion }
  local added_motion = added_now ~= nil and added_now.motion or nil
  local request = "model view: character " .. id_text(id) .. ", kind " .. tostring(kind) .. ", asks with the " .. key_kind .. " " .. id_text(key) .. ", game motion " .. id_text(game_motion)
    .. ", stand added before the build " .. id_text(added_motion) .. "; " .. how
  if clip == nil then
    if added_now ~= nil and added_now.swapped then
      add_motion(added_now.motion, added_now)
    end
    pose_log().once("kept " .. id_text(key), request .. " -> game pose kept")
    return game_motion
  end
  -- The game's own stand added for the build would replace the clip: the build adds the clip instead.
  local replaced = added_now ~= nil and added_motion == game_motion
  if replaced then
    add_motion(clip, added_now)
  end
  pose_log().once("clip " .. id_text(key) .. tostring(replaced), request .. " -> plays clip " .. id_text(clip) .. (replaced and " (added stand replaced by the clip)" or " (no stand to replace)"))
  return clip
end)
