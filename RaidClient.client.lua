--[[
	NET CAFE RAID  -  CLIENT
	Put this in StarterPlayer > StarterPlayerScripts as a LocalScript (name it RaidClient).

	AUDIO NOTE: Roblox cannot generate raw waveforms at runtime, so "synthesized" sound here means every effect is
	built procedurally from a few tiny base clips: randomized pitch/volume, timed rhythms (footsteps scale with
	movement speed, siren alternates two pitches), muffle/reverb effects for distance, and 3D roll-off.
	Swap any entry in SOUND with your own asset id (rbxassetid://...) if you want different timbres.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Net = ReplicatedStorage:WaitForChild("Net")
local Action = ReplicatedStorage:WaitForChild("Action")
local actors = Workspace:WaitForChild("Actors")
local policeFolder = actors:WaitForChild("Police")
local gamerFolder = actors:WaitForChild("Gamers")
local camera = Workspace.CurrentCamera

---------------------------------------------------------------- SOUND SOURCES (built-in Roblox clips)
local SOUND = {
	Footstep = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Key = "rbxasset://sounds/clickfast.wav",
	Mouse = "rbxasset://sounds/button.wav",
	Siren = "rbxasset://sounds/electronicpingshort.wav",
	Hum = "rbxasset://sounds/bass.mp3",
	Murmur = "rbxasset://sounds/uuhhh.mp3",
	Thud = "rbxasset://sounds/impact_water.mp3",
	Cuff = "rbxasset://sounds/switch.wav",
	Boom = "rbxasset://sounds/bass.mp3",
}

local rng = Random.new()

local function emit(id, o)
	o = o or {}
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = o.vol or 0.5
	s.PlaybackSpeed = o.speed or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = o.min or 8
	s.RollOffMaxDistance = o.max or 90
	if o.muffle then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.HighGain, eq.MidGain = -25, -6
		eq.Parent = s
	end
	if o.reverb then
		local rv = Instance.new("ReverbSoundEffect")
		rv.DecayTime, rv.WetLevel = 2.5, -4
		rv.Parent = s
	end
	local host = SoundService
	if typeof(o.at) == "Instance" then
		host = o.at
	elseif typeof(o.at) == "Vector3" then
		host = Instance.new("Part")
		host.Anchored, host.CanCollide, host.CanQuery, host.CanTouch = true, false, false, false
		host.Transparency = 1
		host.Size = Vector3.one * 0.2
		host.Position = o.at
		host.Parent = Workspace
		Debris:AddItem(host, 6)
	end
	s.Parent = host
	s:Play()
	Debris:AddItem(s, 6)
end

---------------------------------------------------------------- HUD
local gui = Instance.new("ScreenGui")
gui.Name = "RaidHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local FONT = Enum.Font.GothamBold
local function corner(p, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 10) }, p)
end

local danger = make("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 0, 0),
	BackgroundTransparency = 1, BorderSizePixel = 0, Active = false,
}, gui)

local panel = make("Frame", {
	Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(250, 92),
	BackgroundColor3 = Color3.fromRGB(12, 12, 22), BackgroundTransparency = 0.2, BorderSizePixel = 0,
}, gui)
corner(panel)
local scoreLbl = make("TextLabel", {
	Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 36), BackgroundTransparency = 1,
	Text = "SCORE 0", TextColor3 = Color3.new(1, 1, 1), Font = FONT, TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left,
}, panel)
local stateLbl = make("TextLabel", {
	Position = UDim2.fromOffset(12, 44), Size = UDim2.new(1, -24, 0, 20), BackgroundTransparency = 1,
	Text = "AWAY - NO POINTS", TextColor3 = Color3.fromRGB(255, 220, 90), Font = FONT, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
}, panel)
local bestLbl = make("TextLabel", {
	Position = UDim2.fromOffset(12, 66), Size = UDim2.new(1, -24, 0, 18), BackgroundTransparency = 1,
	Text = "WAVE 0   BEST 0", TextColor3 = Color3.fromRGB(170, 170, 190), Font = FONT, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
}, panel)

local banner = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(440, 44),
	BackgroundColor3 = Color3.fromRGB(40, 40, 60), BackgroundTransparency = 0.15, BorderSizePixel = 0,
}, gui)
corner(banner)
local bannerLbl = make("TextLabel", {
	Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", TextColor3 = Color3.new(1, 1, 1),
	Font = FONT, TextSize = 20,
}, banner)
local hintLbl = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Size = UDim2.fromOffset(520, 22),
	BackgroundTransparency = 1, Text = "", TextColor3 = Color3.fromRGB(255, 230, 160), Font = FONT, TextSize = 15,
}, gui)

make("TextLabel", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.fromOffset(420, 40),
	BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(200, 200, 215), Font = FONT, TextSize = 13,
	TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom,
	Text = "Walk into a chair to play and score.  Hold E on a locker to hide, or to kick out a hiding gamer as a decoy.",
}, gui)

local toastLbl = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(460, 40),
	BackgroundColor3 = Color3.fromRGB(12, 12, 22), BackgroundTransparency = 0.2, TextColor3 = Color3.new(1, 1, 1),
	Font = FONT, TextSize = 18, Visible = false,
}, gui)
corner(toastLbl)
local toastId = 0
local function toast(text)
	toastId += 1
	local id = toastId
	toastLbl.Text = text
	toastLbl.Visible = true
	task.delay(2.5, function()
		if id == toastId then
			toastLbl.Visible = false
		end
	end)
end

local spottedLbl = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(500, 70),
	BackgroundTransparency = 1, Text = "SPOTTED!", TextColor3 = Color3.fromRGB(255, 60, 60), Font = Enum.Font.GothamBlack,
	TextSize = 56, TextTransparency = 1, TextStrokeTransparency = 1,
}, gui)

-- PC mini-game: only visible while seated.  Clicking targets = bonus points (server validates).
local mg = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(340, 180),
	BackgroundColor3 = Color3.fromRGB(8, 14, 30), BorderSizePixel = 0, Visible = false,
}, gui)
corner(mg, 8)
make("UIStroke", { Color = Color3.fromRGB(60, 140, 255), Thickness = 2 }, mg)
make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Text = "NEON BLASTER.EXE  -  click the targets!",
	TextColor3 = Color3.fromRGB(110, 180, 255), Font = FONT, TextSize = 14,
}, mg)
local target = make("TextButton", {
	Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Color3.fromRGB(255, 80, 120), Text = "", AutoButtonColor = false,
}, mg)
corner(target, 17)
local function moveTarget()
	target.Position = UDim2.new(rng:NextNumber(0.03, 0.88), 0, rng:NextNumber(0.2, 0.78), 0)
end
moveTarget()

local hud = { state = "Away", phase = "Idle" }

local function floatText(text)
	local l = make("TextLabel", {
		Position = target.Position, Size = UDim2.fromOffset(60, 20), BackgroundTransparency = 1, Text = text,
		TextColor3 = Color3.fromRGB(120, 255, 160), Font = FONT, TextSize = 18,
	}, mg)
	TweenService:Create(l, TweenInfo.new(0.6), { Position = l.Position - UDim2.fromOffset(0, 30), TextTransparency = 1 }):Play()
	Debris:AddItem(l, 0.7)
end

target.Activated:Connect(function()
	if hud.state ~= "Playing" then
		return
	end
	Action:FireServer("Hit")
	emit(SOUND.Mouse, { vol = 0.5, speed = rng:NextNumber(1.5, 1.8) })
	floatText("+5")
	moveTarget()
end)

-- Game over screen
local over = make("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 0, 0), BackgroundTransparency = 0.25,
	BorderSizePixel = 0, Visible = false, ZIndex = 10,
}, gui)
make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromOffset(600, 90),
	BackgroundTransparency = 1, Text = "GAME OVER", TextColor3 = Color3.fromRGB(255, 70, 70),
	Font = Enum.Font.GothamBlack, TextSize = 80, ZIndex = 11,
}, over)
make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(600, 30),
	BackgroundTransparency = 1, Text = "The police caught you red-handed.", TextColor3 = Color3.fromRGB(230, 200, 200),
	Font = FONT, TextSize = 20, ZIndex = 11,
}, over)
local finalLbl = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(600, 40),
	BackgroundTransparency = 1, Text = "", TextColor3 = Color3.new(1, 1, 1), Font = FONT, TextSize = 28, ZIndex = 11,
}, over)
local restartBtn = make("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.65), Size = UDim2.fromOffset(240, 56),
	BackgroundColor3 = Color3.fromRGB(60, 160, 255), Text = "PLAY AGAIN", TextColor3 = Color3.new(1, 1, 1),
	Font = FONT, TextSize = 24, ZIndex = 11,
}, over)
corner(restartBtn, 12)
restartBtn.Activated:Connect(function()
	Action:FireServer("Restart")
end)

local bustedLbl = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 120),
	BackgroundTransparency = 1, Text = "BUSTED!", TextColor3 = Color3.fromRGB(255, 50, 50),
	Font = Enum.Font.GothamBlack, TextSize = 110, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 9,
}, gui)

---------------------------------------------------------------- SIREN (distant, two-tone pulses)
local siren = { on = false, vol = 0.4 }
task.spawn(function()
	local hi = false
	while true do
		if siren.on then
			hi = not hi
			local pos = Vector3.new(math.sin(os.clock() * 0.2) * 80, 10, 125)
			emit(SOUND.Siren, {
				at = pos, vol = siren.vol * 2, speed = hi and 1.35 or 0.95,
				min = 60, max = 400, muffle = true, reverb = true,
			})
			task.wait(0.5)
		else
			task.wait(0.25)
		end
	end
end)

---------------------------------------------------------------- FOOTSTEPS (police + player running)
local timers = setmetatable({}, { __mode = "k" })
local selfTimer = 0

RunService.Heartbeat:Connect(function(dt)
	for _, m in ipairs(policeFolder:GetChildren()) do
		local root = m:FindFirstChild("HumanoidRootPart")
		if root then
			local vel = root.AssemblyLinearVelocity
			local v = Vector3.new(vel.X, 0, vel.Z).Magnitude
			if v > 3 then
				timers[m] = (timers[m] or 0) + dt
				if timers[m] >= 4.6 / v then
					timers[m] = 0
					emit(SOUND.Footstep, {
						at = root, vol = 0.9, speed = 0.78 + rng:NextNumber(0, 0.15), min = 6, max = 75,
					})
				end
			end
		end
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 and not hum.Sit and not root.Anchored and hum.FloorMaterial ~= Enum.Material.Air then
		local vel = root.AssemblyLinearVelocity
		local v = Vector3.new(vel.X, 0, vel.Z).Magnitude
		if v > 6 then
			selfTimer += dt
			if selfTimer >= 4.8 / v then
				selfTimer = 0
				emit(SOUND.Footstep, {
					at = root, vol = v > 14 and 0.8 or 0.5, speed = 1.05 + rng:NextNumber(0, 0.25), min = 5, max = 40,
				})
			end
		end
	else
		selfTimer = 0
	end
end)

-- silence Roblox's built-in footstep sounds so only ours play (best effort)
task.spawn(function()
	local ps = player:WaitForChild("PlayerScripts")
	local def = ps:WaitForChild("RbxCharacterSounds", 5)
	if def then
		pcall(function()
			def.Disabled = true
		end)
	end
end)
local function muteDefaultSounds(char)
	local head = char:WaitForChild("Head", 5)
	local r = head and head:WaitForChild("Running", 5)
	if r then
		r.Volume = 0
	end
end
player.CharacterAdded:Connect(muteDefaultSounds)
if player.Character then
	task.spawn(muteDefaultSounds, player.Character)
end

---------------------------------------------------------------- KEYBOARD / MOUSE CLICKS WHILE PLAYING
task.spawn(function()
	local n = 0
	while true do
		if hud.state == "Playing" then
			n += 1
			emit(SOUND.Key, { vol = 0.35, speed = rng:NextNumber(1.3, 1.9) })
			if n % rng:NextInteger(9, 16) == 0 then
				emit(SOUND.Mouse, { vol = 0.45, speed = rng:NextNumber(1.5, 1.9) })
			end
			task.wait(rng:NextNumber(0.07, 0.28))
		else
			task.wait(0.15)
		end
	end
end)

---------------------------------------------------------------- AMBIENT CAFE NOISE
local hum = Instance.new("Sound")
hum.SoundId = SOUND.Hum
hum.Looped = true
hum.Volume = 0.05
hum.PlaybackSpeed = 0.5
hum.Parent = SoundService
hum:Play()

task.spawn(function()
	while true do
		task.wait(rng:NextNumber(0.8, 3))
		local seated = {}
		for _, g in ipairs(gamerFolder:GetChildren()) do
			local h = g:FindFirstChildOfClass("Humanoid")
			if h and h.Sit and g:FindFirstChild("HumanoidRootPart") then
				table.insert(seated, g.HumanoidRootPart)
			end
		end
		if #seated > 0 then
			local r = seated[rng:NextInteger(1, #seated)]
			local roll = rng:NextNumber()
			if roll < 0.75 then
				for _ = 1, rng:NextInteger(2, 6) do -- other gamers typing / clicking
					emit(SOUND.Key, { at = r, vol = 0.3, speed = rng:NextNumber(1.2, 1.8), min = 6, max = 60 })
					task.wait(rng:NextNumber(0.08, 0.22))
				end
			elseif roll < 0.9 then
				emit(SOUND.Mouse, { at = r, vol = 0.3, speed = rng:NextNumber(1.4, 1.8), min = 6, max = 60 })
			else
				emit(SOUND.Murmur, { at = r, vol = 0.12, speed = rng:NextNumber(1.2, 1.8), min = 8, max = 50 })
			end
		end
	end
end)

---------------------------------------------------------------- HUD UPDATES
local STATE_COLORS = {
	Playing = Color3.fromRGB(80, 255, 140), Away = Color3.fromRGB(255, 220, 90),
	Hiding = Color3.fromRGB(90, 170, 255), Caught = Color3.fromRGB(255, 70, 70),
}
local STATE_TEXT = {
	Playing = "PLAYING - SCORING", Away = "AWAY - NO POINTS",
	Hiding = "HIDING - NO POINTS", Caught = "BUSTED",
}

local function applyHud(d)
	hud.state, hud.phase = d.state, d.phase
	scoreLbl.Text = "SCORE " .. d.score
	stateLbl.Text = STATE_TEXT[d.state] or d.state
	stateLbl.TextColor3 = STATE_COLORS[d.state] or Color3.new(1, 1, 1)
	bestLbl.Text = ("WAVE %d   BEST %d"):format(d.wave, d.best)
	mg.Visible = d.state == "Playing"

	if d.phase == "Idle" then
		bannerLbl.Text = (d.wave == 0 and "FIRST RAID IN " or "NEXT RAID IN ") .. d.cd .. "s"
		banner.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
		hintLbl.Text = "Keep gaming - the police are coming."
	elseif d.phase == "Warning" then
		bannerLbl.Text = "POLICE INCOMING - " .. d.cd .. "s"
		banner.BackgroundColor3 = Color3.fromRGB(190, 110, 20)
		hintLbl.Text = "Find a locker and hide!"
	elseif d.phase == "Active" then
		bannerLbl.Text = "RAID IN PROGRESS - " .. d.cd .. "s"
		banner.BackgroundColor3 = Color3.fromRGB(170, 30, 30)
		hintLbl.Text = "Kick hiding gamers out to make the cops chase them!"
	else
		bannerLbl.Text = "POLICE LEAVING..."
		banner.BackgroundColor3 = Color3.fromRGB(60, 60, 90)
		hintLbl.Text = ""
	end
end

-- red vignette that grows as police get close
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local nearest = math.huge
	if root then
		for _, m in ipairs(policeFolder:GetChildren()) do
			local r = m:FindFirstChild("HumanoidRootPart")
			if r then
				nearest = math.min(nearest, (r.Position - root.Position).Magnitude)
			end
		end
	end
	if nearest < 35 and hud.state ~= "Caught" then
		local pulse = (math.sin(os.clock() * 8) + 1) * 0.03
		danger.BackgroundTransparency = math.clamp(0.95 - (35 - nearest) / 35 * 0.22 - pulse, 0.7, 1)
	else
		danger.BackgroundTransparency = 1
	end
end)

---------------------------------------------------------------- BUSTED CAMERA
local function startBustCam(policeModel)
	camera.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	RunService:BindToRenderStep("BustCam", Enum.RenderPriority.Camera.Value + 1, function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local pr = policeModel and policeModel:FindFirstChild("HumanoidRootPart")
		if not (root and pr) then
			return
		end
		local t = os.clock() - t0
		local mid = (root.Position + pr.Position) / 2 + Vector3.new(0, 2, 0)
		local axis = pr.Position - root.Position
		local side = axis.Magnitude > 0.1 and axis.Unit:Cross(Vector3.yAxis) or Vector3.xAxis
		local shake = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0) * math.max(0, 0.25 - t * 0.1)
		local camPos = mid + side * (11 - math.min(t, 1.4) * 3.5) + Vector3.new(0, 2.5, 0) + shake
		camera.CFrame = CFrame.lookAt(camPos, mid)
	end)
end

local function stopBustCam()
	pcall(function()
		RunService:UnbindFromRenderStep("BustCam")
	end)
	camera.CameraType = Enum.CameraType.Custom
	local char = player.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	if h then
		camera.CameraSubject = h
	end
end

---------------------------------------------------------------- SERVER EVENTS
Net.OnClientEvent:Connect(function(kind, a, b)
	if kind == "Hud" then
		applyHud(a)
	elseif kind == "Raid" then
		if a == "Warning" then
			siren.on, siren.vol = true, 0.35
		elseif a == "Active" then
			siren.vol = 0.5
		elseif a == "Leaving" then
			siren.vol = 0.3
		else
			siren.on = false
		end
	elseif kind == "Spotted" then
		spottedLbl.TextTransparency, spottedLbl.TextStrokeTransparency = 0, 0
		TweenService:Create(spottedLbl, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		emit(SOUND.Cuff, { vol = 0.6, speed = 2 })
	elseif kind == "Toast" then
		toast(a)
	elseif kind == "Sfx" then
		if a == "Kick" then
			emit(SOUND.Thud, { at = b, vol = 0.9, speed = 0.7 })
		elseif a == "Arrest" or a == "Grab" then
			emit(SOUND.Thud, { at = b, vol = 1, speed = 0.6 })
			emit(SOUND.Cuff, { at = b, vol = 1, speed = 0.6 })
			task.delay(0.35, function()
				emit(SOUND.Cuff, { at = b, vol = 1, speed = 0.7 })
			end)
		end
	elseif kind == "Busted" then
		startBustCam(a)
		emit(SOUND.Boom, { vol = 1, speed = 0.45 })
		bustedLbl.TextTransparency, bustedLbl.TextStrokeTransparency = 0, 0
		bustedLbl.Rotation = -8
		TweenService:Create(bustedLbl, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Rotation = 0 }):Play()
		TweenService:Create(bustedLbl, TweenInfo.new(1.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		danger.BackgroundTransparency = 0.6
		mg.Visible = false
	elseif kind == "GameOver" then
		finalLbl.Text = ("Score: %d     Best: %d"):format(a, b)
		over.Visible = true
	elseif kind == "Restarted" then
		over.Visible = false
		stopBustCam()
	end
end)
