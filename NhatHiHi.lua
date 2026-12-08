local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")

pcall(function() setfpscap(40) end)

local LocalPlayer = Players.LocalPlayer
local AutoGunEnabled = true      -- Phím E: Bật Auto Gun | Phím T: Tắt Auto Gun
local TargetPlayersEnabled = true -- Phím N: Bật bắn người | Phím K: Tắt bắn người

local function GetGuiParent()
	local ok, res = pcall(function()
		return gethui and gethui()
	end)
	if ok and res then
		return res
	end
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	return playerGui or CoreGui
end

local guiParent = GetGuiParent()
local existingGui = guiParent:FindFirstChild("AutoGunStatusGui")
if existingGui then
	existingGui:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AutoGunStatusGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = guiParent

local banner = Instance.new("Frame")
banner.Name = "Banner"
banner.Size = UDim2.new(0, 220, 0, 38)
banner.Position = UDim2.new(0.5, -110, 0.12, 0)
banner.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
banner.BackgroundTransparency = 1
banner.BorderSizePixel = 0
banner.Visible = false
banner.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = banner

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(0, 170, 255)
stroke.Thickness = 1.5
stroke.Transparency = 1
stroke.Parent = banner

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -12, 1, 0)
statusLabel.Position = UDim2.new(0, 6, 0, 0)
statusLabel.BackgroundTransparency = 1
statusLabel.Font = Enum.Font.Cartoon
statusLabel.TextSize = 18
statusLabel.TextColor3 = Color3.fromRGB(245, 248, 255)
statusLabel.TextTransparency = 1
statusLabel.Text = ""
statusLabel.Parent = banner

local hideToken = 0

local function ShowStatusGui(text, accentColor)
	hideToken += 1
	local currentToken = hideToken

	statusLabel.Text = text
	stroke.Color = accentColor
	banner.Visible = true

	local fadeInInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(banner, fadeInInfo, { BackgroundTransparency = 0.1 }):Play()
	TweenService:Create(stroke, fadeInInfo, { Transparency = 0 }):Play()
	TweenService:Create(statusLabel, fadeInInfo, { TextTransparency = 0 }):Play()

	task.delay(5, function()
		if hideToken ~= currentToken then return end

		local fadeOutInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local tweenBg = TweenService:Create(banner, fadeOutInfo, { BackgroundTransparency = 1 })
		local tweenStroke = TweenService:Create(stroke, fadeOutInfo, { Transparency = 1 })
		local tweenText = TweenService:Create(statusLabel, fadeOutInfo, { TextTransparency = 1 })

		tweenBg:Play()
		tweenStroke:Play()
		tweenText:Play()

		tweenBg.Completed:Once(function()
			if hideToken == currentToken then
				banner.Visible = false
			end
		end)
	end)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end

	if input.KeyCode == Enum.KeyCode.E then
		AutoGunEnabled = true
		ShowStatusGui("Auto Gun: ĐÃ BẬT", Color3.fromRGB(0, 170, 255))
	elseif input.KeyCode == Enum.KeyCode.T then
		AutoGunEnabled = false
		ShowStatusGui("Auto Gun: ĐÃ TẮT", Color3.fromRGB(255, 90, 90))
	elseif input.KeyCode == Enum.KeyCode.N then
		TargetPlayersEnabled = true
		ShowStatusGui("Bắn Người: ĐÃ BẬT", Color3.fromRGB(0, 210, 130))
	elseif input.KeyCode == Enum.KeyCode.K then
		TargetPlayersEnabled = false
		ShowStatusGui("Bắn Người: ĐÃ TẮT", Color3.fromRGB(255, 165, 60))
	end
end)

local Modules = ReplicatedStorage:WaitForChild("Modules", 5)
local Net = Modules and Modules:WaitForChild("Net", 5)
local Enemies = Workspace:WaitForChild("Enemies", 5)

-- Bỏ qua nếu cả mình và mục tiêu đều là Hải quân (Marines)
local function IsAlliedMarine(targetPlayer)
	if not targetPlayer then return false end
	local myTeam = LocalPlayer.Team and LocalPlayer.Team.Name
	local targetTeam = targetPlayer.Team and targetPlayer.Team.Name
	return myTeam == "Marines" and targetTeam == "Marines"
end

local function ConsiderTarget(part, myPos, bestPart, bestPos, minDist)
	if not part then return bestPart, bestPos, minDist end
	local dist = (part.Position - myPos).Magnitude
	if dist < minDist then
		return part, part.Position, dist
	end
	return bestPart, bestPos, minDist
end

local function GetGunTarget()
	local myChar = LocalPlayer.Character
	local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if not myHRP then return nil, nil end

	local myPos = myHRP.Position
	local closestPart = nil
	local closestPos = nil
	local minDist = 400

	-- 1. Quét người chơi khác (chỉ chạy khi TargetPlayersEnabled = true)
	if TargetPlayersEnabled then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Character and not IsAlliedMarine(plr) then
				local char = plr.Character
				local hum = char:FindFirstChildOfClass("Humanoid")
				local hasForceField = char:FindFirstChildOfClass("ForceField") ~= nil
				if hum and hum.Health > 0 and not hasForceField then
					local targetPart = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head") or char:FindFirstChildWhichIsA("BasePart")
					closestPart, closestPos, minDist = ConsiderTarget(targetPart, myPos, closestPart, closestPos, minDist)
				end
			end
		end
	end

	-- 2. Quét quái / tàu / boss
	if Enemies then
		for _, enemy in ipairs(Enemies:GetChildren()) do
			if enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChild("Engine") then
				local healthObj = enemy:FindFirstChild("Health")
				local isAlive = not healthObj or (healthObj:IsA("ValueBase") and healthObj.Value > 0) or (healthObj:IsA("Humanoid") and healthObj.Health > 0)

				if isAlive then
					local targetPart = enemy:FindFirstChild("Engine") or enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChildWhichIsA("BasePart")
					closestPart, closestPos, minDist = ConsiderTarget(targetPart, myPos, closestPart, closestPos, minDist)
				end
			end

			local hum = enemy:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				local targetPart = enemy:FindFirstChild("HumanoidRootPart") or enemy:FindFirstChild("Head") or enemy:FindFirstChildWhichIsA("BasePart")
				closestPart, closestPos, minDist = ConsiderTarget(targetPart, myPos, closestPart, closestPos, minDist)
			end
		end
	end

	-- 3. Quét SeaBeasts
	local seaBeastsFolder = Workspace:FindFirstChild("SeaBeasts")
	if seaBeastsFolder then
		for _, b in ipairs(seaBeastsFolder:GetChildren()) do
			local hrp = b:FindFirstChild("HumanoidRootPart")
			local healthObj = b:FindFirstChild("Health")
			if hrp and healthObj and healthObj.Value > 0 then
				local targetPart = b:FindFirstChild("Leviathan Segment") or hrp
				closestPart, closestPos, minDist = ConsiderTarget(targetPart, myPos, closestPart, closestPos, minDist)
			end
		end
	end

	return closestPos, closestPart
end

local function ExecuteEncryptedGun()
	if not AutoGunEnabled then return end

	local character = LocalPlayer.Character
	if not character then return end

	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("WeaponType") ~= "Gun" then return end
	if string.find(string.lower(tool.Name), "skull guitar", 1, true) then return end

	local targetPos, targetPart = GetGunTarget()
	if not targetPos or not targetPart then return end

	local shootGunEvent = Net and Net:FindFirstChild("RE/ShootGunEvent")
	if shootGunEvent then
		for i = 1, 3 do
			shootGunEvent:FireServer(targetPos, { targetPart })
		end
	end
end

task.spawn(function()
	while true do
		if AutoGunEnabled then
			pcall(ExecuteEncryptedGun)
		end
		task.wait(0.005)
	end
end)

task.spawn(function()
	while true do
		if AutoGunEnabled then
			pcall(ExecuteEncryptedGun)
		end
		task.wait(0.005)
	end
end)

task.spawn(function()
	while true do
		if AutoGunEnabled then
			pcall(ExecuteEncryptedGun)
		end
		task.wait(0.005)
	end
end)

