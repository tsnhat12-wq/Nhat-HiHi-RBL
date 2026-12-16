-- Shoot Gun
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local Enemies = Workspace:FindFirstChild("Enemies")
local Net = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Net")

Settings = Settings or {
	Dragonstorm = false,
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
	frame.Size = UDim2.new(0,60, 0, 35)
	frame.Position = UDim2.new(0, 0, 0.4, 0)
	frame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Draggable = true
	frame.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -16, 1, -16)
	btn.Position = UDim2.new(0, 8, 0, 8)
	btn.Font = Enum.Font.SourceSansBold
	btn.TextSize = 15
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.BorderSizePixel = 0
	btn.Parent = frame

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = btn

	local function refresh()
		local isOn = Settings.Dragonstorm == true
		btn.Text = string.format("Auto Gun: %s", isOn and "ON" or "OFF")
		btn.BackgroundColor3 = isOn and Color3.fromRGB(34, 150, 78) or Color3.fromRGB(160, 45, 52)
	end

	refresh()
	btn.MouseButton1Click:Connect(function()
		Settings.Dragonstorm = not Settings.Dragonstorm
		refresh()
	end)
end

CreateToggleUI()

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

do
	local ValidatorRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Validator2")
	local ShootGunRemote = Net:WaitForChild("RE/ShootGunEvent")

	local shotSeq = 0
	local lastValidatorSeq = 0
	local shotQueue = {}
	local MAX_QUEUE = 16

	local function CanFireGun()
		if not Settings.Dragonstorm or (type(IsWeaponLocked) == "function" and IsWeaponLocked()) then
			return false, nil, nil
		end
		local char = LocalPlayer.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		if not tool then
			SoulGuitar = false
			return false, nil, nil
		end
		if tool.Name == "Skull Guitar" then
			SoulGuitar = true
			return false, nil, nil
		end
		SoulGuitar = false
		if tool.ToolTip ~= "Gun" then
			return false, nil, nil
		end
		local myRoot = (type(GetHRP) == "function" and GetHRP(LocalPlayer)) or (char and char:FindFirstChild("HumanoidRootPart"))
		if not myRoot then
			return false, nil, nil
		end
		local targetPos, targetPart = GetNpcTarget(myRoot.Position)
		if not targetPos or not targetPart or not targetPart.Parent then
			return false, nil, nil
		end
		if (targetPos - myRoot.Position).Magnitude > 450 then
			return false, nil, nil
		end
		return true, targetPos, targetPart
	end

	-- Vòng lặp 1 (dưới cùng): Gửi Validator2 trước và đẩy dữ liệu vào hàng đợi
	task.spawn(function()
		while not Dragon.Ready do
			InitDragon()
			task.wait(1)
		end
		while true do
			task.wait(0.01)
			if not Dragon.ShootFunc or not Dragon.Index then continue end
			if #shotQueue >= MAX_QUEUE then continue end

			local canFire, targetPos, targetPart = CanFireGun()
			if not canFire or SoulGuitar then continue end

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

			local nextSeq = shotSeq + 1
			ValidatorRemote:FireServer(math.floor(u80 / u23 * 16777215), u26)
			lastValidatorSeq = nextSeq
			shotSeq = nextSeq
			table.insert(shotQueue, {
				seq = nextSeq,
				pos = targetPos,
				hit = targetPart,
			})
		end
	end)

	-- Vòng lặp 2 (dưới cùng): Gửi RE/ShootGunEvent sau khi Validator2 của lượt đó đã gửi xong
	task.spawn(function()
		while true do
			task.wait(0.005)
			if not Dragon.Ready or SoulGuitar then
				table.clear(shotQueue)
				continue
			end
			if not Settings.Dragonstorm or (type(IsWeaponLocked) == "function" and IsWeaponLocked()) then
				continue
			end

			local shot = shotQueue[1]
			if not shot or shot.seq > lastValidatorSeq then continue end
			table.remove(shotQueue, 1)

			local char = LocalPlayer.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			if not tool or tool.Name == "Skull Guitar" then
				SoulGuitar = tool and tool.Name == "Skull Guitar" or false
				continue
			end
			if tool.ToolTip ~= "Gun" then continue end
			if not shot.hit or not shot.hit.Parent then continue end

			ShootGunRemote:FireServer(shot.pos, { shot.hit })
		end
	end)
end

task.spawn(function()
		while true do
			task.wait(0.005)
			if not Dragon.Ready or SoulGuitar then
				table.clear(shotQueue)
				continue
			end
			if not Settings.Dragonstorm or (type(IsWeaponLocked) == "function" and IsWeaponLocked()) then
				continue
			end

			local shot = shotQueue[1]
			if not shot or shot.seq > lastValidatorSeq then continue end
			table.remove(shotQueue, 1)

			local char = LocalPlayer.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			if not tool or tool.Name == "Skull Guitar" then
				SoulGuitar = tool and tool.Name == "Skull Guitar" or false
				continue
			end
			if tool.ToolTip ~= "Gun" then continue end
			if not shot.hit or not shot.hit.Parent then continue end

			ShootGunRemote:FireServer(shot.pos, { shot.hit })
		end
	end)
end

task.spawn(function()
		while true do
			task.wait(0.005)
			if not Dragon.Ready or SoulGuitar then
				table.clear(shotQueue)
				continue
			end
			if not Settings.Dragonstorm or (type(IsWeaponLocked) == "function" and IsWeaponLocked()) then
				continue
			end

			local shot = shotQueue[1]
			if not shot or shot.seq > lastValidatorSeq then continue end
			table.remove(shotQueue, 1)

			local char = LocalPlayer.Character
			local tool = char and char:FindFirstChildOfClass("Tool")
			if not tool or tool.Name == "Skull Guitar" then
				SoulGuitar = tool and tool.Name == "Skull Guitar" or false
				continue
			end
			if tool.ToolTip ~= "Gun" then continue end
			if not shot.hit or not shot.hit.Parent then continue end

			ShootGunRemote:FireServer(shot.pos, { shot.hit })
		end
	end)
end
