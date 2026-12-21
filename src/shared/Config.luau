-- Settings for the whole game. Change numbers here first when tuning.
return {
	RespawnDelay = 1, -- seconds between dying and coming back
	FallDistance = 30, -- studs below your checkpoint before you count as fallen

	VanishWarning = 0.7, -- seconds a vanishing platform lasts once stepped on
	VanishTime = 2, -- seconds it stays gone

	LeaderboardSize = 10,
	LeaderboardRefresh = 60, -- seconds
	StoreName = "BestTimes_v1", -- change this name to start a fresh leaderboard
}
