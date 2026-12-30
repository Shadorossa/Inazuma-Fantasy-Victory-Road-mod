--- Library: what a released duplicate copy pays ([config.duplicate_points] of options.toml): its look rarity's base
--- points plus points per level, times each currency's share, in whole points rounded down.

local M = {}

-- A list of numbers >= 0 as long as `n`; nil when it is not.
local function shares_of(list, n)
  if type(list) ~= "table" or #list ~= n then return nil end
  for _, v in ipairs(list) do
    if type(v) ~= "number" or v < 0 then return nil end
  end
  return list
end

--- The points table of config section `cfg` ({ currencies, shares, per_level, other, rarity = { [rarity id] = base } });
--- nil and why when a key is missing or of the wrong kind.
function M.table_of(cfg)
  if type(cfg) ~= "table" then return nil, "[config.duplicate_points] is missing" end
  local currencies = cfg.currencies
  if type(currencies) ~= "table" or #currencies == 0 then return nil, "[config.duplicate_points] currencies is not a list of items" end
  for _, c in ipairs(currencies) do
    if type(c) ~= "string" or c == "" then return nil, "[config.duplicate_points] currencies holds a value that is no item id" end
  end
  local shares = shares_of(cfg.shares, #currencies)
  if shares == nil then return nil, "[config.duplicate_points] shares is not one number >= 0 per currency" end
  if type(cfg.per_level) ~= "number" or cfg.per_level < 0 then return nil, "[config.duplicate_points] per_level is not a number >= 0" end
  if type(cfg.other) ~= "number" or cfg.other < 0 then return nil, "[config.duplicate_points] other is not a number >= 0" end
  if type(cfg.rarity) ~= "table" then return nil, "[config.duplicate_points.rarity] is missing" end
  for id, base in pairs(cfg.rarity) do
    if type(base) ~= "number" or base < 0 then return nil, "[config.duplicate_points.rarity] " .. tostring(id) .. " is not a number >= 0" end
  end
  local page = cfg.page
  if type(page) ~= "number" or page < 1 or page ~= math.floor(page) then return nil, "[config.duplicate_points] page is not a whole number >= 1" end
  return { currencies = currencies, shares = shares, per_level = cfg.per_level, other = cfg.other, rarity = cfg.rarity, page = page }
end

--- The points copy `line` ({ rarity_key, level }) pays in the `i`-th currency of table `t`: (base of its rarity, `other`
--- for a rarity without a row, + per_level x level) x the currency's share, rounded down.
function M.points(t, line, i)
  local base = line.rarity_key ~= nil and t.rarity[line.rarity_key] or nil
  if base == nil then base = t.other end
  local level = tonumber(line.level) or 0
  return math.floor((base + t.per_level * level) * t.shares[i] + 1e-9)
end

--- What the released copies `lines` numbered after `after` (and up to `upto` when it is above 0) pay:
--- { through = the last number counted (`after` when none), count, points = { [currency] = n },
---   rows = { { param, level, rarity_key, points = { n per currency, in order } } } }.
function M.due(t, lines, after, upto)
  local out = { through = after, count = 0, points = {}, rows = {} }
  for _, c in ipairs(t.currencies) do out.points[c] = 0 end
  for _, line in ipairs(lines) do
    local n = tonumber(line.number) or 0
    if n > after and (upto <= 0 or n <= upto) then
      local row = { param = line.param, level = line.level, rarity_key = line.rarity_key, points = {} }
      for i, c in ipairs(t.currencies) do
        row.points[i] = M.points(t, line, i)
        out.points[c] = out.points[c] + row.points[i]
      end
      out.rows[#out.rows + 1] = row
      out.count = out.count + 1
      if n > out.through then out.through = n end
    end
  end
  return out
end

return M
