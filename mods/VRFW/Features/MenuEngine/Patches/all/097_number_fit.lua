-- lua_patch.scope: menus (hooks menu commands at load)

-- menu_engine: number fit, VRFW.number_fit (VRFW base feature).
if VRFW.number_fit == nil then
  local F = {
    SET_NUMBER = 3609943765,                      -- *set number* (layer, instance, primitive, value)
    LIST = VRFW.commands.VRFW_NUMBER_FIT,              -- CMND_VRFW_NUMBER_FIT (i) -> layer crc, digits, both, number crc
    SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,       -- CMND_SET_LAYER_LOCAL_SCALE (layer, sx, sy, sz, instance)
    LOG = VRFW.commands.VRFW_LOG,                       -- CMND_VRFW_LOG
    MAX_RULES = 256,
    ANY_LAYER = -1,                               -- the layer CMND_VRFW_NUMBER_FIT answers for a number's rule of every layer
    rules_cache = nil,
    seen = {},                                    -- [layer][instance][primitive] = digits
    applied = {},                                 -- [layer][instance] = scale set last
    number_digits = {},                           -- [number crc] = design digits of the numbers the framework narrows itself
  }
  --- Internal: State of the number fit rules.
  VRFW.number_fit = F

  --- Internal: The declared whole-layer rules, by layer (read once); a number's rule is the framework's own (native number_fit.rs).
  function F.rules()
    if F.rules_cache ~= nil then
      return F.rules_cache
    end
    local rules = {}
    for i = 1, F.MAX_RULES do
      local ok, layer, digits, both, number = pcall(funcLuaCommand, F.LIST, i)
      if not ok or type(layer) ~= "number" or layer == 0 then
        break
      end
      digits = tonumber(digits) or 3
      if type(number) == "number" and number ~= 0 then
        if layer == F.ANY_LAYER then
          F.number_digits[number] = digits
        end
      else
        rules[layer] = { digits = digits, both = both == true }
      end
    end
    --- Internal: cached layer rules.
    F.rules_cache = rules
    return rules
  end

  --- Internal: The number of decimal digits of v.
  function F.digits(v)
    v = math.floor(math.abs(tonumber(v) or 0))
    local n = 1
    while v >= 10 do
      v = math.floor(v / 10)
      n = n + 1
    end
    return n
  end

  --- Advanced: The digits of the width `value` takes when `number` (name crc) shows it: its own digits, or the design digits of the number's rule when it has more.
  function F.shown_digits(number, value)
    F.rules()
    return math.min(F.digits(value), F.number_digits[number] or math.huge)
  end

  local function slot(t, layer, instance)
    local l = t[layer]
    if l == nil then
      l = {}
      t[layer] = l
    end
    local s = l[instance]
    if s == nil then
      s = {}
      l[instance] = s
    end
    return s
  end

  --- Internal: Scales the number on (layer, instance, primitive) to fit its rule.
  function F.fit(layer, instance, primitive, value)
    local rule = F.rules()[layer]
    if rule == nil or type(instance) ~= "number" then
      return
    end
    local prims = slot(F.seen, layer, instance)
    prims[primitive or 0] = F.digits(value)
    local widest = 0
    for _, n in pairs(prims) do
      if n > widest then
        widest = n
      end
    end
    local fit = widest > rule.digits and rule.digits / widest or 1
    local by_layer = F.applied[layer] or {}
    F.applied[layer] = by_layer
    local last = by_layer[instance] or 1
    if fit == 1 and last == 1 then
      return
    end
    VRFW.host.real_menu_command(F.SCALE, layer, fit, rule.both and fit or 1, 1, instance)
    by_layer[instance] = fit
    if fit ~= last then
      pcall(funcLuaCommand, F.LOG, "VRFW number fit", layer, instance, widest, fit)
    end
  end

  VRFW.host.hook_command(F.SET_NUMBER, function(nxt, cmd, layer, instance, primitive, value, ...)
    if F.rules()[layer] == nil then
      return nxt(cmd, layer, instance, primitive, value, ...)   -- most numbers: no rule of their layer, nothing to fit
    end
    local r = table.pack(nxt(cmd, layer, instance, primitive, value, ...))
    local ok, e = pcall(F.fit, layer, instance, primitive, value)
    if not ok and not F.failed then
      F.failed = true
      pcall(funcLuaCommand, F.LOG, "VRFW number fit failed", tostring(e))
    end
    return table.unpack(r, 1, r.n)
  end, "VRFW.number_fit", { menu = true })
end
