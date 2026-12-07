-- lua_patch.scope: lazy
-- menu_engine: unlock schedules (VRFW base service, docs/framework/unlock-schedule.md): entries that open one week at a
-- time. The clock, the dwell and the signed state are VRFW's (Rust); this only asks. Defines functions only.
if VRFW.schedule == nil then
  local S = {
    CMD = {
      STATUS = VRFW.commands.VRFW_UNLOCK_SCHEDULE_STATUS,  -- (schedule, id) -> scheduled, open, week, opensDay, secondsLeft, opensLabel, daysLeft
      WEEK = VRFW.commands.VRFW_UNLOCK_SCHEDULE_WEEK,      -- (schedule) -> openedWeek, calendarWeek, lastWeek
    },
    TEXT = {
      in_days = VRFW.crc32("vrfw_unlock_schedule_in_days"),   -- Available in {1} days
      tomorrow = VRFW.crc32("vrfw_unlock_schedule_tomorrow"), -- Available tomorrow
      soon = VRFW.crc32("vrfw_unlock_schedule_soon"),         -- Available soon (its week started, the dwell runs)
    },
  }
  --- Namespace of the unlock schedules: VRFW.schedule.unlocked(schedule, id), status, week, wait_text.
  VRFW.schedule = S

  --- The state of entry `id` of schedule `schedule`: { scheduled, open, week, opens_day, seconds, days, label }.
  --- An entry no schedule lists is open (scheduled = false); a week-0 entry is open without asking any clock.
  function S.status(schedule, id)
    local scheduled, open, week, opens_day, seconds, label, days = VRFW.host.command(S.CMD.STATUS, tostring(schedule), tostring(id))
    return {scheduled = scheduled == true, open = open ~= false, week = tonumber(week) or 0,
      opens_day = tonumber(opens_day) or -1, seconds = tonumber(seconds) or 0, days = tonumber(days) or 0,
      label = tostring(label or "")}
  end

  --- True when entry `id` of schedule `schedule` is open now.
  function S.unlocked(schedule, id)
    return S.status(schedule, id).open
  end

  --- The weeks of schedule `schedule`: opened so far, the calendar's (never below the highest clock seen), the last
  --- one any entry opens on; nil for an unknown schedule.
  function S.week(schedule)
    local opened, calendar, last = VRFW.host.command(S.CMD.WEEK, tostring(schedule))
    if type(opened) ~= "number" or opened < 0 then
      return nil
    end
    return opened, calendar, last
  end

  --- The text id and its number for an entry still held back («Available in {1} days», «Available tomorrow»,
  --- «Available soon»); nil when the entry is open. Show it with the screen's text formatter.
  function S.wait_text(schedule, id)
    local st = S.status(schedule, id)
    if st.open then
      return nil
    end
    if st.days > 1 then
      return S.TEXT.in_days, st.days
    end
    if st.days == 1 then
      return S.TEXT.tomorrow, 1
    end
    return S.TEXT.soon, 0
  end
end
