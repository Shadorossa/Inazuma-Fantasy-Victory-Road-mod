-- Advanced:
-- lua_patch.scope: lazy
-- Team templates: more saved teams than the game's docks, offered by the one mod that keeps them (its source) to every menu
-- that lists or plays teams (docs/framework/team-templates.md). Without a source every call answers "none".
if VRFW.team_templates == nil then
  local TT = { source = nil }
  --- Advanced: The team templates service: a source sets it, any menu reads and uses templates through it.
  VRFW.team_templates = TT

  -- The functions a source gives; each is called with the arguments of the service call of the same name.
  local SOURCE_FUNCTIONS = { "info", "of_dock", "list", "card", "use", "let_go" }
  -- The functions a source may give.
  local OPTIONAL_FUNCTIONS = { "rival_free", "rival" }

  --- Advanced: Sets the source: spec.info() -> usable, count; spec.of_dock(team set) -> template or nil; spec.list() ->
  --- { template numbers }; spec.card(template) -> card table or nil; spec.use(template, owner) -> team set, or nil and a
  --- refusal code; spec.let_go(owner); optional spec.rival_free() -> bool and spec.rival(template) -> team set. One source.
  function TT.set_source(spec)
    if type(spec) ~= "table" then
      return false, "a source is a table of functions"
    end
    for _, name in ipairs(SOURCE_FUNCTIONS) do
      if type(spec[name]) ~= "function" then
        return false, "a source needs the function " .. name
      end
    end
    for _, name in ipairs(OPTIONAL_FUNCTIONS) do
      if spec[name] ~= nil and type(spec[name]) ~= "function" then
        return false, "a source's " .. name .. " must be a function"
      end
    end
    TT.source = spec
    return true
  end

  -- The result of source function `name`, or `none` when there is no source or it does not give that function.
  local function ask(name, none, ...)
    local fn = TT.source ~= nil and TT.source[name] or nil
    if fn == nil then
      return none
    end
    return fn(...)
  end

  --- Advanced: True and the template count when templates can be used now; false without a source.
  function TT.info()
    return ask("info", false)
  end

  --- Advanced: The template number team set `set` holds; nil when it is no dock or there is no source.
  function TT.of_dock(set)
    return ask("of_dock", nil, set)
  end

  --- Advanced: The numbers of the templates that hold a team, in order; an empty list without a source.
  function TT.list()
    return ask("list", {})
  end

  --- Advanced: The card of `template` (name, emblem, uniform, formation, members, team set when docked); nil when empty.
  function TT.card(template)
    return ask("card", nil, template)
  end

  --- Advanced: Puts `template` into a dock and keeps it there for `owner`: the team set; nil and a refusal code.
  function TT.use(template, owner)
    return ask("use", nil, template, owner)
  end

  --- Advanced: The template `owner` kept may leave its dock again.
  function TT.let_go(owner)
    return ask("let_go", nil, owner)
  end

  --- Advanced: True when a match against a stored template may use the rival team set.
  function TT.rival_free()
    return ask("rival_free", false)
  end

  --- Advanced: Copies `template` into the rival team set for one match: the team set; nil when refused.
  function TT.rival(template)
    return ask("rival", nil, template)
  end
end
