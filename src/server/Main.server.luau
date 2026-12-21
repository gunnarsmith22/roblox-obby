-- Runs the game: spawning, checkpoints, the run timer and the leaderboard.
-- Everything that decides a player's time happens here on the server, because
-- anything on the client can be changed by a cheater.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local FormatTime = require(ReplicatedStorage.Shared.FormatTime)
local BestTimes = require(script.Parent.BestTimes)
local Obstacles = require(script.Parent.Obstacles)

local restartRemote = ReplicatedStorage.Remotes.RestartRun
local finishedRemote = ReplicatedStorage.Remotes.RunFinished

-- Checkpoints are SpawnLocations with a Stage attribute: 1, 2, 3, ...
local checkpoints: { SpawnLocation } = {}
for _, part in workspace.Course.Checkpoints:GetChildren() do
	checkpoints[part:GetAttribute("Stage")] = part
end
local startPad = workspace.Course.StartPad
local finishPad = workspace.Course.Finish

Obstacles.start()

---------------------------------------------------------------- signs

local function addSign(part: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(12, 2.4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	gui.MaxDistance = 160
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = gui
end

for stage, part in checkpoints do
	addSign(part, `{stage}. {part:GetAttribute("Title")}`)
end
addSign(finishPad, "FINISH")

---------------------------------------------------------------- leaderboard

local boardGui = Instance.new("SurfaceGui")
boardGui.Face = Enum.NormalId.Right
boardGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
boardGui.PixelsPerStud = 40
boardGui.Parent = workspace.Course.Leaderboard
local boardText = Instance.new("TextLabel")
boardText.Size = UDim2.fromScale(1, 1)
boardText.BackgroundColor3 = Color3.fromRGB(24, 26, 38)
boardText.TextColor3 = Color3.new(1, 1, 1)
boardText.Font = Enum.Font.RobotoMono
boardText.TextSize = 42
boardText.TextYAlignment = Enum.TextYAlignment.Top
boardText.Parent = boardGui

local function refreshBoard()
	local lines = { "", "BEST TIMES", "" }
	local top = BestTimes.top()
	for rank, entry in top do
		table.insert(lines, string.format("%2d  %-20s %8s", rank, entry.name, FormatTime(entry.seconds)))
	end
	if #top == 0 then
		table.insert(lines, "No finishes yet. Be the first!")
	end
	boardText.Text = table.concat(lines, "\n")
end

---------------------------------------------------------------- runs

-- Player attributes (the HUD reads these):
--   Stage       current stage number
--   RunStart    server time the run began, nil while waiting on the start pad
--   FinishTime  seconds taken, nil until finished

local function setStage(player: Player, stage: number)
	player:SetAttribute("Stage", stage)
	player.RespawnLocation = checkpoints[stage]
	player.leaderstats.Stage.Value = stage
end

local function spawnPlayer(player: Player)
	if player.Parent then
		player:LoadCharacterAsync()
	end
end

local function resetRun(player: Player)
	-- Remove the old character first. It is out on the course, so leaving it
	-- there would start the new timer straight away.
	if player.Character then
		player.Character:Destroy()
	end
	player:SetAttribute("RunStart", nil)
	player:SetAttribute("FinishTime", nil)
	setStage(player, 1)
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Once(function()
		task.wait(Config.RespawnDelay)
		if player.Character == character then -- not already replaced by a restart
			spawnPlayer(player)
		end
	end)
end

local function onPlayer(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- Roblox shows this folder in the player list
	local stageValue = Instance.new("IntValue")
	stageValue.Name = "Stage"
	stageValue.Parent = stats
	local bestValue = Instance.new("StringValue")
	bestValue.Name = "Best"
	bestValue.Value = "-"
	bestValue.Parent = stats
	stats.Parent = player

	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	resetRun(player)
	task.spawn(spawnPlayer, player)

	local best = BestTimes.load(player.UserId)
	if best then
		bestValue.Value = FormatTime(best)
	end
end

local function playerFromPart(hit: BasePart): Player?
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if player and humanoid and humanoid.Health > 0 then player else nil
end

for stage, part in checkpoints do
	part.Touched:Connect(function(hit)
		local player = playerFromPart(hit)
		-- Only the next checkpoint counts, so stages can't be skipped.
		if player and player:GetAttribute("Stage") == stage - 1 then
			setStage(player, stage)
		end
	end)
end

finishPad.Touched:Connect(function(hit)
	local player = playerFromPart(hit)
	if not player or player:GetAttribute("Stage") ~= #checkpoints then
		return
	end
	local start = player:GetAttribute("RunStart")
	if not start or player:GetAttribute("FinishTime") then
		return
	end
	local seconds = workspace:GetServerTimeNow() - start
	player:SetAttribute("FinishTime", seconds)

	local best = BestTimes.submit(player.UserId, seconds)
	if player.Parent then
		player.leaderstats.Best.Value = FormatTime(best)
		finishedRemote:FireClient(player, seconds, best)
	end
	refreshBoard()
end)

local lastRestart: { [Player]: number } = {}
restartRemote.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastRestart[player] or -math.huge) < 2 or not player:GetAttribute("Stage") then
		return
	end
	lastRestart[player] = now
	resetRun(player)
	spawnPlayer(player)
end)
-- Each player's own game reports when a spinning bar hits them. This can only
-- kill the player who sent it.
ReplicatedStorage.Remotes.HitSpinner.OnServerEvent:Connect(function(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastRestart[player] = nil
end)

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

local function isOffStartPad(position: Vector3): boolean
	local offset = startPad.CFrame:PointToObjectSpace(position)
	return math.abs(offset.X) > startPad.Size.X / 2 or math.abs(offset.Z) > startPad.Size.Z / 2
end

-- Start timers when players leave the start pad, and catch falls.
task.spawn(function()
	while true do
		task.wait(0.1)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local checkpoint = checkpoints[player:GetAttribute("Stage") or 0]
			if not root or not humanoid or humanoid.Health <= 0 or not checkpoint then
				continue
			end
			if root.Position.Y < checkpoint.Position.Y - Config.FallDistance then
				humanoid.Health = 0
			elseif not player:GetAttribute("RunStart") and isOffStartPad(root.Position) then
				player:SetAttribute("RunStart", workspace:GetServerTimeNow())
			end
		end
	end
end)

while true do
	refreshBoard()
	task.wait(Config.LeaderboardRefresh)
end
