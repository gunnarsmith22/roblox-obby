-- The on-screen timer, stage label, checkpoint message and finish screen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local FormatTime = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FormatTime"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local totalStages = #workspace:WaitForChild("Course"):WaitForChild("Checkpoints"):GetChildren()

local gui = Instance.new("ScreenGui")
gui.Name = "ObbyHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function make(className: string, props: { [string]: any }, parent: Instance): any
	local object = Instance.new(className)
	for key, value in props do
		(object :: any)[key] = value
	end
	object.Parent = parent
	return object
end

local function label(props: { [string]: any }, parent: Instance)
	props.BackgroundTransparency = 1
	props.Font = Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	return make("TextLabel", props, parent)
end

local function restartButton(props: { [string]: any }, parent: Instance)
	props.Font = Enum.Font.FredokaOne
	props.TextColor3 = Color3.new(1, 1, 1)
	props.BackgroundColor3 = Color3.fromRGB(64, 120, 242)
	local object = make("TextButton", props, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, object)
	object.Activated:Connect(function()
		remotes.RestartRun:FireServer()
	end)
end

local panel = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 6),
	Size = UDim2.fromOffset(210, 72),
	BackgroundColor3 = Color3.fromRGB(24, 26, 38),
	BackgroundTransparency = 0.25,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 14) }, panel)
local timerLabel = label({ Size = UDim2.new(1, 0, 0, 44), TextSize = 34, Text = "0:00.00" }, panel)
local stageLabel = label({
	Position = UDim2.fromOffset(0, 42),
	Size = UDim2.new(1, 0, 0, 22),
	TextSize = 18,
	TextColor3 = Color3.fromRGB(190, 200, 225),
	Text = "",
}, panel)

restartButton({
	Text = "Restart run",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 0),
	Size = UDim2.fromOffset(120, 38),
	TextSize = 18,
}, gui)

local toast = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 92),
	Size = UDim2.fromOffset(400, 44),
	TextSize = 32,
	TextColor3 = Color3.fromRGB(120, 255, 150),
	TextTransparency = 1,
	Text = "Checkpoint!",
}, gui)

local finish = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.fromOffset(340, 210),
	BackgroundColor3 = Color3.fromRGB(24, 26, 38),
	BackgroundTransparency = 0.1,
	Visible = false,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 18) }, finish)
label({
	Size = UDim2.new(1, 0, 0, 60),
	TextSize = 34,
	TextColor3 = Color3.fromRGB(255, 214, 84),
	Text = "You finished!",
}, finish)
local result = label({
	Position = UDim2.fromOffset(0, 58),
	Size = UDim2.new(1, 0, 0, 70),
	TextSize = 24,
	Text = "",
}, finish)
restartButton({
	Text = "Play again",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -18),
	Size = UDim2.fromOffset(180, 46),
	TextSize = 22,
}, finish)

local ping = make("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.5 }, SoundService)

local fade = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local lastStage = 1
local function onStage()
	local stage = player:GetAttribute("Stage") or 1
	stageLabel.Text = `Stage {stage} of {totalStages}`
	if stage > lastStage then
		toast.TextTransparency = 0
		TweenService:Create(toast, fade, { TextTransparency = 1 }):Play()
		ping:Play()
	end
	lastStage = stage
end
player:GetAttributeChangedSignal("Stage"):Connect(onStage)
onStage()

remotes.RunFinished.OnClientEvent:Connect(function(seconds: number, best: number)
	local isBest = seconds <= best + 0.001
	local second = if isBest then "New personal best!" else `Best: {FormatTime(best)}`
	result.Text = `Time: {FormatTime(seconds)}\n{second}`
	finish.Visible = true
	panel.Visible = false
	ping:Play()
end)
player:GetAttributeChangedSignal("FinishTime"):Connect(function()
	if not player:GetAttribute("FinishTime") then
		finish.Visible = false
		panel.Visible = true
	end
end)

RunService.RenderStepped:Connect(function()
	local start = player:GetAttribute("RunStart")
	local seconds = player:GetAttribute("FinishTime")
		or (if start then math.max(0, workspace:GetServerTimeNow() - start) else 0)
	timerLabel.Text = FormatTime(seconds)
end)
