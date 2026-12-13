-- vrfw: order = 400
-- Item sprites: the declared VRFW.Item.Sprite rules, one winner per item kind or per item (docs/framework/item-sprites.md).

local D = VRFW.declarations

local info, warn = VRFW.logger("item_sprites")

-- The native answer table of the hook ItemIconSprite (Features/Inventory/Code/item_sprites.toml): { item category, item sub-kind } -> crc32(sprite name).
local SPRITE_TABLE = "Item.Sprite"
-- The native answer table of the per-item hooks (Features/Inventory/Code/item_sprites.toml): item id -> crc32(sprite name).
local ITEM_TABLE = "Item.SpriteByItem"
-- The per-item hooks, installed only when a mod declares a per-item sprite.
local ITEM_HOOKS = { "ItemSprites.IconRequest", "ItemSprites.IconComposite" }

-- the rule's target: ("item", item id) or ("kind", "category:sub-kind"), or nil + why
local function targets(d)
  local v = d.v
  local by_kind = v.item_category ~= nil or v.item_sub ~= nil
  if v.items ~= nil then
    if by_kind then return nil, "items and item_category / item_sub both given" end
    if #v.items == 0 then return nil, "items is empty" end
    local out = {}
    for _, id in ipairs(v.items) do out[#out + 1] = { kind = "item", key = id, label = string.format("item 0x%08X", id) } end
    return out
  end
  if v.item_category == nil or v.item_sub == nil then return nil, "neither items nor item_category + item_sub" end
  return { { kind = "kind", key = string.format("%d:%d", v.item_category, v.item_sub), label = string.format("item category %d sub-kind %d", v.item_category, v.item_sub),
    category = v.item_category, sub = v.item_sub } }
end

-- the winning declaration of each target: the higher `priority`, then the later declaration
local function winners(decls)
  local won = {}
  for _, d in ipairs(decls) do
    local list, why = targets(d)
    if list == nil then
      warn(string.format("%s: %s: left out", d.where, why))
    else
      local priority = math.floor(tonumber(d.v.priority) or 0)
      for _, t in ipairs(list) do
        local id = t.kind .. ":" .. tostring(t.key)
        local current = won[id]
        if current == nil or priority >= current.priority then
          if current ~= nil and current.sprite ~= d.v.sprite then
            warn(string.format("%s: %s was declared by %s: %s wins (priority %d >= %d)", d.key, t.label, current.key, d.key, priority, current.priority))
          end
          won[id] = { target = t, sprite = d.v.sprite, priority = priority, key = d.key }
        else
          warn(string.format("%s: %s stays declared by %s (priority %d > %d)", d.key, t.label, current.key, current.priority, priority))
        end
      end
    end
  end
  return won
end

-- writes one winner into its native table: true, or false after a warning
local function set(rule)
  local t = rule.target
  local ok, err
  if t.kind == "item" then
    ok, err = pcall(VRFW.native.table_set, ITEM_TABLE, t.key, VRFW.crc32(rule.sprite))
  else
    ok, err = pcall(VRFW.native.table_set, SPRITE_TABLE, { t.category, t.sub }, VRFW.crc32(rule.sprite))
  end
  if not ok then warn(string.format("%s: %s: %s keeps the game's icon", rule.key, tostring(err), t.label)) end
  return ok
end

-- Installs the per-item hooks; true when every hook is installed.
local function apply_item_hooks()
  for _, name in ipairs(ITEM_HOOKS) do
    local ok, done, e = pcall(VRFW.hook.apply, name)
    if not (ok and done == true) then
      warn(string.format("hook %s not installed (%s): the declared items keep the game's icon", name, tostring(ok and e or done)))
      return false
    end
  end
  return true
end

local function start()
  local schema, why = D.schema("VRFW.Item.Sprite")
  if not schema then
    warn(why .. ": every item keeps the game's icon")
    return
  end
  local rules = winners(D.load(schema, warn))
  local per_item = false
  for _, rule in pairs(rules) do
    if rule.target.kind == "item" then per_item = true end
  end
  local item_hooks = per_item and apply_item_hooks()
  local parts = {}
  for _, rule in pairs(rules) do
    if (rule.target.kind == "kind" or item_hooks) and set(rule) then
      parts[#parts + 1] = string.format("%s (%s -> %s)", rule.key, rule.target.label, rule.sprite)
    end
  end
  if #parts == 0 then
    info("off: no mod declares an item sprite")
  else
    table.sort(parts)
    info("on: " .. table.concat(parts, ", "))
  end
end

start()
