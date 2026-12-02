-- lua_patch.scope: every (attaches the «Cambiar forma» key host at load, in every menu its entries may name)

-- «Cambiar forma»: the key of the input action BasicQOL.ViewForms.Cycle runs the entries of the extension point
-- BasicQOL.view_forms (Techniques/ViewForms/view_forms.toml) through VRFW.key_hosts; any mod plugs its own entry.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
BasicQOL.view_forms = type(BasicQOL.view_forms) == "table" and BasicQOL.view_forms or {}
do
  local VF = BasicQOL.view_forms
  VF.HOST = "BasicQOL.view_forms"
  VF.KEY = {command = "CMD_BASICQOL_VIEW_FORMS",
    ctrls = {"MENU_CTRL", "MENU_CTRL_WITH_ANALOG_MOVE_FOCUS", "MENU_CTRL_SEPARATE_CROSS_KEY"}}
  VF.FORM_LIST = VRFW.commands.VRFW_FORM_LIST --[[CMND_VRFW_FORM_LIST (hdl) -> n, form1..formN, source1..sourceN]]

  -- The forms of player `hdl` and where each comes from; {0} and {"-"} when the list has none.
  function VF.forms(hdl)
    local r = {VRFW.host.command(VF.FORM_LIST, hdl)}
    local t, src = {}, {}
    local answered = type(r[1]) == "number"
    if answered then
      local n = r[1]
      for i = 1, n do
        if type(r[i + 1]) == "number" then
          t[#t + 1] = r[i + 1]
          local s = r[n + i + 1]
          src[#src + 1] = type(s) == "string" and s or "?"
        end
      end
    end
    if #t == 0 then
      t[1], src[1] = 0, "-"
    end
    return t, src, answered
  end

  VRFW.key_hosts.attach(VF.HOST, VF.KEY)
end
