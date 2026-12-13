-- vrfw: order = 855
-- VRFW's scripts of the credits screen (docs/framework/credits-screen.md): `order` keeps the framework's one dispatch
-- order over all its script folders (docs/internal/scripts.md).
-- Credits, script side (docs/framework/credits-screen.md): the VRFW.Menu.CreditSection tabs and the VRFW.Menu.Credit
-- cards of the active mods, each card in the tab of each of its roles (and in its own `section`) in screen order, there
-- with the badge of that tab's role only (owner 2026-12-11: «Si tienen doble rol entonces salen en ambas páginas pero
-- solo un rol en la página correspondiente»), each tab with the icon of the first role that names it, its player to a card of the character index and its outfit to a uniform; and the layout of the credits screen
-- (VRFW's options.toml [config.credits_menu]).
-- Answered by CMND_VRFW_CREDITS_MENU.
--- Internal: The credits service of the script VM, answered by CMND_VRFW_CREDITS_MENU.
VRFW.credits = VRFW.credits or {}

local info, warn = VRFW.logger("credits")

-- The declaration types, and the section of VRFW's options.toml with the screen's layout and names.
local CARD_TYPE, SECTION_TYPE, ROLE_TYPE = "VRFW.Menu.Credit", "VRFW.Menu.CreditSection", "VRFW.Menu.CreditRole"
local NAME = "credits_menu"

local sections = nil            -- the tabs that hold cards, in screen order, each with its cards: read once

-- The picture of person `id` of mod `mod`: the one the line names, else the mod's own by its name ([config.credits_menu]
-- picture: {mod} and {id}).
local function picture_of(mod, id, named)
  if type(named) == "string" then return named end
  local words = { mod = mod:gsub("(%l)(%u)", "%1_%2"):lower(), id = id }
  return (tostring(VRFW.config(NAME, {}).picture or ""):gsub("{(%a+)}", words))
end

-- The sprite of a picture: the declared one, else the atlas file's own name (a [[VRFW.ImageSet]] picture's sprite).
local function sprite_of(atlas, sprite)
  if sprite ~= "" or atlas == "" then return sprite end
  return atlas:match("([^/]+)%.g4tx$") or ""
end

-- The declarations of `type_name` of the active mods ({ key, v } each); an empty list (logged) when the type is unknown.
local function declared(type_name)
  local schema, why = VRFW.declarations.schema(type_name)
  if not schema then
    warn(type_name .. ": no schema: " .. tostring(why))
    return {}
  end
  return VRFW.declarations.load(schema, warn)
end

-- The card (chara_param) a card's `player` shows: the main card of the character it names (a character key or a game
-- character id, VRFW.character); 0 for none, logged when the name is not empty.
local function player_card(key, player)
  if player == "" then return 0 end
  local ok, base = pcall(VRFW.character, player)
  if not ok or type(base) ~= "number" or base == 0 then
    warn(string.format("%s: player %q is no character of the index: no model", key, player))
    return 0
  end
  local okc, chara = pcall(VRFW.character.character, base)
  local card = okc and type(chara) == "table" and tonumber(chara.main_card) or 0
  if card == 0 then
    warn(string.format("%s: player %q (0x%08X) has no main card: no model", key, player, base))
  end
  return card
end

-- The uniform a card's `outfit` names: a uniform id as written, or the uniform of a kit item key (VRFW.kits.items);
-- nil for the player's own kit (empty) or an unknown outfit (logged).
local function outfit_uniform(key, outfit)
  if outfit == "" then return nil end
  local id = VRFW.ids.parse(outfit)
  if id ~= nil and id ~= 0 then return id end
  for _, kit in ipairs(VRFW.kits.items()) do
    if kit.key == outfit then return kit.uniform end
  end
  warn(string.format("%s: outfit %q is no kit item key or uniform id: the player's own kit", key, outfit))
  return nil
end

-- The key of declaration `d`: <mod>.<id>. The checked declaration's own `key` is built from a `name` field (the v1
-- key), and a card's `name` is its shown name, so neither type's key comes from there.
local function key_of(d)
  local id = d.v and d.v.id
  if type(d.mod) ~= "string" or type(id) ~= "string" or id == "" then return nil end
  return d.mod .. "." .. id
end

-- An [r, g, b] colour of 0..255 as the screen's 0..1 tint; nil when `c` is not three numbers.
local function tint_of(c)
  if type(c) ~= "table" or #c ~= 3 then return nil end
  local out = {}
  for i = 1, 3 do
    local n = tonumber(c[i])
    if n == nil then return nil end
    out[i] = math.max(0, math.min(255, n)) / 255
  end
  return out
end

-- The declared roles by key: { text, start, finish, icon_atlas, icon_sprite, section } each, and the same roles in
-- declaration order; a role with no name or no start colour is left out (logged).
local function read_roles()
  local roles, ordered = {}, {}
  for _, d in ipairs(declared(ROLE_TYPE)) do
    local v, key = d.v or {}, key_of(d)
    local start = tint_of(v.gradient_start)
    if key == nil then
      warn(string.format("%s: a credit role with no id: left out", tostring(d.where)))
    elseif type(v.text) ~= "string" or v.text == "" or start == nil then
      warn(string.format("%s: a credit role needs `text` and `gradient_start` = [r, g, b]: left out", key))
    else
      local icon = v.icon_atlas or ""
      local finish = tint_of(v.gradient_end)
      if finish == nil and type(v.gradient_end) == "table" and #v.gradient_end > 0 then
        warn(string.format("%s: gradient_end is no [r, g, b]: a plain badge", key))
      end
      local role = { text = v.text, start = start, finish = finish or start, icon_atlas = icon,
        icon_sprite = sprite_of(icon, v.icon_sprite or ""), section = v.section or "" }
      roles[key] = role
      ordered[#ordered + 1] = role
    end
  end
  return roles, ordered
end

-- The badges of a card's `roles` (keys of `roles`), in its order; an unknown key is left out (logged).
local function card_roles(key, names, roles)
  local out = {}
  for _, name in ipairs(type(names) == "table" and names or {}) do
    local r = roles[name]
    if r == nil then
      warn(string.format("%s: role %q is no VRFW.Menu.CreditRole: no badge for it", key, tostring(name)))
    else
      out[#out + 1] = r
    end
  end
  return out
end

-- The tabs a card shows in, each with the badge it wears there: the tab of each of its roles (that role's badge) and
-- its own `section` when it names one (the badge of its first role of that tab, else of its first role; none without
-- roles); each tab once, in the card's order. { { section, role } }
local function card_tabs(own_section, badges)
  local out, seen = {}, {}
  local function add(section, role)
    if section ~= "" and not seen[section] then
      seen[section] = true
      out[#out + 1] = { section = section, role = role }
    end
  end
  if own_section ~= "" then
    local role = badges[1]
    for _, r in ipairs(badges) do
      if r.section == own_section then role = r break end
    end
    add(own_section, role)
  end
  for _, r in ipairs(badges) do
    add(r.section, r)
  end
  return out
end

-- A before b: by order, then by `name` (case folded), then by key.
local function before(a, b)
  if a.order ~= b.order then return a.order < b.order end
  local na, nb = string.lower(a.name), string.lower(b.name)
  if na ~= nb then return na < nb end
  return a.key < b.key
end

-- The tabs that hold at least one card, by order then key, each with its cards by order then name.
local function read_sections()
  if sections ~= nil then return sections end
  sections = {}
  local by_key, list = {}, {}
  for _, d in ipairs(declared(SECTION_TYPE)) do
    local v, key = d.v or {}, key_of(d)
    if key == nil then
      warn(string.format("%s: a credit section with no id: left out", tostring(d.where)))
    elseif type(v.text) == "string" and v.text ~= "" then
      local s = { key = key, order = tonumber(v.order) or 1000, name = key, text = v.text, cards = {},
        icon_atlas = "", icon_sprite = "" }
      by_key[key] = s
      list[#list + 1] = s
    end
  end
  local roles, ordered = read_roles()
  -- a tab's icon: the icon of the first declared role that names the tab and has one
  for _, r in ipairs(ordered) do
    local s = by_key[r.section]
    if s ~= nil and s.icon_atlas == "" and r.icon_atlas ~= "" then
      s.icon_atlas, s.icon_sprite = r.icon_atlas, r.icon_sprite
    end
  end
  local cards, left_out = 0, 0
  for _, d in ipairs(declared(CARD_TYPE)) do
    local group = d.v or {}
    local badges = card_roles(tostring(key_of(d)), group.roles, roles)
    local tabs = card_tabs(type(group.section) == "string" and group.section or "", badges)
    for _, v in ipairs(group.people or {}) do
      if type(v.id) ~= "string" or type(v.name) ~= "string" or v.name == "" then
        warn(string.format("%s: a person needs `id` and `name`: left out", tostring(d.where)))
      else
        local key = d.mod .. "." .. v.id
        local atlas = picture_of(d.mod, v.id, v.picture)
        local base = { key = key, order = tonumber(group.order) or 1000, name = v.name, description = v.description or "",
          pfp_atlas = atlas, pfp_sprite = sprite_of(atlas, v.sprite or ""), card = player_card(key, v.player or ""),
          uniform = outfit_uniform(key, v.outfit or "") }
        local placed = 0
        for _, t in ipairs(tabs) do
          local s = by_key[t.section]
          if s == nil then
            warn(string.format("%s: section %q (its own or a role's) is no VRFW.Menu.CreditSection: not in that tab",
              key, t.section))
          else
            local card = {}
            for k, value in pairs(base) do card[k] = value end
            card.role = t.role
            s.cards[#s.cards + 1] = card
            placed = placed + 1
          end
        end
        if placed == 0 then
          left_out = left_out + 1
          if #tabs == 0 then
            warn(string.format("%s: no `section` and no role naming one: the card is left out", key))
          end
        else
          cards = cards + 1
        end
      end
    end
  end
  table.sort(list, before)
  for _, s in ipairs(list) do
    if #s.cards > 0 then
      table.sort(s.cards, before)
      sections[#sections + 1] = s
      if s.icon_atlas == "" then
        warn(string.format("%s: no role naming this tab has an icon: its tab shows its name", s.key))
      end
    end
  end
  info(string.format("%d card(s) in %d tab(s) of %d declared%s", cards, #sections, #list,
    left_out > 0 and string.format("; %d left out", left_out) or ""))
  return sections
end

--- CMND_VRFW_CREDITS_MENU() -> { layout = [config.credits_menu] of VRFW's options.toml, sections = { { key, text,
--- icon_atlas, icon_sprite, cards = { { name, role, description, pfp_atlas, pfp_sprite, card, uniform } } } } }: the
--- tabs that hold cards in screen order, each with its icon ("" = none: the tab shows its name); a person with several
--- roles is a card in the tab of each, its `role` = the badge of that tab's role { text, start, finish, icon_atlas,
--- icon_sprite } (start / finish = 0..1 tints; nil = no badge), `card` = the chara_param of its 3D player (0 = none)
--- and `uniform` = his kit (nil = his own).
function VRFW.credits.menu()
  local section = VRFW.config(NAME, {})
  return { layout = type(section) == "table" and section or {}, sections = read_sections() }
end
