-- The model component keeps the first model's base scale: a new model object (no existing scene chara to rebuild) starts from a reset scale, so the player page builds each player on the same layer.
VRFW.host.wrap("ChangeCharaModel", function(change)
  return function(...)
    local existing = select(9, ...)    -- the existing scene chara handle the call rebuilds, nil or 0 for a new model object
    if (existing == nil or existing == 0) and type(ResetCharaScale) == "function" then
      ResetCharaScale()
    end
    return change(...)
  end
end)
