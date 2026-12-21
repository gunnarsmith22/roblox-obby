-- Added only by `python tools/build.py --test`. Press Play in Studio and read
-- the Output window: it moves your character around and checks the game's rules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local FormatTime = require(ReplicatedStorage.Shared.FormatTime)
local course = workspace:WaitForChild("Course")

local passed, failed = 0, 0
local function check(name: string, good: any)
	if good then
		passed += 1
	else
		failed += 1
	end
	print(`[SelfTest] {if good then "PASS" else "FAIL"} {name}`)
end

local function waitFor(seconds: number, condition: () -> any): boolean
	local limit = os.clock() + seconds
	repeat
		if condition() then
			return true
		end
		task.wait(0.05)
	until os.clock() > limit
	return false
end

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()

local function alive(): Model?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") then character else nil
end

local function goTo(position: Vector3)
	waitFor(8, alive)
	local character = alive()
	if character then
		character:PivotTo(CFrame.new(position))
		character.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
	end
end

local function above(part: BasePart, height: number?): Vector3
	return part.Position + Vector3.new(0, part.Size.Y / 2 + (height or 4), 0)
end

local function checkpoint(stage: number): BasePart
	return course.Checkpoints[string.format("Checkpoint%02d", stage)]
end

local function diesAt(position: Vector3): boolean
	goTo(position)
	local character = player.Character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local died = waitFor(6, function()
		return humanoid.Health <= 0
	end)
	waitFor(8, function()
		return player.Character ~= character and alive()
	end)
	task.wait(0.5)
	return died
end

local function near(part: BasePart): boolean
	local character = alive()
	return character ~= nil and (character:GetPivot().Position - part.Position).Magnitude < 14
end

check("time format", FormatTime(83.456) == "1:23.45" and FormatTime(5) == "0:05.00")
check("character spawns", waitFor(20, alive))
task.wait(2)
check("spawns at the first checkpoint", near(checkpoint(1)))
check("timer waits on the start pad", player:GetAttribute("RunStart") == nil)

goTo(above(checkpoint(5)))
task.wait(1)
check("skipping ahead doesn't count", player:GetAttribute("Stage") == 1)
check("timer runs after leaving the pad", player:GetAttribute("RunStart") ~= nil)

check("lava kills", diesAt(above(course.Stage03.Lava, 3)))
check("respawns at the current checkpoint", near(checkpoint(1)))
check("falling kills", diesAt(checkpoint(1).Position + Vector3.new(60, 0, 0)))

-- These run while the player is on that stage: teleporting back down from a
-- later checkpoint would count as falling off the course.
local function testMover()
	local mover = course.Stage07.Mover
	local low, high = math.huge, -math.huge
	local y = mover.Position.Y
	goTo(above(mover))
	local worst, lostAt = 0, nil
	for tick = 1, 70 do
		task.wait(0.1)
		low = math.min(low, mover.Position.X)
		high = math.max(high, mover.Position.X)
		local character = alive()
		local offset = if character then character:GetPivot().Position - mover.Position else Vector3.one * 999
		worst = math.max(worst, math.abs(offset.X))
		if not lostAt and (math.abs(offset.X) > 4.5 or math.abs(offset.Y) > 5) then
			lostAt = `{tick / 10}s, offset {offset}`
		end
	end
	check(`mover slides both ways ({math.round(low)} to {math.round(high)})`, low < -7 and high > 7)
	check("mover holds its height", math.abs(mover.Position.Y - y) < 0.3)
	check(`mover carries the player (drift {math.round(worst * 10) / 10}, lost: {lostAt})`, lostAt == nil)
end

local function testVanish()
	local vanish = course.Stage05.Vanish
	goTo(above(vanish))
	check("platform vanishes", waitFor(3, function()
		return not vanish.CanCollide
	end))
	check("platform comes back", waitFor(4, function()
		return vanish.CanCollide
	end))
end

local total = #course.Checkpoints:GetChildren()
for stage = 2, total do
	goTo(above(checkpoint(stage)))
	check(`checkpoint {stage}`, waitFor(3, function()
		return player:GetAttribute("Stage") == stage
	end))
	if stage == 5 then
		testVanish()
	elseif stage == 7 then
		testMover()
	end
end

local bar = CollectionService:GetTagged("Spinner")[1]
-- Stand where the bar only reaches by turning.
check("spinners kill", diesAt(bar.Position + Vector3.new(0, 1.6, 7)))
check("respawns at the last checkpoint", near(checkpoint(total)))
check("lasers kill", diesAt(course.Stage09.Laser.Position + Vector3.new(0, -2, 0)))

goTo(above(course.Finish))
check("finish records a time", waitFor(3, function()
	return player:GetAttribute("FinishTime")
end))
task.wait(1)
check("best time shows", player.leaderstats.Best.Value ~= "-")
check("leaderboard shows it", string.find(course.Leaderboard.SurfaceGui.TextLabel.Text, player.Name, 1, true))

print(`[SelfTest] DONE {passed} passed, {failed} failed`)
