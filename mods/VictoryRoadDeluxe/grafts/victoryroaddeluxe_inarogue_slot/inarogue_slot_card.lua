-- ===== EVT inarogue slot card BEGIN =====
do
  local CMD = {
    CARD = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_CARD@,
                           -- Command reset values: count, pool, frags, tiers x5, albumOwned, albumTotal (rogue module).
    RESET = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT_RESET@,
  }
  -- Returns a text row in the game's language with {1}.. replaced.
  local function Text(api, id, ...)
    local s = api.call(api.C.TEXT_GET, id)
    if type(s) ~= "string" or s == "" then
      return nil
    end
    if select("#", ...) == 0 then
      return s
    end
    return VRFW.text_fold.fill_template(s, ...)
  end
  -- Returns a provider text field.
  local function T(id)
    return function(api)
      return Text(api, id)
    end
  end
  local function N(v)
    return math.floor(tonumber(v) or 0)
  end

  VRFW.save_slots_reserved = VRFW.save_slots_reserved or {}
  VRFW.save_slots_reserved.VictoryRoadDeluxe = {
    row = "INAROGUE",
    title = "INAROGUE",
    ask = false,
    art = {
      tex = "#/menu/220_img/rogue/rogue_slot.g4tx",
      body_on = "rogue_slot_card_rogue_on", body_off = "rogue_slot_card_rogue_off",
      band_on = "rogue_slot_band_rogue_on", band_off = "rogue_slot_band_rogue_off",
      icon = "rogue_slot_icon_rogue_s", icon_off = "rogue_slot_icon_rogue_s_off",
      strip = "rogue_slot_strip_rogue",
      rows = {"rogue_slot_ri_run", "rogue_slot_ri_runs", "rogue_slot_ri_frags", "rogue_slot_ri_time_r", "rogue_slot_ri_saved_r"},
    },
    -- Fills the rows.
    fill = function(api)
      local t = {api.call(CMD.CARD)}
      local running = t[3] == true
          and Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.running_value@, N(t[4]), math.max(N(t[5]), 1))
          or Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.no_run@)
      local d = {
        line = N(t[2]) > 0 and Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.best_phase@, N(t[2]))
            or Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.no_phase@),
        rows = {
          {Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.running@), running},
          {Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.played_won@), string.format("%d / %d", N(t[6]), N(t[7]))},
          {Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.fragments@)},
        },
        count = N(t[12]),
        empty = Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.empty@),
      }
      if type(t[19]) == "number" and t[19] > 0 then
        d.footer = Text(api, @crc:VictoryRoadDeluxe.InaRogue.slot.album@, N(t[18]), N(t[19]))
      end
      return d
    end,
    -- (vrfw_loader\backups\slot4\reset_<stamp>)
    reset = {
      button = 298895412,
      ask = T(@crc:inarogue_ir_reset_ask@),
      done = T(@crc:inarogue_ir_reset_done@),
      fail = T(@crc:inarogue_ir_reset_fail@),
      run = function(api)
        return api.call(CMD.RESET)
      end,
    },
  }
end
-- ===== EVT inarogue slot card END =====
