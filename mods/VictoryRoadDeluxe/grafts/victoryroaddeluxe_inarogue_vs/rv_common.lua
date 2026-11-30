  local rogue_vs = {
    KEY = @crc:inarogue_ir_vs_node@,
    KEY_RESULT = @crc:inarogue_ir_vs_result@,
    SLOT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@,         -- () -> rogueSlot, active, ...
    RUN_INFO = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_INFO@,    -- () -> exists, phase, ...
    MATCH = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_MATCH@,      -- (node) -> ok, game, diff, stadium, kind, level, rival, emblem
    TEXT_GET = @crc:CMND_TEXT_GET@,                    -- CMND_TEXT_GET
    on = false, node = 0, game = 0, diff = 1, kind = 0, level = 0, rival = "", emblem = 0, phase = 0, team = 0,
    T = {
      TITLE = {@crc:inarogue_ir_vs_title@},
      K5 = {@crc:inarogue_ird_kind5@},
      K11 = {@crc:inarogue_ird_kind11@},
      KBOSS = {@crc:inarogue_ird_kindboss@},
      KELITE = {@crc:inarogue_ird_kindelite@},
      KEPIC = {@crc:inarogue_ird_kindepic@},
      KGATE = {@crc:inarogue_ird_kindgate@},
    },
    -- Class plate over the VS banner (retail icon_class.g4tx of the game's language).
    CLASS_TEX = 1103995203 --[[#/menu/200_icon/06_icon_class/<LG>/icon_class.g4tx]],                   -- #/menu/200_icon/06_icon_class/<LG>/icon_class.g4tx
    CLASS_NODE = 4535128,                     -- icon_class_dmy01
    CLASS = {[3] = @crc:gtxt_class02@, [7] = @crc:gtxt_class03@, [8] = @crc:gtxt_class03@, [9] = @crc:gtxt_class02@},
    CLASS_DEFAULT = @crc:gtxt_class01@,
  }

  -- A main-chunk local of the retail screen `stem` (n, n2 ... flag), written through its VRFW menu host.
  function rogue_vs.set_retail(stem, name, value)
    local menu_host = VRFW.host.hosts[stem]
    if menu_host ~= nil then
      menu_host.L[name] = value
    end
  end

  function rogue_vs.log(...)
    VRFW.logger.new("rogue vs")(...)
  end

  function rogue_vs.tx(t, ...)
    local s = VRFW.host.command(rogue_vs.TEXT_GET, t[1])
    if type(s) ~= "string" then
      s = ""
    end
    return VRFW.text_fold.fill_template(s, ...)
  end

  function rogue_vs.check()
    rogue_vs.on = false
    local rs, act = VRFW.host.command(rogue_vs.SLOT)
    if type(rs) ~= "number" or rs ~= act or not VRFW.param.has(rogue_vs.KEY) then
      return false
    end
    local node = (VRFW.param.get(rogue_vs.KEY) or 0) - 1
    local ok, game, diff, _, kind, level, rival, emblem = VRFW.host.command(rogue_vs.MATCH, node)
    if ok ~= true or type(game) ~= "number" or game == 0 then
      rogue_vs.log("node", node, "has no match: retail screen")
      return false
    end
    local rule, seed, key, stage, slot = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_RUN_RIVAL@, node)
    if type(rule) == "string" and rule ~= "" then
      local built, team = VRFW.host.command(@crc:CMND_VRFW_RANDOM_TEAM_BUILD@, rule, seed, key, stage, slot)
      rogue_vs.log("random rival", rule, "node", node, "->", tostring(built), tostring(team))
    end
    local _, phase = VRFW.host.command(rogue_vs.RUN_INFO)
    rogue_vs.on, rogue_vs.node, rogue_vs.game = true, node, game
    rogue_vs.diff = (type(diff) == "number" and diff > 0) and diff or 1
    rogue_vs.kind = type(kind) == "number" and kind or 0
    rogue_vs.level = type(level) == "number" and level or 0
    rogue_vs.rival = type(rival) == "string" and rival or ""
    rogue_vs.emblem = type(emblem) == "number" and emblem or 0
    rogue_vs.phase = type(phase) == "number" and phase or 0
    rogue_vs.team = rogue_vs.kind == 1 and 1 or 0    -- a pachanga shows the 5v5 of the VS dock (team 1)
    return true
  end

  function rogue_vs.kind_text()
    local k = rogue_vs.kind
    return rogue_vs.tx(k == 1 and rogue_vs.T.K5 or k == 3 and rogue_vs.T.KBOSS or k == 7 and rogue_vs.T.KELITE or
                     k == 8 and rogue_vs.T.KEPIC or k == 9 and rogue_vs.T.KGATE or rogue_vs.T.K11)
  end
