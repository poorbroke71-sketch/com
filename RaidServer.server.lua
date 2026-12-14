--[[
	NET CAFE RAID  -  SERVER
	Put this in ServerScriptService as a normal Script (name it RaidServer).
	Set Game Settings > Avatar > R15. Everything else (cafe, PCs, lockers, NPCs, police) is built by this script.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local PathfindingService = game:GetService("PathfindingService")
local Lighting = game:GetService("Lighting")

---------------------------------------------------------------- CONFIG
local CFG = {
	ScorePerSecond = 10,       -- only while seated at a PC
	HitBonus = 5,              -- mini-game target hit
	FirstRaidDelay = 18,
	WarningTime = 12,          -- siren, gamers run to hide, police not here yet
	PatrolTime = 40,           -- police inside the cafe
	NPCCount = 4,
	PlayerSpeed = 20,
	PolicePatrolSpeed = 10,
	PoliceChaseSpeed = 18,
	NPCFleeSpeed = 15,
	SeeRangePlaying = 22,
	SeeRangeAway = 45,
	CatchDistance = 4.5,
	LockerInspectChance = 0.35,
}

---------------------------------------------------------------- REMOTES
local Net = Instance.new("RemoteEvent")
Net.Name = "Net"
Net.Parent = ReplicatedStorage
local Action = Instance.new("RemoteEvent")
Action.Name = "Action"
Action.Parent = ReplicatedStorage

---------------------------------------------------------------- STATE
local lockers, seats, police, npcs, playerData = {}, {}, {}, {}, {}
local raid = { phase = "Idle", wave = 0, nextAt = os.clock() + CFG.FirstRaidDelay }

local world = Instance.new("Folder")
world.Name = "CafeWorld"
world.Parent = workspace
local actors = Instance.new("Folder")
actors.Name = "Actors"
actors.Parent = workspace
local policeFolder = Instance.new("Folder")
policeFolder.Name = "Police"
policeFolder.Parent = actors
local gamerFolder = Instance.new("Folder")
gamerFolder.Name = "Gamers"
gamerFolder.Parent = actors

---------------------------------------------------------------- HELPERS
local function tween(inst, t, props)
	local tw = TweenService:Create(inst, TweenInfo.new(t, Enum.EasingStyle.Quad), props)
	tw:Play()
	return tw
end

local function part(parent, name, size, cf, color, material, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if extra then
		for k, v in pairs(extra) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- Walks a humanoid along a pathfinding route. abort() is polled; returns false if aborted.
local function moveAlong(hum, root, target, abort)
	local path = PathfindingService:CreatePath({ AgentRadius = 2.5, AgentHeight = 5.5, AgentCanJump = false })
	local ok = pcall(function()
		path:ComputeAsync(root.Position, target)
	end)
	local points = {}
	if ok and path.Status == Enum.PathStatus.Success then
		for i, wp in ipairs(path:GetWaypoints()) do
			if i > 1 then
				table.insert(points, wp.Position)
			end
		end
	else
		points = { target }
	end
	for _, pt in ipairs(points) do
		hum:MoveTo(pt)
		local t = 0
		while (flat(root.Position) - flat(pt)).Magnitude > 2.5 and t < 2.5 do
			if not root.Parent then
				return false
			end
			if abort and abort() then
				return false
			end
			t += task.wait(0.05)
		end
	end
	return true
end

---------------------------------------------------------------- WORLD
local function buildWorld()
	local b = workspace:FindFirstChild("Baseplate")
	if b then
		b:Destroy()
	end
	for _, d in ipairs(workspace:GetChildren()) do
		if d:IsA("SpawnLocation") then
			d:Destroy()
		end
	end

	Lighting.ClockTime = 22
	Lighting.Brightness = 1
	Lighting.Ambient = Color3.fromRGB(55, 55, 78)
	Lighting.OutdoorAmbient = Color3.fromRGB(50, 50, 75)

	local concrete = Color3.fromRGB(46, 46, 54)
	local wall = Color3.fromRGB(34, 34, 44)
	part(world, "Floor", Vector3.new(80, 1, 60), CFrame.new(0, -0.5, 0), concrete, Enum.Material.Concrete)
	part(world, "Street", Vector3.new(160, 1, 70), CFrame.new(0, -0.5, 65), Color3.fromRGB(30, 30, 34), Enum.Material.Asphalt)
	part(world, "BackWall", Vector3.new(82, 16, 1), CFrame.new(0, 8, -30.5), wall)
	part(world, "LeftWall", Vector3.new(1, 16, 62), CFrame.new(-40.5, 8, 0), wall)
	part(world, "RightWall", Vector3.new(1, 16, 62), CFrame.new(40.5, 8, 0), wall)
	part(world, "FrontL", Vector3.new(35, 16, 1), CFrame.new(-22.5, 8, 30.5), wall)
	part(world, "FrontR", Vector3.new(35, 16, 1), CFrame.new(22.5, 8, 30.5), wall)
	local lintel = part(world, "Lintel", Vector3.new(10, 6, 1), CFrame.new(0, 13, 30.5), wall)

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.Parent = lintel
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundColor3 = Color3.fromRGB(10, 10, 20)
	tl.TextColor3 = Color3.fromRGB(0, 255, 200)
	tl.TextScaled = true
	tl.Font = Enum.Font.GothamBlack
	tl.Text = "NET CAFE 24H"
	tl.Parent = sg

	-- ceiling lamps
	for _, x in ipairs({ -24, 0, 24 }) do
		for _, z in ipairs({ -15, 5, 22 }) do
			local lamp = part(world, "Lamp", Vector3.new(6, 0.4, 1.2), CFrame.new(x, 15, z), Color3.fromRGB(255, 240, 200), Enum.Material.Neon, { CanCollide = false })
			local pl = Instance.new("PointLight")
			pl.Range = 30
			pl.Brightness = 0.7
			pl.Color = Color3.fromRGB(255, 235, 200)
			pl.Parent = lamp
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(0, 0.5, -16)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Parent = world

	-- PCs
	local function makeDesk(x, z)
		part(world, "Table", Vector3.new(8, 0.5, 3.2), CFrame.new(x, 3, z), Color3.fromRGB(70, 50, 35), Enum.Material.Wood)
		for _, lx in ipairs({ -3.6, 3.6 }) do
			part(world, "Leg", Vector3.new(0.5, 3, 2.8), CFrame.new(x + lx, 1.5, z), Color3.fromRGB(50, 50, 55))
		end
		part(world, "Monitor", Vector3.new(3.4, 2.2, 0.25), CFrame.new(x, 4.6, z - 0.7), Color3.fromRGB(20, 20, 24))
		local screen = part(world, "Screen", Vector3.new(3, 1.8, 0.1), CFrame.new(x, 4.6, z - 0.55), Color3.fromRGB(60, 140, 255), Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(80, 150, 255)
		pl.Range = 14
		pl.Brightness = 1.2
		pl.Parent = screen
		local seat = Instance.new("Seat")
		seat.Name = "PCSeat"
		seat.Size = Vector3.new(3, 0.6, 3)
		seat.CFrame = CFrame.new(x, 1.6, z + 3.4)
		seat.Anchored = true
		seat.Color = Color3.fromRGB(180, 40, 60)
		seat:SetAttribute("PC", true)
		seat.Parent = world
		part(world, "ChairColumn", Vector3.new(0.6, 1.3, 0.6), CFrame.new(x, 0.65, z + 3.4), Color3.fromRGB(40, 40, 40))
		part(world, "ChairBack", Vector3.new(3, 3, 0.4), CFrame.new(x, 3.4, z + 4.8), Color3.fromRGB(180, 40, 60))
		table.insert(seats, seat)
	end
	for _, z in ipairs({ -4, 14 }) do
		for _, x in ipairs({ -24, 0, 24 }) do
			makeDesk(x, z)
		end
	end

	-- Lockers (hiding spots)
	local function makeLocker(pos, outward)
		local cf = CFrame.lookAt(pos, pos + outward)
		local model = Instance.new("Model")
		model.Name = "Locker"
		model.Parent = world
		local metal = Color3.fromRGB(55, 85, 130)
		local function lp(name, size, off)
			return part(model, name, size, cf * CFrame.new(off), metal, Enum.Material.Metal)
		end
		lp("Back", Vector3.new(4.5, 7, 0.3), Vector3.new(0, 3.5, 1.85))
		lp("Left", Vector3.new(0.3, 7, 4), Vector3.new(-2.1, 3.5, 0))
		lp("Right", Vector3.new(0.3, 7, 4), Vector3.new(2.1, 3.5, 0))
		lp("Top", Vector3.new(4.5, 0.3, 4), Vector3.new(0, 7, 0))
		local door = lp("Door", Vector3.new(4.5, 7, 0.3), Vector3.new(0, 3.5, -1.85))
		door.Transparency = 0.45
		door.Color = Color3.fromRGB(85, 125, 185)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Hide"
		prompt.ObjectText = "Locker"
		prompt.HoldDuration = 0.35
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = door
		local L = {
			model = model, door = door, prompt = prompt, occupant = nil, kind = nil, reserved = nil,
			hideCF = cf * CFrame.new(0, 3, 0.3),
			exitCF = cf * CFrame.new(0, 3, -5.5),
			front = (cf * CFrame.new(0, 3, -5.5)).Position,
		}
		table.insert(lockers, L)
	end
	for _, x in ipairs({ -30, -18, -6, 6, 18, 30 }) do
		makeLocker(Vector3.new(x, 0, -27.9), Vector3.new(0, 0, 1))
	end
	makeLocker(Vector3.new(-37.9, 0, -12), Vector3.new(1, 0, 0))
	makeLocker(Vector3.new(37.9, 0, -12), Vector3.new(-1, 0, 0))
end
buildWorld()

local PATROL = {}
for _, x in ipairs({ -30, -12, 12, 30 }) do
	table.insert(PATROL, Vector3.new(x, 3, 7))
	table.insert(PATROL, Vector3.new(x, 3, -12))
end
for _, x in ipairs({ -28, 0, 28 }) do
	table.insert(PATROL, Vector3.new(x, 3, 24))
end
local FLEE = {
	Vector3.new(-34, 3, 26), Vector3.new(34, 3, 26), Vector3.new(-34, 3, -6),
	Vector3.new(34, 3, -6), Vector3.new(-14, 3, -20), Vector3.new(14, 3, -20),
}

local function refresh(L)
	if L.occupant == nil then
		L.prompt.ActionText, L.prompt.ObjectText = "Hide", "Locker"
	elseif L.kind == "npc" then
		L.prompt.ActionText, L.prompt.ObjectText = "Kick out", "Hiding gamer"
	else
		L.prompt.ActionText, L.prompt.ObjectText = "Leave", "Your hiding spot"
	end
end

---------------------------------------------------------------- RIGS + ANIMATION
local ANIM = {
	Idle = "rbxassetid://507766666",
	Walk = "rbxassetid://507777826",
	Run = "rbxassetid://507767714",
	Sit = "rbxassetid://2506281703",
}
local PRIORITY = {
	Idle = Enum.AnimationPriority.Idle,
	Walk = Enum.AnimationPriority.Movement,
	Run = Enum.AnimationPriority.Movement,
	Sit = Enum.AnimationPriority.Action,
}

local function createRig(name, folder, pos, colors)
	local hd = Instance.new("HumanoidDescription")
	hd.HeadColor = Color3.fromRGB(234, 184, 146)
	hd.TorsoColor = colors.torso
	hd.LeftArmColor = colors.arm
	hd.RightArmColor = colors.arm
	hd.LeftLegColor = colors.leg
	hd.RightLegColor = colors.leg
	local model = Players:CreateHumanoidModelFromDescription(hd, Enum.HumanoidRigType.R15)
	model.Name = name
	model:PivotTo(CFrame.new(pos))
	local hum = model:FindFirstChildOfClass("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model.Parent = folder
	local root = model:WaitForChild("HumanoidRootPart")
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	return model, hum, root
end

local function rigAnimator(model)
	local hum = model:WaitForChild("Humanoid")
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local tracks, current = {}, nil
	for k, id in pairs(ANIM) do
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, tr = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if ok and tr then
			tr.Looped = true
			tr.Priority = PRIORITY[k]
			tracks[k] = tr
		end
	end
	local function play(name)
		if current == name then
			return
		end
		if current and tracks[current] then
			tracks[current]:Stop(0.15)
		end
		current = name
		if tracks[name] then
			tracks[name]:Play(0.15)
		end
	end
	hum.Running:Connect(function(speed)
		if hum.Sit then
			return
		end
		if speed > 14 then
			play("Run")
		elseif speed > 0.5 then
			play("Walk")
		else
			play("Idle")
		end
	end)
	hum.Seated:Connect(function(active)
		play(active and "Sit" or "Idle")
	end)
	play("Idle")
	return { play = play }
end

---------------------------------------------------------------- GRAB / CONFRONTATION ANIMATION
local armCache = setmetatable({}, { __mode = "k" })
local function setArms(model, deg, t)
	for _, name in ipairs({ "RightShoulder", "LeftShoulder" }) do
		local m = model:FindFirstChild(name, true)
		if m and m:IsA("Motor6D") then
			armCache[m] = armCache[m] or m.C0
			TweenService:Create(m, TweenInfo.new(t), { C0 = armCache[m] * CFrame.Angles(math.rad(deg), 0, 0) }):Play()
		end
	end
end

-- Police lunges at the victim, victim throws hands up, gets spun around and cuffed.
local function grab(p, vModel, vRoot)
	local pos = vRoot.Position
	local dir = flat(p.root.Position - pos)
	dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, 1)
	vRoot.Anchored = true
	p.root.Anchored = true
	p.hum:MoveTo(p.root.Position)
	vRoot.CFrame = CFrame.lookAt(pos, pos + dir)
	p.root.CFrame = CFrame.lookAt(pos + dir * 5, pos)
	tween(p.root, 0.3, { CFrame = CFrame.lookAt(pos + dir * 2.5, pos) })
	setArms(p.model, 85, 0.25)
	setArms(vModel, 165, 0.25)
	task.wait(0.55)
	tween(vRoot, 0.6, { CFrame = CFrame.lookAt(pos, pos - dir) })
	setArms(vModel, -30, 0.4)
	setArms(p.model, 60, 0.4)
	task.wait(1.0)
end

---------------------------------------------------------------- BUST (player) + ARREST (NPC)
local function bust(pd, p)
	if pd.state == "Caught" or p.busy then
		return
	end
	local char = pd.player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) then
		return
	end
	pd.state = "Caught"
	p.busy = true
	if hum.SeatPart then
		hum.Sit = false
		hum.Jump = true
		task.wait(0.1)
	end
	Net:FireClient(pd.player, "Busted", p.model)
	Net:FireAllClients("Sfx", "Grab", root.Position)
	grab(p, char, root)
	pd.best = math.max(pd.best, pd.score)
	Net:FireClient(pd.player, "GameOver", pd.score, pd.best)
	task.delay(4, function()
		setArms(p.model, 0, 0.3)
		if p.root.Parent then
			p.root.Anchored = false
		end
		p.busy = false
	end)
end

local function arrest(p, npc)
	if p.busy or npc.state == "Arrested" or not npc.model.Parent then
		return
	end
	p.busy = true
	npc.state = "Arrested"
	Net:FireAllClients("Sfx", "Arrest", npc.root.Position)
	grab(p, npc.model, npc.root)
	task.wait(0.6)
	for _, d in ipairs(npc.model:GetDescendants()) do
		if d:IsA("BasePart") then
			TweenService:Create(d, TweenInfo.new(0.8), { Transparency = 1 }):Play()
		end
	end
	task.wait(0.9)
	npc.model:Destroy()
	setArms(p.model, 0, 0.3)
	p.root.Anchored = false
	p.busy = false
end

---------------------------------------------------------------- POLICE SENSES
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function canSee(p, pd)
	if pd.state ~= "Playing" and pd.state ~= "Away" then
		return false
	end
	if os.clock() < pd.safeUntil then
		return false
	end
	local char = pd.player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	local from = p.root.Position + Vector3.new(0, 1.5, 0)
	local diff = root.Position - from
	local d = diff.Magnitude
	local range = pd.state == "Playing" and CFG.SeeRangePlaying or CFG.SeeRangeAway
	if d > range then
		return false
	end
	if d < 9 then
		return true
	end
	if p.root.CFrame.LookVector:Dot(diff.Unit) < 0.1 then
		return false
	end
	rayParams.FilterDescendantsInstances = { actors, char }
	return workspace:Raycast(from, diff, rayParams) == nil
end

local function anyFleeing()
	for _, n in ipairs(npcs) do
		if n.state == "Fleeing" then
			return true
		end
	end
	return false
end
local function stay()
	return raid.phase == "Active" or anyFleeing()
end

local function pickTarget(p)
	local bestNPC, bd = nil, math.huge
	for _, npc in ipairs(npcs) do
		if npc.state == "Fleeing" and npc.model.Parent then
			local d = (npc.root.Position - p.root.Position).Magnitude
			if d < bd then
				bestNPC, bd = npc, d
			end
		end
	end
	local seenPD
	for _, pd in pairs(playerData) do
		if canSee(p, pd) then
			seenPD = seenPD or pd
			local root = pd.player.Character and pd.player.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - p.root.Position).Magnitude < 8 then
				return { kind = "player", pd = pd }
			end
		end
	end
	if bestNPC then
		return { kind = "npc", npc = bestNPC } -- the decoy wins over a faraway player
	end
	if seenPD then
		return { kind = "player", pd = seenPD }
	end
	if p.inspect then
		return { kind = "locker", locker = p.inspect }
	end
	return nil
end

---------------------------------------------------------------- LOCKERS
local function leaveLocker(pd)
	local L = pd.locker
	if not L then
		return
	end
	L.occupant, L.kind, pd.locker = nil, nil, nil
	refresh(L)
	local root = pd.player.Character and pd.player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = L.exitCF
		root.Anchored = false
	end
	if pd.state == "Hiding" then
		pd.state = "Away"
	end
end

local function enterLocker(pd, L)
	if pd.state == "Caught" or L.occupant or L.reserved then
		return
	end
	local char = pd.player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) then
		return
	end
	if hum.SeatPart then
		hum.Sit = false
		hum.Jump = true
		task.wait(0.15)
	end
	pd.state, pd.locker = "Hiding", L
	L.occupant, L.kind = pd.player, "player"
	refresh(L)
	root.Anchored = true
	root.CFrame = L.hideCF
	for _, p in ipairs(police) do -- police who watched you run in go straight to that locker
		if p.chasing == pd and not p.busy then
			p.inspect = L
		end
	end
end

---------------------------------------------------------------- POLICE ACTIONS
local function chasePlayer(p, pd)
	p.chasing = pd
	p.hum.WalkSpeed = CFG.PoliceChaseSpeed + raid.wave * 0.3
	Net:FireClient(pd.player, "Spotted")
	local lost = 0
	while stay() and not p.busy and pd.state ~= "Hiding" and pd.state ~= "Caught" and p.model.Parent do
		local root = pd.player.Character and pd.player.Character:FindFirstChild("HumanoidRootPart")
		if not root then
			break
		end
		if (root.Position - p.root.Position).Magnitude < CFG.CatchDistance then
			bust(pd, p)
			break
		end
		if canSee(p, pd) then
			lost = 0
		else
			lost += 0.5
			if lost > 2.5 then
				break
			end
		end
		local s = os.clock()
		moveAlong(p.hum, p.root, root.Position, function()
			return os.clock() - s > 0.5 or p.busy or (root.Position - p.root.Position).Magnitude < CFG.CatchDistance
		end)
	end
	p.chasing = nil
	p.hum.WalkSpeed = CFG.PolicePatrolSpeed
end

local function chaseNPC(p, npc)
	while stay() and not p.busy and npc.state == "Fleeing" and npc.model.Parent and p.model.Parent do
		local pressure = os.clock() - (npc.fleeStart or os.clock())
		p.hum.WalkSpeed = math.min(28, CFG.PoliceChaseSpeed + pressure * 0.6)
		if (npc.root.Position - p.root.Position).Magnitude < CFG.CatchDistance then
			arrest(p, npc)
			break
		end
		local s = os.clock()
		moveAlong(p.hum, p.root, npc.root.Position, function()
			return os.clock() - s > 0.5 or p.busy or npc.state ~= "Fleeing"
				or (npc.root.Position - p.root.Position).Magnitude < CFG.CatchDistance
		end)
	end
	p.hum.WalkSpeed = CFG.PolicePatrolSpeed
end

local function inspectLocker(p, L)
	p.inspect = nil
	p.hum.WalkSpeed = CFG.PolicePatrolSpeed + 2
	local reached = moveAlong(p.hum, p.root, L.front, function()
		return p.busy or not stay() or pickTarget(p) ~= nil
	end)
	p.hum.WalkSpeed = CFG.PolicePatrolSpeed
	if not reached then
		return
	end
	p.root.CFrame = CFrame.lookAt(p.root.Position, flat(L.door.Position) + Vector3.new(0, p.root.Position.Y, 0))
	task.wait(0.8)
	L.door.CanCollide = false
	tween(L.door, 0.3, { Transparency = 1 })
	task.wait(0.5)
	if L.occupant and not p.busy then
		if L.kind == "player" then
			local pd = playerData[L.occupant]
			if pd then
				leaveLocker(pd)
				bust(pd, p)
			end
		elseif L.kind == "npc" then
			local npc = L.occupant
			L.occupant, L.kind = nil, nil
			refresh(L)
			npc.state = "Arrested-pending"
			npc.root.Anchored = false
			npc.root.CFrame = L.exitCF
			npc.state = "Fleeing"
			arrest(p, npc)
		end
	end
	task.wait(0.3)
	L.door.CanCollide = true
	tween(L.door, 0.3, { Transparency = 0.45 })
end

local function patrolStep(p)
	p.hum.WalkSpeed = CFG.PolicePatrolSpeed
	if math.random() < CFG.LockerInspectChance then
		p.inspect = lockers[math.random(#lockers)]
		return
	end
	moveAlong(p.hum, p.root, PATROL[math.random(#PATROL)], function()
		return p.busy or not stay() or pickTarget(p) ~= nil
	end)
	task.wait(math.random() * 1.5)
end

local function policeLoop(p)
	moveAlong(p.hum, p.root, Vector3.new(0, 3, 24), nil)
	while p.model.Parent and (stay() or p.busy) do
		if p.busy then
			task.wait(0.2)
		else
			local tgt = pickTarget(p)
			if tgt then
				if tgt.kind == "npc" then
					chaseNPC(p, tgt.npc)
				elseif tgt.kind == "player" then
					chasePlayer(p, tgt.pd)
				else
					inspectLocker(p, tgt.locker)
				end
			else
				patrolStep(p)
			end
		end
		task.wait()
	end
	while p.busy do
		task.wait(0.2)
	end
	if p.model.Parent then
		p.hum.WalkSpeed = 12
		moveAlong(p.hum, p.root, Vector3.new(0, 3, 26), nil)
		moveAlong(p.hum, p.root, Vector3.new(0, 3, 72), nil)
		p.model:Destroy()
	end
	local i = table.find(police, p)
	if i then
		table.remove(police, i)
	end
end

local function spawnPolice(idx)
	local model, hum, root = createRig("Police", policeFolder, Vector3.new(-4 + (idx - 1) * 4, 3, 72), {
		torso = Color3.fromRGB(25, 40, 90), arm = Color3.fromRGB(25, 40, 90), leg = Color3.fromRGB(15, 20, 45),
	})
	local head = model:WaitForChild("Head")
	local cap = part(model, "Cap", Vector3.new(1.5, 0.45, 1.5), head.CFrame * CFrame.new(0, 0.65, 0), Color3.fromRGB(15, 20, 45), nil, { Anchored = false, CanCollide = false, Massless = true })
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = head, cap
	weld.Parent = cap
	local light = Instance.new("PointLight")
	light.Range, light.Brightness = 16, 2
	light.Parent = cap
	task.spawn(function()
		local red = true
		while cap.Parent do
			light.Color = red and Color3.fromRGB(255, 40, 40) or Color3.fromRGB(40, 80, 255)
			red = not red
			task.wait(0.25)
		end
	end)
	hum.WalkSpeed = CFG.PolicePatrolSpeed
	local p = { model = model, hum = hum, root = root, busy = false, inspect = nil, chasing = nil }
	p.anim = rigAnimator(model)
	table.insert(police, p)
	policeLoop(p)
end

---------------------------------------------------------------- NPC GAMERS
local GAMER_COLORS = {
	Color3.fromRGB(200, 60, 60), Color3.fromRGB(60, 160, 90),
	Color3.fromRGB(220, 170, 40), Color3.fromRGB(150, 80, 200),
}

local function spawnNPC(i)
	local home = seats[i]
	local c = GAMER_COLORS[(i - 1) % #GAMER_COLORS + 1]
	local model, hum, root = createRig("Gamer" .. i, gamerFolder, (home.CFrame * CFrame.new(0, 3, 0)).Position, {
		torso = c, arm = c, leg = Color3.fromRGB(40, 40, 60),
	})
	root.CFrame = home.CFrame * CFrame.new(0, 3, 0)
	local npc = { id = i, home = home, model = model, hum = hum, root = root, state = "Gaming" }
	npc.anim = rigAnimator(model)
	npcs[i] = npc
	task.wait(0.2)
	home:Sit(hum)
end

local function npcHide(npc)
	if npc.state ~= "Gaming" or not npc.model.Parent then
		return
	end
	local best, bd
	for _, L in ipairs(lockers) do
		if not L.occupant and not L.reserved then
			local d = (L.front - npc.root.Position).Magnitude
			if not bd or d < bd then
				best, bd = L, d
			end
		end
	end
	if not best then
		return
	end
	best.reserved = npc
	npc.state, npc.locker = "GoingToHide", best
	npc.hum.Sit = false
	npc.hum.Jump = true
	npc.hum.WalkSpeed = 14
	task.wait(0.4)
	moveAlong(npc.hum, npc.root, best.front, function()
		return npc.state ~= "GoingToHide"
	end)
	best.reserved = nil
	if npc.state ~= "GoingToHide" then
		return
	end
	npc.root.Anchored = true
	npc.root.CFrame = best.hideCF
	npc.state = "Hidden"
	best.occupant, best.kind = npc, "npc"
	refresh(best)
end

local function npcReturn(npc)
	if npc.state ~= "Hidden" then
		return
	end
	local L = npc.locker
	if L then
		L.occupant, L.kind = nil, nil
		refresh(L)
		npc.root.CFrame = L.exitCF
	end
	npc.locker = nil
	npc.root.Anchored = false
	npc.state = "Returning"
	npc.hum.WalkSpeed = 14
	local seat = npc.home
	if seat.Occupant then
		seat = nil
		for _, s in ipairs(seats) do
			if not s.Occupant then
				seat = s
				break
			end
		end
	end
	if seat then
		moveAlong(npc.hum, npc.root, seat.Position + Vector3.new(3, 1.4, 0), nil)
		seat:Sit(npc.hum)
	end
	npc.state = "Gaming"
end

local function fleeLoop(npc)
	npc.fleeStart = os.clock()
	while npc.state == "Fleeing" and npc.model.Parent do
		if os.clock() - npc.fleeStart > 30 then -- safety net, should never happen
			npc.state = "Hidden"
			npc.root.Anchored = true
			npcReturn(npc)
			return
		end
		local best, bd = nil, -1
		for _, pt in ipairs(FLEE) do
			local near = math.huge
			for _, p in ipairs(police) do
				near = math.min(near, (p.root.Position - pt).Magnitude)
			end
			near += math.random() * 12
			if near > bd and (pt - npc.root.Position).Magnitude > 8 then
				best, bd = pt, near
			end
		end
		local s = os.clock()
		moveAlong(npc.hum, npc.root, best or FLEE[1], function()
			return npc.state ~= "Fleeing" or os.clock() - s > 1.5
		end)
	end
end

local function kickNPC(L)
	local npc = L.occupant
	if not npc or L.kind ~= "npc" then
		return
	end
	L.occupant, L.kind = nil, nil
	refresh(L)
	npc.state, npc.locker = "Fleeing", nil
	npc.root.CFrame = L.exitCF
	npc.root.Anchored = false
	npc.hum.WalkSpeed = CFG.NPCFleeSpeed
	Net:FireAllClients("Sfx", "Kick", npc.root.Position)
	task.spawn(fleeLoop, npc)
end

---------------------------------------------------------------- LOCKER PROMPTS
for _, L in ipairs(lockers) do
	L.prompt.Triggered:Connect(function(player)
		local pd = playerData[player]
		if not pd or pd.state == "Caught" then
			return
		end
		if L.occupant == nil then
			if pd.state ~= "Hiding" then
				enterLocker(pd, L)
			end
		elseif L.kind == "npc" then
			if raid.phase == "Active" and #police > 0 and pd.state ~= "Hiding" then
				kickNPC(L)
			else
				Net:FireClient(player, "Toast", "Wait until the police are inside, then kick them out!")
			end
		elseif L.occupant == player then
			leaveLocker(pd)
		end
	end)
end

---------------------------------------------------------------- PLAYERS
local function onPlayer(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player
	local sv = Instance.new("IntValue")
	sv.Name = "Score"
	sv.Parent = ls
	local pd = {
		player = player, state = "Away", scoreF = 0, score = 0, best = 0,
		safeUntil = os.clock() + 4, locker = nil, lastHit = 0, scoreVal = sv,
	}
	playerData[player] = pd
	local function onChar(char)
		local hum = char:WaitForChild("Humanoid")
		hum.WalkSpeed = CFG.PlayerSpeed
		pd.state, pd.locker = "Away", nil
		pd.safeUntil = os.clock() + 4
	end
	player.CharacterAdded:Connect(onChar)
	if player.Character then
		task.spawn(onChar, player.Character)
	end
	player.CharacterRemoving:Connect(function()
		if pd.locker then
			pd.locker.occupant, pd.locker.kind = nil, nil
			refresh(pd.locker)
			pd.locker = nil
		end
	end)
end
Players.PlayerAdded:Connect(onPlayer)
for _, pl in ipairs(Players:GetPlayers()) do
	onPlayer(pl)
end
Players.PlayerRemoving:Connect(function(pl)
	local pd = playerData[pl]
	if pd and pd.locker then
		pd.locker.occupant, pd.locker.kind = nil, nil
		refresh(pd.locker)
	end
	playerData[pl] = nil
end)

Action.OnServerEvent:Connect(function(player, kind)
	local pd = playerData[player]
	if not pd then
		return
	end
	if kind == "Restart" and pd.state == "Caught" then
		pd.scoreF, pd.score = 0, 0
		pd.scoreVal.Value = 0
		player:LoadCharacter()
		Net:FireClient(player, "Restarted")
	elseif kind == "Hit" and pd.state == "Playing" and os.clock() - pd.lastHit > 0.15 then
		pd.lastHit = os.clock()
		pd.scoreF += CFG.HitBonus
	end
end)

---------------------------------------------------------------- STATE / SCORING / HUD LOOP
task.spawn(function()
	local last, hudAcc = os.clock(), 0
	while true do
		task.wait(0.1)
		local now = os.clock()
		local dt = now - last
		last = now
		hudAcc += dt
		for player, pd in pairs(playerData) do
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if pd.state ~= "Hiding" and pd.state ~= "Caught" then
				local seat = hum and hum.SeatPart
				pd.state = (seat and seat:GetAttribute("PC")) and "Playing" or "Away"
			end
			-- points ONLY while seated and playing. Hiding / away / caught = no points.
			if pd.state == "Playing" then
				pd.scoreF += dt * CFG.ScorePerSecond * (1 + 0.1 * raid.wave)
			end
			pd.score = math.floor(pd.scoreF)
			pd.scoreVal.Value = pd.score
			if hudAcc >= 0.25 then
				Net:FireClient(player, "Hud", {
					state = pd.state, score = pd.score, best = pd.best,
					wave = raid.wave, phase = raid.phase,
					cd = math.max(0, math.ceil(raid.nextAt - now)),
				})
			end
		end
		if hudAcc >= 0.25 then
			hudAcc = 0
		end
	end
end)

---------------------------------------------------------------- RAID DIRECTOR
local function runDirector()
	task.wait(CFG.FirstRaidDelay)
	while true do
		raid.wave += 1
		raid.phase = "Warning"
		raid.nextAt = os.clock() + CFG.WarningTime
		Net:FireAllClients("Raid", "Warning", raid.wave)
		for _, npc in ipairs(npcs) do
			task.delay(math.random() * 5, function()
				npcHide(npc)
			end)
		end
		task.wait(CFG.WarningTime)

		local patrol = CFG.PatrolTime + raid.wave * 2
		raid.phase = "Active"
		raid.nextAt = os.clock() + patrol
		Net:FireAllClients("Raid", "Active", raid.wave)
		for i = 1, math.min(3, 1 + math.floor((raid.wave - 1) / 2)) do
			task.spawn(spawnPolice, i)
			task.wait(1.2)
		end
		task.wait(patrol)

		raid.phase = "Leaving"
		Net:FireAllClients("Raid", "Leaving")
		local t0 = os.clock()
		repeat
			task.wait(0.5)
		until #police == 0 or os.clock() - t0 > 50
		for _, p in ipairs(police) do
			p.model:Destroy()
		end
		table.clear(police)

		raid.phase = "Idle"
		raid.nextAt = os.clock() + math.max(10, 24 - raid.wave * 1.5)
		Net:FireAllClients("Raid", "Clear")
		for i = 1, CFG.NPCCount do
			local npc = npcs[i]
			if not npc or not npc.model.Parent or npc.state == "Arrested" then
				task.spawn(spawnNPC, i)
			elseif npc.state == "Hidden" then
				task.spawn(npcReturn, npc)
			end
		end
		task.wait(math.max(10, 24 - raid.wave * 1.5))
	end
end

for i = 1, CFG.NPCCount do
	spawnNPC(i)
end
task.spawn(runDirector)
