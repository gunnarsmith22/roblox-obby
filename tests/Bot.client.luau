-- Added only by `python tools/build.py --bot`. Plays the course with normal
-- walking and jumping, to show that every stage can really be beaten.
-- Follows the parts' Order attribute, which the build adds for this purpose.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MAX_TRIES = 5 -- deaths allowed per stage before giving up

local player = Players.LocalPlayer
local controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
controls:Disable()

local course = workspace:WaitForChild("Course")
task.wait(3)
local nodes: { BasePart } = {}
for _, part in course:GetDescendants() do
	local order = part:GetAttribute("Order")
	if order then
		nodes[order] = part
	end
end
print(`[Bot] {#nodes} steps to go`)

local function top(part: BasePart): number
	return part.Position.Y + part.Size.Y / 2
end
local function farEdge(part: BasePart): number
	return part.Position.Z - part.Size.Z / 2
end
local function nearEdge(part: BasePart): number
	return part.Position.Z + part.Size.Z / 2
end

local index = 1 -- the node we are standing on
local deaths = 0
local lastX, lastBarDistance = nil, {}
local stageStart = os.clock()
local stage = 1
local laserWasOn = {}
local finished = false

local function isOn(part: BasePart, root: BasePart): boolean
	local offset = root.Position - part.Position
	local height = root.Position.Y - top(part)
	return math.abs(offset.X) <= part.Size.X / 2 + 1
		and math.abs(offset.Z) <= part.Size.Z / 2 + 1
		and height > 1.5
		and height < 4.5
end

-- What to do about hazards in front: "jump", "wait" or nil.
local function hazard(root: BasePart, dt: number): string?
	for _, lava in CollectionService:GetTagged("Lava") do
		local ahead = root.Position.Z - nearEdge(lava)
		if ahead > 0 and ahead < 2.2 and math.abs(root.Position.Y - lava.Position.Y) < 6 then
			return "jump"
		end
	end
	for _, laser in CollectionService:GetTagged("Laser") do
		local on = laser.Transparency < 0.5
		local ahead = root.Position.Z - laser.Position.Z
		if on then
			laserWasOn[laser] = true
		end
		if ahead > 1.5 and ahead < 4 and math.abs(root.Position.Y - laser.Position.Y) < 8 then
			-- Go only right after seeing it switch off.
			if on or not laserWasOn[laser] then
				return "wait"
			end
		elseif ahead < 0 or ahead > 8 then
			laserWasOn[laser] = nil
		end
	end
	for _, bar in CollectionService:GetTagged("Spinner") do
		local p = bar.CFrame:PointToObjectSpace(root.Position)
		if math.abs(p.Y) < 6 and math.abs(p.X) < bar.Size.X / 2 + 2 then
			local distance = math.abs(p.Z)
			local closing = ((lastBarDistance[bar] or distance) - distance) / dt
			lastBarDistance[bar] = distance
			if closing > 1 and (distance - 1.5) / closing < 0.16 then
				return "jump"
			end
		else
			lastBarDistance[bar] = nil
		end
	end
	return nil
end

-- Pass each sweeper on the side where the bar comes towards us, and change
-- sides in the gap between two sweepers.
local function sweeperTarget(root: BasePart): Vector3?
	local z = root.Position.Z
	local nextBar: BasePart? = nil
	for _, bar in CollectionService:GetTagged("Spinner") do
		if z > bar.Position.Z - 12 and (not nextBar or bar.Position.Z > nextBar.Position.Z) then
			nextBar = bar
		end
	end
	if not nextBar then
		return nil
	end
	local lane = -8 * math.sign(nextBar:GetAttribute("Speed"))
	if math.abs(root.Position.X - lane) > 1.5 and z > nextBar.Position.Z + 11 then
		return Vector3.new(lane, 0, z)
	end
	return Vector3.new(lane, 0, z - 5)
end

local function step(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if finished or not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	local current, nextNode = nodes[index], nodes[index + 1]
	if not nextNode then
		return
	end

	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	if grounded and isOn(nextNode, root) then
		index += 1
		return
	end

	local how = nextNode:GetAttribute("How")
	local aim = Vector3.new(nextNode.Position.X, 0, nearEdge(nextNode) - math.min(3, nextNode.Size.Z / 2))
	if nextNode.Size.X == 24 then
		aim = Vector3.new(-6, 0, aim.Z) -- the first sweeper is safest on the left
	end
	local target = aim
	local jump = false

	if grounded and how ~= "climb" then
		local reach = math.max(0, current.Size.X / 2 - 0.6)
		local launchX = math.clamp(aim.X, current.Position.X - reach, current.Position.X + reach)
		local launch = Vector3.new(launchX, 0, farEdge(current) + 0.5)
		local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
		if how == "walk" then
			target = aim
		elseif (launch - flat).Magnitude < 1 or root.Position.Z < farEdge(current) + 0.5 then
			-- At the edge. With moving platforms, wait until they line up.
			local moving = CollectionService:HasTag(nextNode, "Mover") or CollectionService:HasTag(current, "Mover")
			if moving and math.abs(nextNode.Position.X - root.Position.X) > math.max(0.7, nextNode.Size.X / 2 - 1.5) then
				target = launch
			else
				jump = true
			end
		else
			target = launch
			if current.Size.X == 24 then
				target = sweeperTarget(root) or launch
			end
		end
	end

	local action = hazard(root, dt)
	if action == "wait" then
		humanoid:Move(Vector3.zero)
		return
	end
	if (jump or action == "jump") and grounded then
		humanoid.Jump = true
	end

	local direction = target - Vector3.new(root.Position.X, 0, root.Position.Z)
	humanoid:Move(if direction.Magnitude > 0.4 then direction.Unit else Vector3.zero)
end

local connection = RunService.Heartbeat:Connect(step)

local function report(result: string)
	print(string.format("[Bot] stage %d: %s, %d deaths, %.1fs", stage, result, deaths, os.clock() - stageStart))
	deaths = 0
	stageStart = os.clock()
end

local function goToStage(number: number)
	for i, node in nodes do
		if node:GetAttribute("Stage") == number then
			index = i
			return
		end
	end
	index = 1
end

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Once(function()
		local root = character:FindFirstChild("HumanoidRootPart")
		deaths += 1
		local where = if root then `{root.Position}` else "?"
		print(`[Bot] died in stage {stage} going to step {index + 1} ({nodes[index + 1]}) at {where}`)
		if deaths >= MAX_TRIES then
			report("FAIL")
			connection:Disconnect()
			print("[Bot] DONE stuck")
		end
	end)
end
if player.Character then
	watch(player.Character)
end
player.CharacterAdded:Connect(function(character)
	goToStage(player:GetAttribute("Stage"))
	table.clear(laserWasOn)
	table.clear(lastBarDistance)
	watch(character)
end)

player:GetAttributeChangedSignal("Stage"):Connect(function()
	local new = player:GetAttribute("Stage")
	if new > stage then
		report("PASS")
		stage = new
	end
end)
player:GetAttributeChangedSignal("FinishTime"):Connect(function()
	local seconds = player:GetAttribute("FinishTime")
	if seconds then
		finished = true
		report("PASS")
		task.wait(1)
		game.ReplicatedStorage.Remotes.RestartRun:FireServer()
		task.wait(3)
		local waiting = player:GetAttribute("Stage") == 1 and player:GetAttribute("RunStart") == nil
		print(`[Bot] restart resets the timer: {if waiting then "PASS" else "FAIL"}`)
		print(string.format("[Bot] DONE finished the whole course in %.1fs", seconds))
	end
end)
