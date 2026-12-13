-- vrfw: order = 130

CoachLooks = CoachLooks or {}

local D = VRFW.declarations
local Memory = VRFW.memory
local hex = VRFW.ids.hex_text

local band, bor = bit32.band, bit32.bor
local HOOK = "CoachLooks.CostumeLookup"
local FLAG_COACH, FLAG_STAFF = 0x10, 0x30
local MAX_FIX_LINES = 60

local info, warn = VRFW.logger("coach_looks")

local RULES = {}         -- { key, states, flags, values (set | nil), always }
local LIVE = false

-- chara id -> uniform of his coach call (0 = none passed)
local coaches = {}
local fix_lines = 0

local function rd32(at)
  return Memory.read("u32", at) or 0
end

local function wr32(at, v)
  return Memory.write("u32", at, v)
end

local function holds(r)
  if r.always then return true end
  for _, k in ipairs(r.states) do
    local ok, v = pcall(VRFW.state.get, k)
    if ok and v == 1 then return true end
  end
  for _, f in ipairs(r.flags) do
    local ok, v = pcall(VRFW.ui.flag, f)
    if ok and type(v) == "number" then
      if r.values then
        if r.values[v] then return true end
      elseif v ~= 0 then
        return true
      end
    end
  end
  return false
end

local function active()
  for _, r in ipairs(RULES) do
    if holds(r) then return true, r end
  end
  return false
end

local function on_lookup_post(ev)
  local out, pchara, flags, puni = ev.args[1], ev.args[2], ev.args[3] or 0, ev.args[4]
  local f = band(flags, 0xFF)
  local chara = rd32(pchara)
  if chara == 0 then return nil end
  if band(f, FLAG_COACH) ~= 0 then
    if band(ev.ret or 0, 0xFF) == 1 and rd32(out) ~= 0 then
      local uni = rd32(puni)
      if coaches[chara] == nil or uni ~= 0 then coaches[chara] = uni end
    end
    return nil
  end
  if band(f, FLAG_STAFF) ~= 0 then return nil end
  local cuni = coaches[chara]
  if cuni == nil then return nil end
  local on, rule = active()
  if not on then return nil end
  local uni = rd32(puni)
  if uni == 0 then uni = cuni end
  local tmp = VRFW.memory.buffer("coach_looks.out", 32)
  local unib = VRFW.memory.buffer("coach_looks.uniform", 8)
  for i = 0, 28, 4 do wr32(tmp + i, 0) end
  wr32(unib, uni)
  local ok, r2 = pcall(VRFW.hook.original, HOOK, tmp, pchara, bor(flags, FLAG_COACH), unib)
  if not ok then return nil end
  local costume = rd32(tmp)
  local fixed = band(r2 or 0, 0xFF) == 1 and costume ~= 0
  if fixed then
    wr32(out, costume)
    wr32(out and out + 4, 0)
  end
  if fix_lines < MAX_FIX_LINES then
    fix_lines = fix_lines + 1
    VRFW.log(string.format("coach_looks: chara %s flags 0x%02X uniform %s (%s): coach lookup (uniform %s) -> %d costume %s%s",
      hex(chara), f, hex(rd32(puni)), rule.key, hex(uni), band(r2 or 0, 0xFF), hex(costume), fixed and ": coach clothes returned" or ": kept the player look"))
  end
  if fixed then return { ret = r2 } end
  return nil
end

local function start()
  local schema, why = D.schema("VRFW.Character.CoachLook")
  if not schema then
    warn(why .. ": coaches are dressed as the game dresses them")
    return
  end
  local decls, skipped = D.load(schema, warn)
  local parts = {}
  for _, d in ipairs(decls) do
    local v = d.v
    local states, flags = v.states or {}, v.ui_flags or {}
    if not v.always and #states == 0 and #flags == 0 then
      warn(string.format("%s: no condition (states, ui_flags or always = true): left out", d.where))
    else
      local values
      if v.ui_values and #v.ui_values > 0 then
        values = {}
        for _, x in ipairs(v.ui_values) do values[x] = true end
      end
      RULES[#RULES + 1] = { key = d.key, states = states, flags = flags, values = values, always = v.always }
      local c = {}
      if v.always then c[#c + 1] = "always" end
      for _, k in ipairs(states) do c[#c + 1] = k .. " = 1" end
      for _, k in ipairs(flags) do c[#c + 1] = "flag " .. k .. (values and (" in " .. table.concat(v.ui_values, "/")) or " ~= 0") end
      parts[#parts + 1] = string.format("%s (%s)", d.key, table.concat(c, " or "))
    end
  end
  if #RULES == 0 then
    if #decls > 0 or (skipped or 0) > 0 then
      info(string.format("off: %d declaration(s) (%d left out by `when`), no rule in force: the game's coach clothes", #decls, skipped or 0))
    else
      info("off: no mod declares a coach clothes rule: the game's coach clothes")
    end
    return
  end
  local ok, done, e = pcall(VRFW.hook.apply, HOOK)
  LIVE = ok and done == true
  if LIVE then
    info("on: coaches keep their coach clothes while " .. table.concat(parts, ", "))
  else
    warn(string.format("detour %s not installed (%s): the game's coach clothes", HOOK, tostring(ok and e or done)))
  end
end

-- CMND_VRFW_COACH_LOOK() -> active, live
function CoachLooks.Cmd()
  return (active()) == true, LIVE
end

start()

if LIVE then
  VRFW.on("hook:" .. HOOK .. ":post", on_lookup_post)
end
