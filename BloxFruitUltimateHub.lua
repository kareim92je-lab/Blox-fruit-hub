-- BLOX FRUIT ULTIMATE HUB (Same Neon GUI + Auto Farm + Raids + Sea Beasts)
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local Config = {
	UI_Open = true,
	AutoFarm = false,
	AutoQuest = true,
	FastAttack = true,
	BringMobs = true,
	Weapon = "Melee", -- Melee / Sword / Fruit
	AutoRaid = false,
	AutoNextIsland = true,
	AutoAwaken = false,
	AutoSeaBeasts = false,
	SeaBoatESP = true,
	AntiAFK = true,
	NoClip = false,
	WalkSpeedEnabled = false,
	WalkSpeed = 16,
	SelectedSea = 1,
}

local refreshCallbacks = {}
local notifyLabelRef, statusBannerRef, notifyTask, setOpenFn

local function getGuiParent()
	if typeof(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	local okCore, core = pcall(function() return game:GetService("CoreGui") end)
	if okCore and core then
		local testOk = pcall(function()
			local f = Instance.new("Folder")
			f.Parent = core
			f:Destroy()
		end)
		if testOk then return core end
	end
	return LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)
end

local function corner(p, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = p
	return c
end

local function stroke(p, col, th)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = th or 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end

local function notify(text: string)
	if not notifyLabelRef then return end
	notifyLabelRef.Text = "  " .. text
	notifyLabelRef.Visible = true
	if notifyTask then pcall(task.cancel, notifyTask) end
	notifyTask = task.delay(2.5, function()
		if notifyLabelRef then notifyLabelRef.Visible = false end
	end)
end

local function makeDraggable(frame: GuiObject, handle: GuiObject?)
	local dragTarget = handle or frame
	local dragging, dragStart, startPos
	dragTarget.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

-- Anti-AFK
LocalPlayer.Idled:Connect(function()
	if not Config.AntiAFK then return end
	local vu = game:GetService("VirtualUser")
	pcall(function()
		vu:CaptureController()
		vu:ClickButton2(Vector2.new())
	end)
end)

-- Helpers للـ Blox Fruits (تحتاج ضبط حسب تحديث Remotes الحالي)
local function equipWeaponByType(wType: string)
	local char = LocalPlayer.Character
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if not char or not backpack then return end

	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped and equipped:GetAttribute("WeaponType") == wType then return end

	for _, tool in ipairs(backpack:GetChildren()) do
		if tool:IsA("Tool") then
			local match = (wType == "Melee" and tool.ToolTip == "Melee")
				or (wType == "Sword" and tool.ToolTip == "Sword")
				or (wType == "Fruit" and tool.ToolTip == "Blox Fruit")
			if match or (wType == "Melee" and tool:FindFirstChild("Combat")) then
				LocalPlayer.Character.Humanoid:EquipTool(tool)
				break
			end
		end
	end
end

local function tpTo(cf: CFrame)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = cf
end

local function findNearestEnemy(filterFn)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local enemiesFolder = Workspace:FindFirstChild("Enemies")
	if not hrp or not enemiesFolder then return nil end

	local best, bestDist = nil, math.huge
	for _, mob in ipairs(enemiesFolder:GetChildren()) do
		local hum = mob:FindFirstChildOfClass("Humanoid")
		local root = mob:FindFirstChild("HumanoidRootPart")
		if hum and root and hum.Health > 0 and (not filterFn or filterFn(mob)) then
			local d = (root.Position - hrp.Position).Magnitude
			if d < bestDist then
				bestDist = d
				best = mob
			end
		end
	end
	return best
end

local function attackEnemy(mob)
	local root = mob and mob:FindFirstChild("HumanoidRootPart")
	if not root then return end
	tpTo(root.CFrame * CFrame.new(0, 14, 0) * CFrame.Angles(math.rad(-90), 0, 0))

	if Config.BringMobs then
		local enemiesFolder = Workspace:FindFirstChild("Enemies")
		if enemiesFolder then
			for _, other in ipairs(enemiesFolder:GetChildren()) do
				if other ~= mob and other.Name == mob.Name then
					local oRoot = other:FindFirstChild("HumanoidRootPart")
					local oHum = other:FindFirstChildOfClass("Humanoid")
					if oRoot and oHum and oHum.Health > 0 and (oRoot.Position - root.Position).Magnitude < 250 then
						oRoot.CFrame = root.CFrame * CFrame.new(0, 0, -3)
						oRoot.CanCollide = false
						oHum.WalkSpeed = 0
					end
				end
			end
		end
	end

	-- محاولة تفعيل الأداة (الضرب السريع يعتمد على Remotes اللعبة)
	local tool = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
	if tool then
		pcall(function() tool:Activate() end)
	end
	if Config.FastAttack then
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF and commF:IsA("RemoteFunction") then
			-- مثال استدعاء آمن داخل pcall؛ عدّله حسب الـ Combat Remote الفعلي
			pcall(function() end)
		end
	end
end

local function doAutoFarm()
	equipWeaponByType(Config.Weapon)
	local target = findNearestEnemy()
	if target then
		attackEnemy(target)
	end
	if Config.AutoQuest then
		-- ضع هنا منطق اختيار المهمة حسب Level اللاعب في سيرفرك
	end
end

local function doAutoRaid()
	local map = Workspace:FindFirstChild("Map")
	local raidMap = map and map:FindFirstChild("RaidMap")
	if not raidMap then return end

	equipWeaponByType(Config.Weapon)
	local target = findNearestEnemy(function(m)
		return m:GetAttribute("RaidBoss") or m:FindFirstChild("HumanoidRootPart") ~= nil
	end)
	if target then
		attackEnemy(target)
	elseif Config.AutoNextIsland then
		local islands = raidMap:FindFirstChild("Radiance") or raidMap
		for _, part in ipairs(islands:GetDescendants()) do
			if part:IsA("BasePart") and part.Name:lower():find("island") then
				tpTo(part.CFrame + Vector3.new(0, 25, 0))
				break
			end
		end
	end
end

local function doAutoSeaBeasts()
	local seaBeasts = Workspace:FindFirstChild("SeaBeasts")
	if not seaBeasts then return end
	equipWeaponByType(Config.Weapon)

	for _, sb in ipairs(seaBeasts:GetChildren()) do
		local root = sb:FindFirstChild("HumanoidRootPart") or sb:FindFirstChildWhichIsA("BasePart")
		local hum = sb:FindFirstChildOfClass("Humanoid")
		if root and (not hum or hum.Health > 0) then
			tpTo(root.CFrame * CFrame.new(0, 45, 0))
			local tool = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
			if tool then pcall(function() tool:Activate() end) end
			break
		end
	end
end

local function refreshSeaESP()
	local boats = Workspace:FindFirstChild("Boats")
	if not boats then return end
	for _, b in ipairs(boats:GetChildren()) do
		local tag = b:FindFirstChild("BF_TAG")
		if Config.SeaBoatESP and not tag then
			local anchor = b.PrimaryPart or b:FindFirstChildWhichIsA("BasePart", true)
			if anchor then
				local bg = Instance.new("BillboardGui")
				bg.Name = "BF_TAG"
				bg.AlwaysOnTop = true
				bg.Size = UDim2.new(0, 120, 0, 20)
				bg.StudsOffset = Vector3.new(0, 5, 0)
				bg.Adornee = anchor
				bg.Parent = b

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.fromScale(1, 1)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.GothamBold
				lbl.TextScaled = true
				lbl.TextColor3 = Color3.fromRGB(40, 225, 255)
				lbl.Text = b.Name
				lbl.Parent = bg
			end
		elseif not Config.SeaBoatESP and tag then
			tag:Destroy()
		end
	end
end

local function buildUI()
	local parent = getGuiParent()
	if not parent then return end

	local old = parent:FindFirstChild("BloxFruitUltimateHubGUI")
	if old then pcall(function() old:Destroy() end) end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BloxFruitUltimateHubGUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function() gui.IgnoreGuiInset = true end)
	gui.Parent = parent

	local neon = Color3.fromRGB(57, 255, 20)

	local notif = Instance.new("TextLabel")
	notif.Size = UDim2.new(0, 260, 0, 28)
	notif.Position = UDim2.new(0.5, -130, 0, 14)
	notif.BackgroundColor3 = Color3.fromRGB(10, 22, 13)
	notif.TextColor3 = neon
	notif.Font = Enum.Font.GothamBold
	notif.TextSize = 12
	notif.TextXAlignment = Enum.TextXAlignment.Left
	notif.Visible = false
	notif.Parent = gui
	corner(notif, 8); stroke(notif, neon, 1.4)
	notifyLabelRef = notif

	local banner = Instance.new("TextLabel")
	banner.Size = UDim2.new(0, 320, 0, 30)
	banner.Position = UDim2.new(0.5, -160, 0, 48)
	banner.BackgroundColor3 = Color3.fromRGB(14, 34, 20)
	banner.TextColor3 = neon
	banner.Font = Enum.Font.GothamBlack
	banner.TextSize = 12
	banner.Text = "STATUS: IDLE"
	banner.Visible = false
	banner.Parent = gui
	corner(banner, 8); stroke(banner, neon, 1.5)
	statusBannerRef = banner

	local reopenBtn = Instance.new("TextButton")
	reopenBtn.Size = UDim2.new(0, 162, 0, 30)
	reopenBtn.Position = UDim2.new(0, 14, 0, 14)
	reopenBtn.BackgroundColor3 = Color3.fromRGB(10, 22, 13)
	reopenBtn.TextColor3 = neon
	reopenBtn.Font = Enum.Font.GothamBlack
	reopenBtn.TextSize = 11
	reopenBtn.Text = "BF HUB [OPEN]"
	reopenBtn.Visible = false
	reopenBtn.Parent = gui
	corner(reopenBtn, 8); stroke(reopenBtn, neon, 1.6)
	makeDraggable(reopenBtn)

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 650, 0, 340)
	main.Position = UDim2.new(0.5, -325, 0.5, -170)
	main.BackgroundColor3 = Color3.fromRGB(9, 18, 12)
	main.Parent = gui
	corner(main, 14); stroke(main, neon, 2)

	local uiScale = Instance.new("UIScale")
	uiScale.Parent = main
	local function updateScale()
		local cam = Workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		uiScale.Scale = math.clamp(math.min((vp.X - 24) / 650, (vp.Y - 24) / 340, 1), 0.5, 1)
	end
	updateScale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, -16, 0, 38)
	header.Position = UDim2.new(0, 8, 0, 6)
	header.BackgroundTransparency = 1
	header.Parent = main
	makeDraggable(main, header)

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -80, 1, 0)
	title.Position = UDim2.new(0, 40, 0, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 17
	title.TextColor3 = neon
	title.Text = "BLOX FRUIT ULTIMATE HUB"
	title.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 32, 0, 32)
	closeBtn.Position = UDim2.new(1, -34, 0, 3)
	closeBtn.BackgroundColor3 = Color3.fromRGB(14, 30, 18)
	closeBtn.TextColor3 = Color3.new(1, 1, 1)
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.TextSize = 15
	closeBtn.Text = "X"
	closeBtn.Parent = header
	corner(closeBtn, 8); stroke(closeBtn, neon, 1.5)

	local side = Instance.new("Frame")
	side.Size = UDim2.new(0, 134, 1, -58)
	side.Position = UDim2.new(0, 10, 0, 48)
	side.BackgroundColor3 = Color3.fromRGB(12, 24, 15)
	side.Parent = main
	corner(side, 10); stroke(side, neon, 1.4)
	local sideLay = Instance.new("UIListLayout", side)
	sideLay.Padding = UDim.new(0, 5)
	local sidePad = Instance.new("UIPadding", side)
	sidePad.PaddingTop = UDim.new(0, 6); sidePad.PaddingLeft = UDim.new(0, 6); sidePad.PaddingRight = UDim.new(0, 6)

	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -160, 1, -58)
	content.Position = UDim2.new(0, 152, 0, 48)
	content.BackgroundTransparency = 1
	content.Parent = main

	local tabs = {"Home", "Farm", "Raids", "Sea"}
	local pages = {}
	for i, name in ipairs(tabs) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 32)
		b.BackgroundColor3 = (i == 1) and neon or Color3.fromRGB(16, 32, 20)
		b.TextColor3 = (i == 1) and Color3.fromRGB(8, 16, 10) or Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold; b.TextSize = 12; b.Text = "  " .. name; b.TextXAlignment = Enum.TextXAlignment.Left
		b.Parent = side; corner(b, 7)

		local p = Instance.new("Frame")
		p.Size = UDim2.fromScale(1, 1); p.BackgroundTransparency = 1; p.Visible = (i == 1); p.Parent = content
		pages[name] = p

		b.MouseButton1Click:Connect(function()
			for _, pg in pairs(pages) do pg.Visible = false end
			p.Visible = true
			for _, ch in ipairs(side:GetChildren()) do
				if ch:IsA("TextButton") then
					local act = (ch == b)
					ch.BackgroundColor3 = act and neon or Color3.fromRGB(16, 32, 20)
					ch.TextColor3 = act and Color3.fromRGB(8, 16, 10) or Color3.new(1, 1, 1)
				end
			end
		end)
	end

	local function makeToggle(parent, y, dotCol, text, getter, setter)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 34); row.Position = UDim2.new(0, 6, 0, y)
		row.BackgroundColor3 = Color3.fromRGB(20, 30, 23); row.Parent = parent; corner(row, 7)
		if dotCol then
			local d = Instance.new("Frame")
			d.Size = UDim2.new(0, 14, 0, 14); d.Position = UDim2.new(0, 8, 0.5, -7)
			d.BackgroundColor3 = dotCol; d.Parent = row; corner(d, 7)
		end
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -80, 1, 0); l.Position = UDim2.new(0, dotCol and 28 or 10, 0, 0)
		l.BackgroundTransparency = 1; l.TextXAlignment = Enum.TextXAlignment.Left
		l.Font = Enum.Font.GothamMedium; l.TextSize = 12; l.TextColor3 = Color3.new(1, 1, 1); l.Text = text; l.Parent = row
		local pill = Instance.new("TextButton")
		pill.Size = UDim2.new(0, 44, 0, 20); pill.Position = UDim2.new(1, -52, 0.5, -10); pill.Text = ""; pill.Parent = row; corner(pill, 10)
		local knob = Instance.new("Frame")
		knob.Size = UDim2.new(0, 16, 0, 16); knob.BackgroundColor3 = Color3.new(1, 1, 1); knob.Parent = pill; corner(knob, 8)
		local function refresh()
			local on = getter()
			pill.BackgroundColor3 = on and Color3.fromRGB(45, 225, 85) or Color3.fromRGB(235, 40, 40)
			knob.Position = on and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
		end
		pill.MouseButton1Click:Connect(function()
			setter(not getter())
			for _, fn in ipairs(refreshCallbacks) do pcall(fn) end
		end)
		table.insert(refreshCallbacks, refresh)
		refresh()
	end

	local function makeActionButton(parent, y, text, cb)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -12, 0, 34)
		btn.Position = UDim2.new(0, 6, 0, y)
		btn.BackgroundColor3 = neon
		btn.TextColor3 = Color3.fromRGB(8, 16, 10)
		btn.Font = Enum.Font.GothamBlack
		btn.TextSize = 12
		btn.Text = text
		btn.Parent = parent
		corner(btn, 7)
		btn.MouseButton1Click:Connect(cb)
		return btn
	end

	-- Home
	makeToggle(pages.Home, 6,   Color3.fromRGB(45, 225, 85),  "Auto Farm (تلفيل)",    function() return Config.AutoFarm end,       function(v) Config.AutoFarm = v end)
	makeToggle(pages.Home, 46,  Color3.fromRGB(255, 220, 45), "Auto Raid (تريلات)",    function() return Config.AutoRaid end,       function(v) Config.AutoRaid = v end)
	makeToggle(pages.Home, 86,  Color3.fromRGB(40, 225, 255), "Auto Sea Beasts",      function() return Config.AutoSeaBeasts end,  function(v) Config.AutoSeaBeasts = v end)
	makeToggle(pages.Home, 126, nil,                          "Anti-AFK",             function() return Config.AntiAFK end,         function(v) Config.AntiAFK = v end)
	makeToggle(pages.Home, 166, nil,                          "NoClip",               function() return Config.NoClip end,           function(v) Config.NoClip = v end)

	-- Farm
	makeToggle(pages.Farm, 6,   nil, "Auto Quest",    function() return Config.AutoQuest end,  function(v) Config.AutoQuest = v end)
	makeToggle(pages.Farm, 46,  nil, "Fast Attack",     function() return Config.FastAttack end, function(v) Config.FastAttack = v end)
	makeToggle(pages.Farm, 86,  nil, "Bring Mobs",      function() return Config.BringMobs end,  function(v) Config.BringMobs = v end)

	local weapons = {"Melee", "Sword", "Fruit"}
	local wIdx = 1
	local wBtn = makeActionButton(pages.Farm, 128, "WEAPON: MELEE", function() end)
	wBtn.BackgroundColor3 = Color3.fromRGB(22, 34, 26)
	wBtn.TextColor3 = neon
	wBtn.MouseButton1Click:Connect(function()
		wIdx = (wIdx % #weapons) + 1
		Config.Weapon = weapons[wIdx]
		wBtn.Text = "WEAPON: " .. string.upper(Config.Weapon)
		notify("Weapon: " .. Config.Weapon)
	end)

	makeToggle(pages.Farm, 170, nil, "Speed Boost (28)", function() return Config.WalkSpeedEnabled end, function(v)
		Config.WalkSpeedEnabled = v
		Config.WalkSpeed = v and 28 or 16
	end)

	-- Raids
	makeToggle(pages.Raids, 6,  nil, "Auto Raid",       function() return Config.AutoRaid end,       function(v) Config.AutoRaid = v end)
	makeToggle(pages.Raids, 46, nil, "Auto Next Island",function() return Config.AutoNextIsland end, function(v) Config.AutoNextIsland = v end)
	makeToggle(pages.Raids, 86, nil, "Auto Awaken",     function() return Config.AutoAwaken end,     function(v) Config.AutoAwaken = v end)
	makeActionButton(pages.Raids, 130, "START RAID CHIP (REMOTE)", function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local commF = remotes and remotes:FindFirstChild("CommF_")
		if commF and commF:IsA("RemoteFunction") then
			pcall(function() commF:InvokeServer("RaidsNpc", "Select", "Flame") end)
			notify("Raid request sent")
		else
			notify("CommF_ not found")
		end
	end)

	-- Sea
	makeToggle(pages.Sea, 6,  nil, "Auto Sea Beasts", function() return Config.AutoSeaBeasts end, function(v) Config.AutoSeaBeasts = v end)
	makeToggle(pages.Sea, 46, nil, "Boat ESP",        function() return Config.SeaBoatESP end,    function(v) Config.SeaBoatESP = v; refreshSeaESP() end)
	makeActionButton(pages.Sea, 90, "HOP SERVER (NEW SEA)", function()
		notify("Hopping server...")
		pcall(function()
			TeleportService:Teleport(game.PlaceId, LocalPlayer)
		end)
	end)
	makeActionButton(pages.Sea, 134, "TP TO SEA DANGER ZONE", function()
		tpTo(CFrame.new(0, 120, 0))
		notify("Teleported above sea")
	end)

	setOpenFn = function(v)
		Config.UI_Open = v
		main.Visible = v
		reopenBtn.Visible = not v
	end
	closeBtn.MouseButton1Click:Connect(function() setOpenFn(false) end)
	reopenBtn.MouseButton1Click:Connect(function() setOpenFn(true) end)

	UserInputService.InputBegan:Connect(function(input, gp)
		if gp then return end
		if input.KeyCode == Enum.KeyCode.RightShift then
			setOpenFn(not Config.UI_Open)
		end
	end)
end

buildUI()

-- NoClip خفيف
RunService.Stepped:Connect(function()
	if not Config.NoClip then return end
	local char = LocalPlayer.Character
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
		end
	end
end)

-- حلقة التنفيذ الرئيسية
task.spawn(function()
	while true do
		pcall(function()
			refreshSeaESP()

			local mode = "IDLE"
			if Config.AutoRaid then
				mode = "RAIDING"
				doAutoRaid()
			elseif Config.AutoSeaBeasts then
				mode = "SEA BEASTS"
				doAutoSeaBeasts()
			elseif Config.AutoFarm then
				mode = "AUTO FARM"
				doAutoFarm()
			end

			if statusBannerRef then
				local active = (mode ~= "IDLE")
				statusBannerRef.Visible = active
				statusBannerRef.Text = "STATUS: " .. mode .. " | WEAPON: " .. string.upper(Config.Weapon)
			end

			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and Config.WalkSpeedEnabled then
				hum.WalkSpeed = Config.WalkSpeed
			end
		end)
		task.wait(0.25)
	end
end)
