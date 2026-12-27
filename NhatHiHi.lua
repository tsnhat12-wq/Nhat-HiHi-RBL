-- Shoot Gun
local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Enemies = Workspace:FindFirstChild("Enemies")
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")

Settings = Settings or {
	Dragonstorm = false, -- Nút trên: bắn quái / Boss / Tàu / SeaBeasts
	ShootPlayers = false, -- Nút dưới: bắn người
}

local SoulGuitar = false
local guiName = "DragonGunToggleGui"

local function IsSoulGuitarEquipped(char)
	local tool = char and char:FindFirstChildOfClass("Tool")
	local isGuitar = tool ~= nil and tool.Name == "Skull Guitar"
	SoulGuitar = isGuitar
	return isGuitar, tool
end

local function CreateToggleUI()
	if CoreGui:FindFirstChild(guiName) then CoreGui[guiName]:Destroy() end
	if PlayerGui:FindFirstChild(guiName) then PlayerGui[guiName]:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = guiName
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local ok = pcall(function()
		screenGui.Parent = CoreGui
	end)
	if not ok or not screenGui.Parent then
		screenGui.Parent = PlayerGui
	end

	local mainFrame = Instance.new("Frame")
	mainFrame.Size = UDim2.new(0, 112, 0, 58)
	mainFrame.Position = UDim2.new(0.5, -56, 0.6, 0)
	mainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
	mainFrame.BorderSizePixel = 0
	mainFrame.Active = true
	mainFrame.ZIndex = 1
	mainFrame.Parent = screenGui

	Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 8)

	local uiStroke = Instance.new("UIStroke")
	uiStroke.Thickness = 1.5
	uiStroke.Color = Color3.fromRGB(0, 170, 255)
	uiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	uiStroke.LineJoinMode = Enum.LineJoinMode.Round
	uiStroke.Parent = mainFrame

	local refreshers = {}

	local function makeRow(labelText, yPos, settingKey)
		local rowFrame = Instance.new("Frame")
		rowFrame.Size = UDim2.new(1, 0, 0, 27)
		rowFrame.Position = UDim2.new(0, 0, 0, yPos)
		rowFrame.BackgroundTransparency = 1
		rowFrame.ZIndex = 2
		rowFrame.Parent = mainFrame

		local labelBtn = Instance.new("TextButton")
		labelBtn.Size = UDim2.new(0, 68, 1, 0)
		labelBtn.Position = UDim2.new(0, 2, 0, 0)
		labelBtn.BackgroundTransparency = 1
		labelBtn.Text = labelText
		labelBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		labelBtn.TextSize = 11
		labelBtn.Font = Enum.Font.Cartoon
		labelBtn.AutoButtonColor = false
		labelBtn.ZIndex = 3
		labelBtn.Parent = rowFrame

		local toggleFrame = Instance.new("Frame")
		toggleFrame.Size = UDim2.new(0, 32, 0, 16)
		toggleFrame.Position = UDim2.new(1, -36, 0.5, -8)
		toggleFrame.BackgroundColor3 = Color3.fromRGB(80, 80, 85)
		toggleFrame.BorderSizePixel = 0
		toggleFrame.ZIndex = 2
		toggleFrame.Parent = rowFrame

		Instance.new("UICorner", toggleFrame).CornerRadius = UDim.new(1, 0)

		local toggleCircle = Instance.new("Frame")
		toggleCircle.Size = UDim2.new(0, 12, 0, 12)
		toggleCircle.Position = UDim2.new(0, 2, 0.5, -6)
		toggleCircle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		toggleCircle.BorderSizePixel = 0
		toggleCircle.ZIndex = 3
		toggleCircle.Parent = toggleFrame

		Instance.new("UICorner", toggleCircle).CornerRadius = UDim.new(1, 0)

		local toggleClickBtn = Instance.new("TextButton")
		toggleClickBtn.Size = UDim2.new(1, 0, 1, 0)
		toggleClickBtn.BackgroundTransparency = 1
		toggleClickBtn.Text = ""
		toggleClickBtn.AutoButtonColor = false
		toggleClickBtn.ZIndex = 4
		toggleClickBtn.Parent = toggleFrame

		local function updateToggle()
			local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if Settings[settingKey] then
				TweenService:Create(toggleFrame, info, { BackgroundColor3 = Color3.fromRGB(0, 140, 230) }):Play()
				TweenService:Create(toggleCircle, info, { Position = UDim2.new(1, -14, 0.5, -6) }):Play()
			else
				TweenService:Create(toggleFrame, info, { BackgroundColor3 = Color3.fromRGB(80, 80, 85) }):Play()
				TweenService:Create(toggleCircle, info, { Position = UDim2.new(0, 2, 0.5, -6) }):Play()
			end
		end

		local lastToggleTime = 0
		local function onToggle()
			local now = os.clock()
			if now - lastToggleTime < 0.12 then return end
			lastToggleTime = now

			Settings[settingKey] = not Settings[settingKey]
			updateToggle()
		end

		labelBtn.MouseButton1Click:Connect(onToggle)
		toggleClickBtn.MouseButton1Click:Connect(onToggle)
		table.insert(refreshers, updateToggle)
	end

	-- Nút trên: bắn quái | Nút dưới: bắn người
	makeRow("Gun NPC", 2, "Dragonstorm")
	makeRow("Gun Player", 29, "ShootPlayers")

	-- Kéo thả GUI
	local dragging = false
	local dragStart, startPos

	mainFrame.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = mainFrame.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			if delta.Magnitude > 6 then
				mainFrame.Position = UDim2.new(
					startPos.X.Scale, startPos.X.Offset + delta.X,
					startPos.Y.Scale, startPos.Y.Offset + delta.Y
				)
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
		end
	end)

	for _, fn in ipairs(refreshers) do
		fn()
	end
end

CreateToggleUI()

-- Tìm mục tiêu người chơi
local function GetPlayerTarget(myPos)
	local closestPart = nil
	local closestPos = nil
	local minDist = 450
	local myTeam = LocalPlayer.Team

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			if plr:GetAttribute("PvpDisabled") == true then
				continue
			end
			if myTeam and plr.Team and myTeam.Name == "Marines" and plr.Team.Name == "Marines" then
				continue
			end

			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local targetPart = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head") or char:FindFirstChildWhichIsA("BasePart"))
			if hum and hum.Health > 0 and targetPart then
				local dist = (targetPart.Position - myPos).Magnitude
				if dist < minDist then
					minDist = dist
					closestPart = targetPart
					closestPos = targetPart.Position
				end
			end
		end
	end

	return closestPos, closestPart
end

-- Tìm mục tiêu NPC / Boss / Tàu / SeaBeasts
local function GetNpcTarget(myPos)
	local closestPart = nil
	local closestPos = nil
	local minDist = 400

	local enemiesFolder = Enemies or Workspace:FindFirstChild("Enemies")
	if enemiesFolder then
		for _, enemy in ipairs(enemiesFolder:GetChildren()) do
			if enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChild("Engine") then
				local healthObj = enemy:FindFirstChild("Health")
				local isAlive = not healthObj
					or (healthObj:IsA("ValueBase") and healthObj.Value > 0)
					or (healthObj:IsA("Humanoid") and healthObj.Health > 0)

				if isAlive then
					local targetPart = enemy:FindFirstChild("Engine")
						or enemy:FindFirstChild("VehicleSeat")
						or enemy:FindFirstChildWhichIsA("BasePart")
					if targetPart then
						local dist = (targetPart.Position - myPos).Magnitude
						if dist < minDist then
							minDist = dist
							closestPart = targetPart
							closestPos = targetPart.Position
						end
					end
				end
			end

			local hum = enemy:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local targetPart = enemy:FindFirstChild("HumanoidRootPart")
					or enemy:FindFirstChild("Head")
					or enemy:FindFirstChildWhichIsA("BasePart")
				if targetPart then
					local dist = (targetPart.Position - myPos).Magnitude
					if dist < minDist then
						minDist = dist
						closestPart = targetPart
						closestPos = targetPart.Position
					end
				end
			end
		end
	end

	local seaBeastsFolder = Workspace:FindFirstChild("SeaBeasts")
	if seaBeastsFolder then
		for _, b in ipairs(seaBeastsFolder:GetChildren()) do
			local hrp = b:FindFirstChild("HumanoidRootPart")
			local healthObj = b:FindFirstChild("Health")
			if hrp and healthObj and healthObj.Value > 0 then
				local targetPart = b:FindFirstChild("Leviathan Segment") or hrp
				local dist = (targetPart.Position - myPos).Magnitude
				if dist < minDist then
					minDist = dist
					closestPart = targetPart
					closestPos = targetPart.Position
				end
			end
		end
	end

	return closestPos, closestPart
end

local Dragon = {
	Ready = false,
	ShootFunc = nil,
	Index = nil,
	Limbs = {
		"Head", "UpperTorso", "LowerTorso",
		"LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
		"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
		"HumanoidRootPart"
	}
}

local function InitDragon()
	if Dragon.Ready then return end
	if type(debug) ~= "table" or type(debug.getupvalues) ~= "function" then return end
	local ok = pcall(function()
		local controller = require(ReplicatedStorage:WaitForChild("Controllers"):WaitForChild("CombatController"))
		for _, value in ipairs(debug.getupvalues(controller.Attack)) do
			if type(value) == "function" then
				for i, upvalue in ipairs(debug.getupvalues(value)) do
					if upvalue == 727595 then
						Dragon.ShootFunc = value
						Dragon.Index = { u25 = i - 3, u21 = i - 2, u24 = i - 1, u20 = i, u22 = i + 1, u23 = i + 2, u26 = i + 3 }
						break
					end
				end
				if Dragon.ShootFunc then break end
			end
		end
	end)
	if ok and Dragon.ShootFunc then
		Dragon.Ready = true
	end
end

local function FireDragonShot(pos, hit)
	if not Dragon.ShootFunc or not Dragon.Index then return end
	local idx = Dragon.Index
	local u20 = debug.getupvalue(Dragon.ShootFunc, idx.u20)
	local u21 = debug.getupvalue(Dragon.ShootFunc, idx.u21)
	local u22 = debug.getupvalue(Dragon.ShootFunc, idx.u22)
	local u23 = debug.getupvalue(Dragon.ShootFunc, idx.u23)
	local u24 = debug.getupvalue(Dragon.ShootFunc, idx.u24)
	local u25 = debug.getupvalue(Dragon.ShootFunc, idx.u25)
	local u26 = debug.getupvalue(Dragon.ShootFunc, idx.u26)
	local u79 = u25 * u21
	local u80 = (u24 * u21 + u25 * u20) % u22
	u80 = (u80 * u22 + u79) % u23
	u24 = math.floor(u80 / u22)
	u25 = u80 - u24 * u22
	u26 += 1
	debug.setupvalue(Dragon.ShootFunc, idx.u24, u24)
	debug.setupvalue(Dragon.ShootFunc, idx.u25, u25)
	debug.setupvalue(Dragon.ShootFunc, idx.u26, u26)
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Validator2"):FireServer(math.floor(u80 / u23 * 16777215), u26)
	Net:WaitForChild("RE/ShootGunEvent"):FireServer(pos, { hit })
end

task.spawn(function()
	while not Dragon.Ready do
		InitDragon()
		task.wait(1)
	end
end)

-- Vòng lặp bắn người chơi (nút dưới - 0.01s)
task.spawn(function()
	while true do
		if Settings.ShootPlayers and Dragon.Ready then
			pcall(function()
				local char = LocalPlayer.Character
				local tool = char and char:FindFirstChildOfClass("Tool")
				if tool and tool.Name == "Skull Guitar" then
					SoulGuitar = true
					return
				end
				SoulGuitar = false
				if tool and tool.ToolTip == "Gun" then
					local myRoot = char and char:FindFirstChild("HumanoidRootPart")
					if myRoot then
						local targetPos, targetPart = GetPlayerTarget(myRoot.Position)
						if targetPos and targetPart then
							FireDragonShot(targetPos, targetPart)
						end
					end
				end
			end)
		else
			SoulGuitar = false
		end
		task.wait(0.01)
	end
end)

-- Vòng lặp bắn NPC / Boss / Tàu / SeaBeasts 1 (nút trên)
task.spawn(function()
	while true do
		if Settings.Dragonstorm and Dragon.Ready then
			pcall(function()
				local char = LocalPlayer.Character
				local tool = char and char:FindFirstChildOfClass("Tool")
				if tool and tool.Name == "Skull Guitar" then
					SoulGuitar = true
					return
				end
				SoulGuitar = false
				if tool and tool.ToolTip == "Gun" then
					local myRoot = char and char:FindFirstChild("HumanoidRootPart")
					if myRoot then
						local targetPos, targetPart = GetNpcTarget(myRoot.Position)
						if targetPos and targetPart then
							FireDragonShot(targetPos, targetPart)
						end
					end
				end
			end)
		else
			SoulGuitar = false
		end
		task.wait(0.005)
	end
end)

-- Vòng lặp bắn NPC / Boss / Tàu / SeaBeasts 2 (nút trên)
task.spawn(function()
	while true do
		if Settings.Dragonstorm and Dragon.Ready then
			pcall(function()
				local char = LocalPlayer.Character
				local tool = char and char:FindFirstChildOfClass("Tool")
				if tool and tool.Name == "Skull Guitar" then
					SoulGuitar = true
					return
				end
				SoulGuitar = false
				if tool and tool.ToolTip == "Gun" then
					local myRoot = char and char:FindFirstChild("HumanoidRootPart")
					if myRoot then
						local targetPos, targetPart = GetNpcTarget(myRoot.Position)
						if targetPos and targetPart then
							FireDragonShot(targetPos, targetPart)
						end
					end
				end
			end)
		else
			SoulGuitar = false
		end
		task.wait(0.005)
	end
end)

-- Vòng lặp bắn NPC / Boss / Tàu / SeaBeasts 3 (nút trên)
task.spawn(function()
	while true do
		if Settings.Dragonstorm and Dragon.Ready then
			pcall(function()
				local char = LocalPlayer.Character
				local tool = char and char:FindFirstChildOfClass("Tool")
				if tool and tool.Name == "Skull Guitar" then
					SoulGuitar = true
					return
				end
				SoulGuitar = false
				if tool and tool.ToolTip == "Gun" then
					local myRoot = char and char:FindFirstChild("HumanoidRootPart")
					if myRoot then
						local targetPos, targetPart = GetNpcTarget(myRoot.Position)
						if targetPos and targetPart then
							FireDragonShot(targetPos, targetPart)
						end
					end
				end
			end)
		else
			SoulGuitar = false
		end
		task.wait(0.005)
	end
end)
