-- Saves each player's best time and reads the global top list.
-- If saving is unavailable (for example, the place isn't published yet),
-- it falls back to times from this server only, so the game still works.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local BestTimes = {}

local sessionBest: { [number]: number } = {} -- userId -> milliseconds
local nameCache: { [number]: string } = {}

local ok, store = pcall(function()
	return DataStoreService:GetOrderedDataStore(Config.StoreName)
end)
if not ok then
	warn("[Obby] Saving is off until the game is published: " .. tostring(store))
	store = nil
end

local function getName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.Name
		return player.Name
	end
	local found, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	if found then
		nameCache[userId] = name
		return name
	end
	return "Player " .. userId
end

-- Returns the best time in seconds, or nil.
function BestTimes.load(userId: number): number?
	if store then
		local loaded, value = pcall(store.GetAsync, store, tostring(userId))
		if loaded and value then
			sessionBest[userId] = math.min(value, sessionBest[userId] or math.huge)
		elseif not loaded then
			warn("[Obby] Could not load a best time: " .. tostring(value))
		end
	end
	local best = sessionBest[userId]
	return best and best / 1000
end

-- Records a time and returns the player's best time in seconds.
-- UpdateAsync compares with the saved value, so a slower time never overwrites a faster one.
function BestTimes.submit(userId: number, seconds: number): number
	local ms = math.floor(seconds * 1000)
	sessionBest[userId] = math.min(ms, sessionBest[userId] or math.huge)
	if store then
		local saved, result = pcall(store.UpdateAsync, store, tostring(userId), function(old)
			if old and old <= ms then
				return nil -- keep the faster saved time
			end
			return ms
		end)
		if not saved then
			warn("[Obby] Could not save a best time: " .. tostring(result))
		end
	end
	return sessionBest[userId] / 1000
end

-- Returns a list of { name, seconds }, fastest first.
function BestTimes.top(): { { name: string, seconds: number } }
	local times: { [number]: number } = table.clone(sessionBest)
	if store then
		local loaded, page = pcall(function()
			return store:GetSortedAsync(true, Config.LeaderboardSize):GetCurrentPage()
		end)
		if loaded then
			for _, entry in page do
				local userId = tonumber(entry.key)
				if userId then
					times[userId] = math.min(entry.value, times[userId] or math.huge)
				end
			end
		else
			warn("[Obby] Could not load the leaderboard: " .. tostring(page))
		end
	end

	local ids = {}
	for userId in times do
		table.insert(ids, userId)
	end
	table.sort(ids, function(a, b)
		return times[a] < times[b]
	end)

	local list = {}
	for i = 1, math.min(#ids, Config.LeaderboardSize) do
		table.insert(list, { name = getName(ids[i]), seconds = times[ids[i]] / 1000 })
	end
	return list
end

return BestTimes
