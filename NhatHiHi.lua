local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

pcall(function() setfpscap(40) end)

local LocalPlayer = Players.LocalPlayer
local AutoAttackEnabled = true -- Mặc định bật khi chạy; nhấn E để bật, T để tắt

local function Notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = 2
		})
	end)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end

	if input.KeyCode == Enum.KeyCode.E then
		if not AutoAttackEnabled then
			AutoAttackEnabled = true
			Notify("Fast Attack", "Đã BẬT (Phím E)")
		end
	elseif input.KeyCode == Enum.KeyCode.T then
		if AutoAttackEnabled then
			AutoAttackEnabled = false
			Notify("Fast Attack", "Đã TẮT (Phím T)")
		end
	end
end)

local Modules = ReplicatedStorage:WaitForChild("Modules", 5)
local Net = Modules and Modules:WaitForChild("Net", 5)
local Enemies = Workspace:WaitForChild("Enemies", 5)
local Characters = Workspace:WaitForChild("Characters", 5)

local DynamicRemoteTarget = nil
local DynamicRemoteId = nil

local function InitializeHitRegistration()
	local foldersToCheck = {
		ReplicatedStorage:FindFirstChild("Util"),
		ReplicatedStorage:FindFirstChild("Common"),
		ReplicatedStorage:FindFirstChild("Remotes"),
		ReplicatedStorage:FindFirstChild("Assets"),
		ReplicatedStorage:FindFirstChild("FX")
	}

	for _, folder in ipairs(foldersToCheck) do
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				if child:IsA("RemoteEvent") and child:GetAttribute("Id") then
					DynamicRemoteTarget = child
					DynamicRemoteId = child:GetAttribute("Id")
				end
			end

			folder.ChildAdded:Connect(function(child)
				if child:IsA("RemoteEvent") and child:GetAttribute("Id") then
					DynamicRemoteTarget = child
					DynamicRemoteId = child:GetAttribute("Id")
				end
			end)
		end
	end
end

InitializeHitRegistration()

local function GetGunTarget()
	local myChar = LocalPlayer.Character
	local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if not myHRP then return nil, nil end

	local closestPart = nil
	local closestPos = nil
	local minDist = 400

	if Enemies then
		for _, enemy in pairs(Enemies:GetChildren()) do
			if enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChild("Engine") then
				local healthObj = enemy:FindFirstChild("Health")
				local isAlive = not healthObj or (healthObj:IsA("ValueBase") and healthObj.Value > 0) or (healthObj:IsA("Humanoid") and healthObj.Health > 0)

				if isAlive then
					local targetPart = enemy:FindFirstChild("Engine") or enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChildWhichIsA("BasePart")
					if targetPart then
						local dist = (targetPart.Position - myHRP.Position).Magnitude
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
					local dist = (targetPart.Position - myHRP.Position).Magnitude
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
		for _, b in pairs(seaBeastsFolder:GetChildren()) do
			local hrp = b:FindFirstChild("HumanoidRootPart")
			local healthObj = b:FindFirstChild("Health")
			if hrp and healthObj and healthObj.Value > 0 then
				local targetPart = b:FindFirstChild("Leviathan Segment") or hrp
				local dist = (targetPart.Position - myHRP.Position).Magnitude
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

local function GetMeleeTargets(character)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return {} end

	local hitTargets = {}
	local function ScanFolder(folder)
		if not folder then return end
		for _, target in ipairs(folder:GetChildren()) do
			local humanoid = target:FindFirstChild("Humanoid")
			local targetHrp = target:FindFirstChild("HumanoidRootPart")
			if humanoid and targetHrp and humanoid.Health > 0 and target ~= character then
				if (targetHrp.Position - hrp.Position).Magnitude <= 100 then
					for _, child in ipairs(target:GetChildren()) do
						if child:IsA("BasePart") then
							table.insert(hitTargets, {target, child})
						end
					end
				end
			end
		end
	end

	ScanFolder(Enemies)
	ScanFolder(Characters)
	return hitTargets
end

local function ExecuteFastAttack()
	if not AutoAttackEnabled then return end

	local character = LocalPlayer.Character
	if not character then return end

	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then return end

	local weaponType = tool:GetAttribute("WeaponType")
	if weaponType ~= "Melee" and weaponType ~= "Sword" then return end

	local hitTargets = GetMeleeTargets(character)
	if #hitTargets == 0 then return end

	if Net and Net:FindFirstChild("RE/RegisterAttack") and Net:FindFirstChild("RE/RegisterHit") then
		Net["RE/RegisterAttack"]:FireServer()
		local targetHead = hitTargets[1][1]:FindFirstChild("Head") or hitTargets[1][2]
		Net["RE/RegisterHit"]:FireServer(targetHead, hitTargets, {})

		if DynamicRemoteTarget and DynamicRemoteId and Net:FindFirstChild("seed") then
			pcall(function()
				local seed = Net.seed:InvokeServer()
				local remoteCode = "RE/RegisterHit"
				local encryptionKey = math.floor(Workspace:GetServerTimeNow() / 10 % 10) + 2

				local encodedString = string.gsub(remoteCode, ".", function(char)
					return string.char(bit32.bxor(string.byte(char), encryptionKey))
				end)

				local finalId = bit32.bxor(DynamicRemoteId + 909090, seed * 2)
				local cloneRemote = cloneref and cloneref(DynamicRemoteTarget) or DynamicRemoteTarget
				cloneRemote:FireServer(encodedString, finalId, targetHead, hitTargets)
			end)
		end
	end
end

local function ExecuteEncryptedGun()
	if not AutoAttackEnabled then return end

	local character = LocalPlayer.Character
	if not character then return end

	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("WeaponType") ~= "Gun" then return end
	if string.find(string.lower(tool.Name), "skull guitar", 1, true) then return end

	local targetPos, targetPart = GetGunTarget()
	if not targetPos or not targetPart then return end

	for i = 1, 3 do
		local shootGunEvent = Net and Net:FindFirstChild("RE/ShootGunEvent")
		if shootGunEvent then
			shootGunEvent:FireServer(targetPos, { targetPart })
		end
	end
end

task.spawn(function()
	while true do
		if AutoAttackEnabled then
			pcall(ExecuteFastAttack)
		end
		task.wait(0.005)
	end
end)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local AutoGunEnabled = true -- Mặc định bật khi chạy; nhấn E để bật, T để tắt

local function Notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = 2
		})
	end)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end

	if input.KeyCode == Enum.KeyCode.E then
		if not AutoGunEnabled then
			AutoGunEnabled = true
			Notify("Auto Gun", "Đã BẬT (Phím E)")
		end
	elseif input.KeyCode == Enum.KeyCode.T then
		if AutoGunEnabled then
			AutoGunEnabled = false
			Notify("Auto Gun", "Đã TẮT (Phím T)")
		end
	end
end)

local Modules = ReplicatedStorage:WaitForChild("Modules", 5)
local Net = Modules and Modules:WaitForChild("Net", 5)
local Enemies = Workspace:WaitForChild("Enemies", 5)
local Characters = Workspace:WaitForChild("Characters", 5)

-- Bỏ qua nếu cả mình và mục tiêu đều là Hải quân (Marines)
local function IsAlliedMarine(targetPlayer)
	if not targetPlayer then return false end
	local myTeam = LocalPlayer.Team and LocalPlayer.Team.Name
	local targetTeam = targetPlayer.Team and targetPlayer.Team.Name
	return myTeam == "Marines" and targetTeam == "Marines"
end

local function GetGunTarget()
	local myChar = LocalPlayer.Character
	local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if not myHRP then return nil, nil end

	local closestPart = nil
	local closestPos = nil
	local minDist = 400

	-- 1. Quét người chơi khác (qua Players và Characters)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character and not IsAlliedMarine(plr) then
			local char = plr.Character
			local hum = char:FindFirstChildOfClass("Humanoid")
			local hasForceField = char:FindFirstChildOfClass("ForceField") ~= nil
			if hum and hum.Health > 0 and not hasForceField then
				local targetPart = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head") or char:FindFirstChildWhichIsA("BasePart")
				if targetPart then
					local dist = (targetPart.Position - myHRP.Position).Magnitude
					if dist < minDist then
						minDist = dist
						closestPart = targetPart
						closestPos = targetPart.Position
					end
				end
			end
		end
	end

	if Characters then
		for _, char in ipairs(Characters:GetChildren()) do
			if char ~= myChar and char.Name ~= LocalPlayer.Name then
				local targetPlr = Players:GetPlayerFromCharacter(char) or Players:FindFirstChild(char.Name)
				if not IsAlliedMarine(targetPlr) then
					local hum = char:FindFirstChildOfClass("Humanoid")
					local hasForceField = char:FindFirstChildOfClass("ForceField") ~= nil
					if hum and hum.Health > 0 and not hasForceField then
						local targetPart = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head") or char:FindFirstChildWhichIsA("BasePart")
						if targetPart then
							local dist = (targetPart.Position - myHRP.Position).Magnitude
							if dist < minDist then
								minDist = dist
								closestPart = targetPart
								closestPos = targetPart.Position
							end
						end
					end
				end
			end
		end
	end

	-- 2. Quét quái / tàu / boss
	if Enemies then
		for _, enemy in pairs(Enemies:GetChildren()) do
			if enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChild("Engine") then
				local healthObj = enemy:FindFirstChild("Health")
				local isAlive = not healthObj or (healthObj:IsA("ValueBase") and healthObj.Value > 0) or (healthObj:IsA("Humanoid") and healthObj.Health > 0)

				if isAlive then
					local targetPart = enemy:FindFirstChild("Engine") or enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChildWhichIsA("BasePart")
					if targetPart then
						local dist = (targetPart.Position - myHRP.Position).Magnitude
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
					local dist = (targetPart.Position - myHRP.Position).Magnitude
					if dist < minDist then
						minDist = dist
						closestPart = targetPart
						closestPos = targetPart.Position
					end
				end
			end
		end
	end

	-- 3. Quét SeaBeasts
	local seaBeastsFolder = Workspace:FindFirstChild("SeaBeasts")
	if seaBeastsFolder then
		for _, b in pairs(seaBeastsFolder:GetChildren()) do
			local hrp = b:FindFirstChild("HumanoidRootPart")
			local healthObj = b:FindFirstChild("Health")
			if hrp and healthObj and healthObj.Value > 0 then
				local targetPart = b:FindFirstChild("Leviathan Segment") or hrp
				local dist = (targetPart.Position - myHRP.Position).Magnitude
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

local function ExecuteEncryptedGun()
	if not AutoGunEnabled then return end

	local character = LocalPlayer.Character
	if not character then return end

	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("WeaponType") ~= "Gun" then return end
	if string.find(string.lower(tool.Name), "skull guitar", 1, true) then return end

	local targetPos, targetPart = GetGunTarget()
	if not targetPos or not targetPart then return end

	for i = 1, 3 do
		local shootGunEvent = Net and Net:FindFirstChild("RE/ShootGunEvent")
		if shootGunEvent then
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

Local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer

local Modules = ReplicatedStorage:WaitForChild("Modules", 5)
local Net = Modules and Modules:WaitForChild("Net", 5)
local Enemies = Workspace:WaitForChild("Enemies", 5)
local Characters = Workspace:WaitForChild("Characters", 5)

local function GetGunTarget()
    local myChar = LocalPlayer.Character
    local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myHRP then return nil, nil end

    local closestPart = nil
    local closestPos = nil
    local minDist = 400

    if Enemies then
        for _, enemy in pairs(Enemies:GetChildren()) do

            if enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChild("Engine") then
                local healthObj = enemy:FindFirstChild("Health")
                local isAlive = not healthObj or (healthObj:IsA("ValueBase") and healthObj.Value > 0) or (healthObj:IsA("Humanoid") and healthObj.Health > 0)
                
                if isAlive then
                    local targetPart = enemy:FindFirstChild("Engine") or enemy:FindFirstChild("VehicleSeat") or enemy:FindFirstChildWhichIsA("BasePart")
                    if targetPart then
                        local dist = (targetPart.Position - myHRP.Position).Magnitude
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
                    local dist = (targetPart.Position - myHRP.Position).Magnitude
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
        for _, b in pairs(seaBeastsFolder:GetChildren()) do
            local hrp = b:FindFirstChild("HumanoidRootPart")
            local healthObj = b:FindFirstChild("Health")
            if hrp and healthObj and healthObj.Value > 0 then
                local targetPart = b:FindFirstChild("Leviathan Segment") or hrp
                local dist = (targetPart.Position - myHRP.Position).Magnitude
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

local function ExecuteEncryptedGun()
    local character = LocalPlayer.Character
    if not character then return end

    local tool = character:FindFirstChildOfClass("Tool")
    if not tool or tool:GetAttribute("WeaponType") ~= "Gun" then return end
    if string.find(string.lower(tool.Name), "skull guitar", 1, true) then return end

    local targetPos, targetPart = GetGunTarget()
    if not targetPos or not targetPart then return end

    for i = 1, 3 do
        local shootGunEvent = Net and Net:FindFirstChild("RE/ShootGunEvent")
        if shootGunEvent then
            shootGunEvent:FireServer(targetPos, { targetPart })
        end
    end
end

task.spawn(function()
    while true do
        pcall(ExecuteEncryptedGun)
        task.wait(0.005)
    end
end)
