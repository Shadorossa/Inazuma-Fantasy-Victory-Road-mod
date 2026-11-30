--- Library: the state keys the Tournament script publishes (Features/battle_bay_tournament.toml), one place for the
--- Campaign pool and the Draft that read them.
return {
  -- 1 while a Tournament or League is armed: the next start of the Campaign grid draws its run
  TOURNAMENT_ARMED = "VictoryRoadDeluxe.battle_bay_tournament.armed",
  -- the running Tournament or League's player team (0 when none runs)
  TOURNAMENT_PLAYER_TEAM = "VictoryRoadDeluxe.battle_bay_tournament.player_team",
}
