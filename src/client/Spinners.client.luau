-- Turns the spinning bars and checks whether they hit you.
-- This runs on each player's own computer, so a jump that looks clear is clear.
-- (On the server, lag would sometimes kill players who had dodged.) The angle
-- comes from the shared server clock, so everyone sees the bars in the same place.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local hitRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("HitSpinner")
workspace:WaitForChild("Course")

local home: { [BasePart]: CFrame } = {}
local function add(bar: Instance)
	if bar:IsA("BasePart") then
		home[bar] = bar.CFrame
	end
end
CollectionService:GetInstanceAddedSignal("Spinner"):Connect(add)
for _, bar in CollectionService:GetTagged("Spinner") do
	add(bar)
end

local hitCharacter: Model? = nil -- the last character reported, so each is reported once

RunService.PreSimulation:Connect(function()
	local character = player.Character
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { character }

	local now = workspace:GetServerTimeNow()
	for bar, start in home do
		local angle = (now * (bar:GetAttribute("Speed") or 1.5)) % (2 * math.pi)
		bar.CFrame = start * CFrame.Angles(0, angle, 0)
		if character and character ~= hitCharacter and #workspace:GetPartsInPart(bar, overlap) > 0 then
			hitCharacter = character
			hitRemote:FireServer()
		end
	end
end)
