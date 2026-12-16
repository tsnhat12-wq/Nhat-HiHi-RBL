-- Shoot Gun
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local Enemies = Workspace:FindFirstChild("Enemies")
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")

Settings = Settings or {
	Dragonstorm = false,
	ShootPlayers = true,
}

local SoulGuitar = false

local function CreateToggleUI()
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")
	if playerGui:FindFirstChild("DragonToggleGui") then
		playerGui.DragonToggleGui:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DragonToggleGui"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 180, 0, 92)
	frame.Position = UDim2.new(0, 20, 0.5, -46)
	frame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local function makeBtn(labelPrefix, yPos, key)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -16, 0, 34)
		btn.Position = UDim2.new(0, 8, 0, yPos)
		btn.Font = Enum.Font.SourceSansBold
		btn.TextSize = 15
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.BorderSizePixel = 0
		btn.Parent = frame

		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 6)
		btnCorner.Parent = btn

		local function refresh()
			local isOn = Settings[key] == true
			btn.Text = string.format("%s: %s", labelPrefix, isOn and "ON" or "OFF")
			btn.BackgroundColor3 = isOn and Color3.fromRGB(34, 150, 78) or Color3.fromRGB(160, 45, 52)
		end

		refresh()
		btn.MouseButton1Click:Connect(function()
			Settings[key] = not Settings[key]
			refresh()
		end)
	end

	makeBtn("Auto Gun", 8, "Dragonstorm")
	makeBtn("Target Players", 50, "ShootPlayers")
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

-- Vòng lặp bắn người chơi riêng (0.01s)
task.spawn(function()
	while true do
		if Settings.ShootPlayers and not SoulGuitar and Dragon.Ready then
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
		end
		task.wait(0.01)
	end
end)

-- Vòng lặp bắn NPC / Boss / Tàu / SeaBeasts 1
task.spawn(function()
	while true do
		if Settings.Dragonstorm and not SoulGuitar and Dragon.Ready then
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
		end
		task.wait(0.005)
	end
end)

-- Vòng lặp bắn NPC / Boss / Tàu / SeaBeasts 2
task.spawn(function()
	while true do
		if Settings.Dragonstorm and not SoulGuitar and Dragon.Ready then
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
		end
		task.wait(0.005)
	end
end)

-- Vòng lặp bắn NPC / Boss / Tàu / SeaBeasts 3
task.spawn(function()
	while true do
		if Settings.Dragonstorm and not SoulGuitar and Dragon.Ready then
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
		end
		task.wait(0.005)
	end
end)
