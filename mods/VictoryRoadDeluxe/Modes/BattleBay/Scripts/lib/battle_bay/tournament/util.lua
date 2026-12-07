-- Victory Road Deluxe, Battle Bay part: the small helpers of the Tournament and League scripts (integer arguments, the run's
-- seeded generator, 64-bit seeds and the part's options).
local Id = VRFW.ids

local U = {}

local floor = math.floor
local TWO32 = Id.TWO_32

local _, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayTournament")

-- An integer argument of a command (nil = default; true / false = 1 / 0).
function U.int(v, default)
  if type(v) == "number" then
    return floor(v)
  end
  if v == true then
    return 1
  end
  if v == false then
    return 0
  end
  return default
end

-- The run's generator: SplitMix64 over the two 32-bit seed words, so a saved run draws the same numbers again.
function U.rng(hi, lo)
  return VRFW.random.splitmix64(Id.unsigned(hi), Id.unsigned(lo))
end

-- A whole number split into its high and low 32-bit words.
function U.split64(n)
  n = floor(math.max(0, n or 0))
  return floor(n / TWO32) % TWO32, n % TWO32
end

-- Two seed words from an address, a counter and the clock (a menu draw, not match play).
function U.entropy(addr, n)
  local ah, al = U.split64(addr or 0)
  local rng = VRFW.random("VictoryRoadDeluxe.BattleBay.entropy", { ah, al, n or 0, VRFW.now_ms() })
  return rng:u32(), rng:u32()
end

-- Field `name` of a struct view, nil without a view.
function U.get(view, name) return view and view[name] end

-- Warned once per option path the part's options.toml does not hold.
local CONFIG_MISSING = {}

-- A value of the part's options ([config.<path>]); `default` when it is not declared.
function U.config(path, default)
  local v = VRFW.config(path)
  if v ~= nil then
    return v
  end
  if default ~= nil and not CONFIG_MISSING[path] then
    CONFIG_MISSING[path] = true
    warn("options: no [config] " .. path .. ": the scripts' default " .. tostring(default) .. " is used")
  end
  return default
end

return U
