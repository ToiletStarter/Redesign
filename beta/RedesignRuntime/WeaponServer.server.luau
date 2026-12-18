local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("Config"))
local DestructionService = require(ReplicatedStorage:WaitForChild("Redesign Destruction"):WaitForChild("DestructionService"))
local destruction = DestructionService.new()
local remotes = ReplicatedStorage:WaitForChild("RedesignRemotes")
local fireRemote = remotes:WaitForChild("FireRocket")
local projectileFx = remotes:WaitForChild("ProjectileFx")
local rocketTemplate = destruction:getRocketTemplate()

local cooldownByPlayer = {}
local activeProjectiles = {}
local nextProjectileId = 0

local function finite(value)
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function isValidDirection(direction)
	return typeof(direction) == "Vector3"
		and finite(direction.X)
		and finite(direction.Y)
		and finite(direction.Z)
		and direction.Magnitude > 0.9
		and direction.Magnitude < 1.1
end

local function getEquippedWeapon(character)
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") and child:GetAttribute("RedesignWeapon") == true then
			return child
		end
	end
	return nil
end

local function stopProjectile(id, record)
	activeProjectiles[id] = nil
	if record.model.Parent then
		record.model:Destroy()
	end
	projectileFx:FireAllClients("ProjectileStop", id)
end

local function fireRocket(player, direction)
	if not isValidDirection(direction) then
		return
	end
	local now = os.clock()
	if now - (cooldownByPlayer[player] or 0) < Config.weapon.cooldown then
		return
	end
	local character = player.Character
	if not character or not getEquippedWeapon(character) then
		return
	end
	local head = character:FindFirstChild("Head")
	local tool = getEquippedWeapon(character)
	local handle = tool and tool:FindFirstChild("Handle")
	if not head or not handle or not handle:IsA("BasePart") then
		return
	end
	local aim = direction.Unit
	if aim:Dot(head.CFrame.LookVector) < -0.45 then
		return
	end
	cooldownByPlayer[player] = now
	nextProjectileId += 1
	local id = tostring(player.UserId) .. ":" .. tostring(nextProjectileId)
	local origin = handle.Position + aim * 4
	local model = rocketTemplate:Clone()
	model.Name = "RedesignProjectile_" .. tostring(nextProjectileId)
	model:SetAttribute("RedesignGenerated", true)
	for _, instance in ipairs(model:GetDescendants()) do
		if instance:IsA("BasePart") then
			instance.Anchored = true
			instance.CanCollide = false
			instance.CanTouch = false
			instance.CanQuery = false
			instance.Massless = true
		end
	end
	model.Parent = Workspace
	model:PivotTo(CFrame.lookAt(origin, origin + aim))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, character }
	params.IgnoreWater = true
	activeProjectiles[id] = {
		model = model,
		owner = player,
		character = character,
		params = params,
		position = origin,
		direction = aim,
		distance = 0,
		startedAt = now,
	}
	projectileFx:FireAllClients("ProjectileStart", id, origin, aim, Config.weapon.projectileSpeed)
end

fireRemote.OnServerEvent:Connect(fireRocket)

RunService.Heartbeat:Connect(function(deltaTime)
	for id, record in pairs(activeProjectiles) do
		if not record.model.Parent or os.clock() - record.startedAt >= Config.weapon.projectileLifetime or record.distance >= Config.weapon.maxAimDistance then
			stopProjectile(id, record)
		else
			local stepDistance = math.min(Config.weapon.projectileSpeed * deltaTime, Config.weapon.maxAimDistance - record.distance)
			local displacement = record.direction * stepDistance
			local hit = Workspace:Raycast(record.position, displacement, record.params)
			if hit then
				record.model:PivotTo(CFrame.lookAt(hit.Position, hit.Position + record.direction))
				destruction:explode(hit.Position, record.owner.UserId)
				stopProjectile(id, record)
			else
				record.position += displacement
				record.distance += stepDistance
				record.model:PivotTo(CFrame.lookAt(record.position, record.position + record.direction))
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	cooldownByPlayer[player] = nil
	for id, record in pairs(activeProjectiles) do
		if record.owner == player then
			stopProjectile(id, record)
		end
	end
end)