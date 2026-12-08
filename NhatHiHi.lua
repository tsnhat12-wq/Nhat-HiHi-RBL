local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local TextChatService = game:GetService("TextChatService")

pcall(function() setfpscap(40) end)

local LocalPlayer = Players.LocalPlayer
local TargetNpcsEnabled = true    -- Phím 1: Bật/Tắt bắn quái
local TargetPlayersEnabled = true -- Phím 2: Bật/Tắt bắn người
local ObservationRadius = 10000   -- Mặc định 10000; gõ chat ob=<số> hoặc ob=inf để đổi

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

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.Size = UDim2.new(0, 260, 0, 32)
statusLabel.Position = UDim2.new(0.5, -130, 0.12, 0)
statusLabel.BackgroundTransparency = 1
statusLabel.Font = Enum.Font.Cartoon
statusLabel.TextSize = 20
statusLabel.TextColor3 = Color3.fromRGB(0, 170, 255)
statusLabel.TextStrokeColor3 = Color3.fromRGB(15, 15, 20)
statusLabel.TextStrokeTransparency = 1
statusLabel.TextTransparency = 1
statusLabel.Visible = false
statusLabel.Text = ""
statusLabel.Parent = screenGui

local hideToken = 0

local function ShowStatusGui(text, textColor)
	hideToken += 1
	local currentToken = hideToken

	statusLabel.Text = text
	statusLabel.TextColor3 = textColor
	statusLabel.Visible = true

	local fadeInInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(statusLabel, fadeInInfo, {
		TextTransparency = 0,
		TextStrokeTransparency = 0.25
	}):Play()

	task.delay(5, function()
		if hideToken ~= currentToken then return end

		local fadeOutInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local tweenText = TweenService:Create(statusLabel, fadeOutInfo, {
			TextTransparency = 1,
			TextStrokeTransparency = 1
		})
		tweenText:Play()

		tweenText.Completed:Once(function()
			if hideToken == currentToken then
				statusLabel.Visible = false
			end
		end)
	end)
end

local function ApplyObservationRadius(value)
	pcall(function()
		local visionRadius = LocalPlayer:FindFirstChild("VisionRadius")
		if visionRadius and visionRadius:IsA("ValueBase") then
			visionRadius.Value = value
		end
	end)
end

local function HandleChatCommand(message)
	if type(message) ~= "string" then return end
	local raw = message:match("^%s*ob%s*=%s*(.-)%s*$")
	if not raw then return end

	local lower = string.lower(raw)
	if lower == "inf" or lower == "infinite" or lower == "max" then
		ObservationRadius = math.huge
		ApplyObservationRadius(ObservationRadius)
		ShowStatusGui("Obs Radius: INF", Color3.fromRGB(160, 120, 255))
		return
	end

	local num = tonumber(raw)
	if num and num > 0 then
		ObservationRadius = num
		ApplyObservationRadius(ObservationRadius)
		ShowStatusGui("Obs Radius: " .. tostring(num), Color3.fromRGB(160, 120, 255))
	end
end

ApplyObservationRadius(ObservationRadius)

LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.3)
	ApplyObservationRadius(ObservationRadius)
end)

LocalPlayer.Chatted:Connect(HandleChatCommand)
pcall(function()
	TextChatService.MessageReceived:Connect(function(textChatMessage)
		if textChatMessage.TextSource and textChatMessage.TextSource.UserId == LocalPlayer.UserId then
			HandleChatCommand(textChatMessage.Text)
		end
	end)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end

	if input.KeyCode == Enum.KeyCode.One then
		TargetNpcsEnabled = not TargetNpcsEnabled
		if TargetNpcsEnabled then
			ShowStatusGui("Bắn Quái: ĐÃ BẬT", Color3.fromRGB(0, 170, 255))
		else
			ShowStatusGui("Bắn Quái: ĐÃ TẮT", Color3.fromRGB(255, 90, 90))
		end
	elseif input.KeyCode == Enum.KeyCode.Two then
		TargetPlayersEnabled = not TargetPlayersEnabled
		if TargetPlayersEnabled then
			ShowStatusGui("Bắn Người: ĐÃ BẬT", Color3.fromRGB(0, 210, 130))
		else
			ShowStatusGui("Bắn Người: ĐÃ TẮT", Color3.fromRGB(255, 165, 60))
		end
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

local function GetActiveGunTool()
	local character = LocalPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not hrp then return nil, nil end

	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("WeaponType") ~= "Gun" then return nil, nil end
	if string.find(string.lower(tool.Name), "skull guitar", 1, true) then return nil, nil end

	return hrp.Position, tool
end

local function FireGunAt(targetPos, targetPart)
	local shootGunEvent = Net and Net:FindFirstChild("RE/ShootGunEvent")
	if not shootGunEvent or not targetPos or not targetPart then return end

	for i = 1, 3 do
		shootGunEvent:FireServer(targetPos, { targetPart })
	end
end

-- Mục tiêu 1: Chỉ quét người chơi khác (bỏ qua cùng phe Hải quân và có ForceField)
local function GetPlayerTarget(myPos)
	local closestPart = nil
	local closestPos = nil
	local minDist = 400

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character and not IsAlliedMarine(plr) then
			local char = plr.Character
			local hum = char:FindFirstChildOfClass("Humanoid")
			local hasForceField = char:FindFirstChildOfClass("ForceField") ~= nil
			if hum and hum.Health > 0 and not hasForceField then
				local targetPart = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head") or char:FindFirstChildWhichIsA("BasePart")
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

	return closestPos, closestPart
end

-- Mục tiêu 2: Chỉ quét quái / tàu / boss / SeaBeasts
local function GetNpcTarget(myPos)
	local closestPart = nil
	local closestPos = nil
	local minDist = 400

	if Enemies then
		for _, enemy in ipairs(Enemies:GetChildren()) do
			if enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChild("Engine") then
				local healthObj = enemy:FindFirstChild("Health")
				local isAlive = not healthObj or (healthObj:IsA("ValueBase") and healthObj.Value > 0) or (healthObj:IsA("Humanoid") and healthObj.Health > 0)

				if isAlive then
					local targetPart = enemy:FindFirstChild("Engine") or enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChildWhichIsA("BasePart")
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
				local targetPart = enemy:FindFirstChild("HumanoidRootPart") or enemy:FindFirstChild("Head") or enemy:FindFirstChildWhichIsA("BasePart")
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

-- Vòng lặp riêng 1: Bắn người chơi (Phím 2 bật/tắt)
task.spawn(function()
	while true do
		if TargetPlayersEnabled then
			pcall(function()
				local myPos, tool = GetActiveGunTool()
				if tool then
					local targetPos, targetPart = GetPlayerTarget(myPos)
					if targetPos and targetPart then
						FireGunAt(targetPos, targetPart)
					end
				end
			end)
		end
		task.wait(0.005)
	end
end)

-- Vòng lặp riêng 2: Bắn quái / boss / tàu / SeaBeasts (Phím 1 bật/tắt)
task.spawn(function()
	while true do
		if TargetNpcsEnabled then
			pcall(function()
				local myPos, tool = GetActiveGunTool()
				if tool then
					local targetPos, targetPart = GetNpcTarget(myPos)
					if targetPos and targetPart then
						FireGunAt(targetPos, targetPart)
					end
				end
			end)
		end
		task.wait(0.005)
	end
end)

task.spawn(function()
	while true do
		if TargetNpcsEnabled then
			pcall(function()
				local myPos, tool = GetActiveGunTool()
				if tool then
					local targetPos, targetPart = GetNpcTarget(myPos)
					if targetPos and targetPart then
						FireGunAt(targetPos, targetPart)
					end
				end
			end)
		end
		task.wait(0.005)
	end
end)

task.spawn(function()
	while true do
		if TargetNpcsEnabled then
			pcall(function()
				local myPos, tool = GetActiveGunTool()
				if tool then
					local targetPos, targetPart = GetNpcTarget(myPos)
					if targetPos and targetPart then
						FireGunAt(targetPos, targetPart)
					end
				end
			end)
		end
		task.wait(0.005)
	end
end)
-- BẮN NGƯỜI --------------------
task.spawn(function()
	while true do
		if TargetPlayersEnabled then
			pcall(function()
				local myPos, tool = GetActiveGunTool()
				if tool then
					local targetPos, targetPart = GetPlayerTarget(myPos)
					if targetPos and targetPart then
						FireGunAt(targetPos, targetPart)
					end
				end
			end)
		end
		task.wait(0.005)
	end
end)
