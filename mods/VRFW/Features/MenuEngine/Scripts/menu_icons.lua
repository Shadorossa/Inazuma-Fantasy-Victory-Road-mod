-- vrfw: order = 520

MenuIcons = MenuIcons or {}

local _, warn = VRFW.logger("menu_icons")

local Id = VRFW.ids
local u32 = Id.unsigned
local crc = VRFW.crc32

local BY_NAME = {}                                              -- series name / alias -> { sheet, sprite }
local ROLES = { sheet = nil }                                   -- sheet + [role] = sprite name

-- the defaults table of the options files that holds the icons
local ICON_DEFAULTS = "menu_icons"

local function read()
  local files = VRFW.declarations.defaults(ICON_DEFAULTS)
  -- the framework's file first, then the mods' in load order (a later key wins)
  local ordered = {}
  for _, f in ipairs(files) do if f.mod == VRFW.mod then ordered[#ordered + 1] = f end end
  for _, f in ipairs(files) do if f.mod ~= VRFW.mod then ordered[#ordered + 1] = f end end
  for _, f in ipairs(ordered) do
    local d = type(f.data) == "table" and f.data or {}
    local s = d.series_icons
    if type(s) == "table" then
      if type(s.by_series) == "table" then
        for name, one in pairs(s.by_series) do
          if type(one) == "table" and type(one.sheet) == "string" and type(one.sprite) == "string" then
            BY_NAME[tostring(name)] = { sheet = one.sheet, sprite = one.sprite }
          else
            warn(string.format("mods/%s: series_icons.by_series.%s needs sheet and sprite (text)", tostring(f.mod), tostring(name)))
          end
        end
      end
    end
    local r = d.role_icons
    if type(r) == "table" then
      for k, v in pairs(r) do
        if type(v) == "string" then ROLES[k] = v end
      end
    end
  end
end

read()

-- a series name (VR.Series.IEGO2) / key / number -> its type number, nil when unknown
local function series_number(v)
  if type(v) == "number" then return math.floor(v) end
  local n = tonumber(v)
  if n then return math.floor(n) end
  local ok, t = pcall(VRFW.character.series_of, v)
  if ok and type(t) == "number" then return math.floor(t) end
  return nil
end

local CACHE = {}

-- [series type] = { off = "<atlas>:<sprite>", on = "<atlas>:<sprite>" }: each series' own tab icons, the grey
-- unfocused one and the white lit one; the game's series from the framework's list (VRFW.character.game_series), a
-- mod's series from its VRFW.Series declaration
local TAB_ICONS = nil
local function tab_icons()
  if TAB_ICONS ~= nil then return TAB_ICONS end
  TAB_ICONS = {}
  for _, get in ipairs({ VRFW.character.game_series, VRFW.character.declared_series }) do
    local ok, list = pcall(get)
    for _, s in ipairs(ok and type(list) == "table" and list or {}) do
      local t = tonumber(s.type) or 0
      if t > 0 and TAB_ICONS[t] == nil and type(s.icon) == "string" and s.icon ~= "" then
        local off = type(s.icon_off) == "string" and s.icon_off ~= "" and s.icon_off or s.icon
        TAB_ICONS[t] = { off = off, on = s.icon }
      end
    end
  end
  return TAB_ICONS
end

local function series_icon(v, style)
  local t = series_number(v)
  if not t or t < 1 then return nil end
  local on = style == "on"
  local key = string.format("%d:%s", t, on and "on" or "")
  local c = CACHE[key]
  if c ~= nil then return c or nil end
  -- an icon declared by name for this series (any of its names)
  for name, one in pairs(BY_NAME) do
    if series_number(name) == t then
      c = { crc(one.sheet), crc(one.sprite) }
      break
    end
  end
  -- else the series' own tab icon (grey, or white for "on")
  local own = not c and tab_icons()[t] or nil
  if own then
    local sheet, sprite = (on and own.on or own.off):match("^(.*):([^:]+)$")
    if sheet then c = { crc(sheet), crc(sprite) } end
  end
  CACHE[key] = c or false
  return c
end

function MenuIcons.CmdSeries(v, style)
  local c = series_icon(v, style)
  if not c then return false, 0, 0 end
  return true, c[1], c[2]
end

function MenuIcons.CmdRole(role)
  local sprite = type(role) == "string" and role ~= "sheet" and ROLES[role] or nil
  if not sprite or not ROLES.sheet then return false, 0, 0 end
  return true, crc(ROLES.sheet), crc(sprite)
end

local CRESTS = {}   -- [chara_param id] = item_emblem id (0 = none)

-- The crest of a card: the one the first of its character's teams with a crest shows in the era of his series, else
-- in any era; 0 when none of his teams has one.
local function card_crest(card)
  local crest = CRESTS[card]
  if crest ~= nil then return crest end
  crest = 0
  local okc, c = pcall(VRFW.character.card, card)
  local okh, h = pcall(VRFW.character.character, (okc and type(c) == "table") and c.base or 0)
  if okh and type(h) == "table" then
    for _, team in ipairs(h.teams or {}) do
      local okt, emblem = pcall(VRFW.series.team_emblem, team, h.series)
      if okt and type(emblem) == "number" and emblem ~= 0 then
        crest = emblem
        break
      end
    end
  end
  CRESTS[card] = crest
  return crest
end

function MenuIcons.CmdCardCrest(card)
  card = u32(card or 0)
  if card == 0 then return 0 end
  return card_crest(card)
end
