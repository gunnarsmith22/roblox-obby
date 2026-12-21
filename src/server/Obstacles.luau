-- Gives behaviour to tagged parts. To make a new obstacle in Studio, copy an
-- existing one (or add a tag to any part) and adjust its attributes.
--
--   Lava     kills on touch
--   Spinner  rotates and kills.  Speed (radians per second). See Spinners.client.luau
--   Mover    slides.       MoveX, MoveY, MoveZ (studs each way), Period, Phase (0-1)
--   Vanish   disappears shortly after being stepped on
--   Laser    switches on and off.  OnTime, OffTime, Phase (0-1)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)

local Obstacles = {}

local function livingHumanoid(hit: BasePart): Humanoid?
	local character = hit:FindFirstAncestorOfClass("Model")
	if not character or not Players:GetPlayerFromCharacter(character) then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function kill(hit: BasePart)
	local humanoid = livingHumanoid(hit)
	if humanoid then
		humanoid.Health = 0
	end
end

local function setupLava(part: BasePart)
	part.Touched:Connect(kill)
end

type MoverInfo = { goal: AlignPosition, origin: Vector3, travel: Vector3, period: number, phase: number }
local movers: { MoverInfo } = {}

local function setupMover(part: BasePart)
	-- Physically driven (not teleported), so it carries whoever stands on it.
	local attachment = Instance.new("Attachment")
	attachment.Parent = part

	local position = Instance.new("AlignPosition")
	position.Mode = Enum.PositionAlignmentMode.OneAttachment
	position.Attachment0 = attachment
	position.Position = part.Position
	position.MaxForce = math.huge
	position.Responsiveness = 200
	position.Parent = part

	local orientation = Instance.new("AlignOrientation")
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = attachment
	orientation.CFrame = part.CFrame.Rotation
	orientation.RigidityEnabled = true
	orientation.Parent = part

	table.insert(movers, {
		goal = position,
		origin = part.Position,
		travel = Vector3.new(
			part:GetAttribute("MoveX") or 0,
			part:GetAttribute("MoveY") or 0,
			part:GetAttribute("MoveZ") or 0
		),
		period = part:GetAttribute("Period") or 4,
		phase = part:GetAttribute("Phase") or 0,
	})
	part.Anchored = false
	part:SetNetworkOwner(nil)
end

local function setupVanish(part: BasePart)
	local busy = false
	local original = part.Transparency
	part.Touched:Connect(function(hit)
		if busy or not livingHumanoid(hit) then
			return
		end
		busy = true
		TweenService:Create(part, TweenInfo.new(Config.VanishWarning), { Transparency = 0.8 }):Play()
		task.wait(Config.VanishWarning)
		part.CanCollide = false
		part.Transparency = 1
		task.wait(Config.VanishTime)
		part.CanCollide = true
		part.Transparency = original
		busy = false
	end)
end

local function setupLaser(part: BasePart)
	local onTime = part:GetAttribute("OnTime") or 1.2
	local offTime = part:GetAttribute("OffTime") or 1.6
	local on = false
	part.Touched:Connect(function(hit)
		if on then
			kill(hit)
		end
	end)
	task.spawn(function()
		part.Transparency = 0.9
		task.wait((part:GetAttribute("Phase") or 0) * (onTime + offTime))
		while part.Parent do
			on = true
			part.Transparency = 0.25
			-- Touched doesn't fire for someone already standing inside, so look.
			for _, hit in workspace:GetPartsInPart(part) do
				kill(hit)
			end
			task.wait(onTime)
			on = false
			part.Transparency = 0.9
			task.wait(offTime)
		end
	end)
end

local setups = {
	Lava = setupLava,
	Mover = setupMover,
	Vanish = setupVanish,
	Laser = setupLaser,
}

function Obstacles.start()
	for tag, setup in setups do
		for _, part in CollectionService:GetTagged(tag) do
			if part:IsDescendantOf(workspace) then
				setup(part)
			end
		end
	end

	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		for _, mover in movers do
			local swing = math.sin((now / mover.period + mover.phase) * 2 * math.pi)
			mover.goal.Position = mover.origin + mover.travel * swing
		end
	end)
end

return Obstacles
