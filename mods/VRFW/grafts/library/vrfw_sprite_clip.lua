-- Advanced: VRFW sprite:clip
-- A bar drawn from ONE sprite whose shown length is cut in the loaded atlas (docs/framework/sprite-clip.md): the
-- command CMND_VRFW_SPRITE_CLIP writes the sprite's rectangle, the caller sets the sprite again when it changed and
-- draws its quad `fraction` of the whole width. A command runs only when the shown pixels change. Each bar owner makes
-- its own clipper (VRFW.sprite_clip.new()), so one owner's restore never touches another's cuts. The whole rectangle
-- comes back with clipper:restore_all() (the bar's layer closed) and, in the loader, when the menu script's Lua state
-- closes.
-- Engine calls only inside the functions (nothing at chunk load).
if VRFW.sprite_clip == nil then
  local Clip = {}
  VRFW.sprite_clip = Clip
  local WHOLE = -1
  local Clipper = {}
  Clipper.__index = Clipper

  --- Advanced: A new clipper: the sprites one bar owner cuts (per atlas and sprite: keep, name, whole px, px shown now).
  function Clip.new()
    return setmetatable({kept = {}}, Clipper)
  end

  local function key(atlas, sprite)
    return atlas .. ":" .. sprite
  end

  -- One command; the whole width (px), or nil when the loader refused (it wrote the reason in loader.log).
  local function command(k, px)
    local whole = VRFW.host.command(VRFW.commands.VRFW_SPRITE_CLIP, k.atlas, k.sprite, px, k.keep, k.name)
    if type(whole) ~= "number" then
      return nil
    end
    return whole
  end

  --- Advanced: Shows `share` (0..1) of sprite `sprite` (crc) of atlas `atlas` (crc). `o.keep` = "left" or "right": the end that stays (the bar grows from it); `o.lead` / `o.tail` = px of the art before the bar's first part (at the kept end) and after its last part (at the other end); `o.name` names the sprite in error lines. A share above 0 always shows a part, one below 1 never the whole bar. Returns the shown fraction of the sprite's whole width, whether its rectangle changed (set the sprite again then) and the shown px, or nil when the sprite cannot be cut.
  function Clipper:set(atlas, sprite, share, o)
    local kept = self.kept
    local id = key(atlas, sprite)
    local k = kept[id]
    if k == nil then
      k = {atlas = atlas, sprite = sprite, keep = o.keep == "right" and 1 or 0, name = o.name or id}
      k.whole = command(k, WHOLE)
      if k.whole == nil then
        return nil
      end
      k.px = k.whole
      kept[id] = k
    end
    local lead, tail, whole = o.lead or 0, o.tail or 0, k.whole
    local px = whole
    if share <= 0 then
      px = 0
    elseif share < 1 then
      local span = math.max(1, whole - lead - tail)
      px = math.min(whole - tail - 1, math.max(lead + 1, lead + math.floor(share * span + 0.5)))
    end
    if px == k.px then
      return px / whole, false, px
    end
    if command(k, px) == nil then
      kept[id] = nil
      return nil
    end
    k.px = px
    return px / whole, true, px
  end

  --- Advanced: Puts back the whole rectangle of every sprite this clipper cut (call it when the bar's layer closes).
  function Clipper:restore_all()
    local kept = self.kept
    for id, k in pairs(kept) do
      if k.px ~= k.whole then
        command(k, WHOLE)
      end
      kept[id] = nil
    end
  end

  --- Advanced: Forgets what this clipper knows of the sprites of atlas `atlas` (crc), with no command: call it when the atlas arrived again, whose new data holds every rectangle whole.
  function Clipper:forget(atlas)
    local kept = self.kept
    for id, k in pairs(kept) do
      if k.atlas == atlas then
        kept[id] = nil
      end
    end
  end
end
