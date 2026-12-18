local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local DebrisService = game:GetService("Debris")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("Config"))

local Fx = {}
Fx.__index = Fx

local function makePart(name, parent)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	part.Parent = parent
	return part
end

function Fx.new()
	local folder = Workspace:FindFirstChild("RedesignClientFx")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "RedesignClientFx"
		folder.Parent = Workspace
	end
	local self = setmetatable({
		folder = folder,
		debrisPool = {},
		debrisActive = {},
		trailPool = {},
		trails = {},
		createdDebris = 0,
		createdTrails = 0,
		random = Random.new(),
	}, Fx)
	for index = 1, Config.fx.maxDebris do
		local part = makePart("PooledDirt", nil)
		part.Size = Vector3.new(0.4, 0.4, 0.4)
		part.Material = Enum.Material.Ground
		part.Color = Color3.fromRGB(110, 76, 48)
		self.createdDebris += 1
		table.insert(self.debrisPool, part)
	end
	for index = 1, Config.fx.maxTrails do
		local part = makePart("PooledRocketTrail", nil)
		part.Size = Vector3.new(0.16, 0.16, 1.2)
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 168, 63)
		local first = Instance.new("Attachment")
		first.Position = Vector3.new(0, 0, -0.55)
		first.Parent = part
		local second = Instance.new("Attachment")
		second.Position = Vector3.new(0, 0, 0.55)
		second.Parent = part
		local trail = Instance.new("Trail")
		trail.Name = "RocketTrail"
		trail.Attachment0 = first
		trail.Attachment1 = second
		trail.Lifetime = 0.18
		trail.LightEmission = 1
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 227, 142), Color3.fromRGB(255, 116, 45))
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Enabled = false
		trail.Parent = part
		self.createdTrails += 1
		table.insert(self.trailPool, { part = part, trail = trail })
	end
	self.renderConnection = RunService.RenderStepped:Connect(function(deltaTime)
		self:_step(deltaTime)
	end)
	return self
end

function Fx:_releaseDebris(part)
	local record = self.debrisActive[part]
	if not record then
		return
	end
	self.debrisActive[part] = nil
	part.Parent = nil
	table.insert(self.debrisPool, part)
end

function Fx:_releaseTrail(id)
	local record = self.trails[id]
	if not record then
		return
	end
	self.trails[id] = nil
	record.trail.Enabled = false
	record.part.Parent = nil
	table.insert(self.trailPool, record)
end

function Fx:_step(deltaTime)
	for part, record in pairs(self.debrisActive) do
		record.age += deltaTime
		if record.age >= record.lifetime then
			self:_releaseDebris(part)
		else
			record.velocity += Vector3.new(0, -Workspace.Gravity * 0.22, 0) * deltaTime
			part.Position += record.velocity * deltaTime
			part.CFrame *= CFrame.Angles(deltaTime * record.spin.X, deltaTime * record.spin.Y, deltaTime * record.spin.Z)
			part.Transparency = math.clamp(record.age / record.lifetime, 0, 1)
		end
	end
	for id, record in pairs(self.trails) do
		local elapsed = os.clock() - record.startedAt
		if elapsed >= record.lifetime then
			self:_releaseTrail(id)
		else
			local position = record.origin + record.direction * record.speed * elapsed
			record.part.CFrame = CFrame.lookAt(position, position + record.direction)
		end
	end
end

function Fx:muzzle(position, direction)
	local flash = makePart("MuzzleFlash", self.folder)
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(255, 205, 90)
	flash.Size = Vector3.new(0.9, 0.9, 0.9)
	flash.CFrame = CFrame.new(position, position + direction)
	flash.Transparency = 0.08
	local tween = TweenService:Create(flash, TweenInfo.new(Config.fx.muzzleLifetime), {
		Size = Vector3.new(0.1, 0.1, 0.1),
		Transparency = 1,
	})
	tween:Play()
	DebrisService:AddItem(flash, Config.fx.muzzleLifetime + 0.03)
end

function Fx:startProjectile(id, origin, direction, speed)
	if self.trails[id] then
		self:_releaseTrail(id)
	end
	if #self.trailPool == 0 then
		local oldestId
		local oldestStart = math.huge
		for activeId, record in pairs(self.trails) do
			if record.startedAt < oldestStart then
				oldestId = activeId
				oldestStart = record.startedAt
			end
		end
		if oldestId then
			self:_releaseTrail(oldestId)
		end
	end
	local record = table.remove(self.trailPool)
	if not record then
		return
	end
	record.trail.Enabled = true
	record.part.Parent = self.folder
	record.part.CFrame = CFrame.lookAt(origin, origin + direction)
	self.trails[id] = {
		part = record.part,
		trail = record.trail,
		origin = origin,
		direction = direction.Unit,
		speed = speed,
		startedAt = os.clock(),
		lifetime = Config.weapon.projectileLifetime,
	}
end

function Fx:stopProjectile(id)
	self:_releaseTrail(id)
end

function Fx:explosion(position, radius)
	local wave = makePart("Shockwave", self.folder)
	wave.Shape = Enum.PartType.Cylinder
	wave.Material = Enum.Material.Neon
	wave.Color = Color3.fromRGB(255, 184, 92)
	wave.Transparency = 0.25
	wave.Size = Vector3.new(0.25, 1, 1)
	wave.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2)
	local tween = TweenService:Create(wave, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25, radius * 2, radius * 2),
		Transparency = 1,
	})
	tween:Play()
	DebrisService:AddItem(wave, 0.4)

	for index = 1, 12 do
		local part = table.remove(self.debrisPool)
		if not part then
			break
		end
		local azimuth = self.random:NextNumber(0, math.pi * 2)
		local elevation = self.random:NextNumber(0.2, 1.1)
		local horizontal = math.cos(elevation)
		local direction = Vector3.new(math.cos(azimuth) * horizontal, math.sin(elevation), math.sin(azimuth) * horizontal)
		part.Size = Vector3.new(
			self.random:NextNumber(0.18, 0.52),
			self.random:NextNumber(0.18, 0.48),
			self.random:NextNumber(0.18, 0.52)
		)
		part.Color = Color3.fromRGB(
			self.random:NextInteger(83, 128),
			self.random:NextInteger(58, 89),
			self.random:NextInteger(38, 61)
		)
		part.Transparency = 0
		part.Position = position
		part.Parent = self.folder
		self.debrisActive[part] = {
			age = 0,
			lifetime = Config.fx.debrisLifetime,
			velocity = direction * self.random:NextNumber(10, 28),
			spin = Vector3.new(
				self.random:NextNumber(-8, 8),
				self.random:NextNumber(-8, 8),
				self.random:NextNumber(-8, 8)
			),
		}
	end
end

function Fx:getPoolStats()
	local activeDebris = 0
	for _ in pairs(self.debrisActive) do
		activeDebris += 1
	end
	local activeTrails = 0
	for _ in pairs(self.trails) do
		activeTrails += 1
	end
	return {
		createdDebris = self.createdDebris,
		activeDebris = activeDebris,
		freeDebris = #self.debrisPool,
		createdTrails = self.createdTrails,
		activeTrails = activeTrails,
		freeTrails = #self.trailPool,
	}
end

function Fx:destroy()
	if self.renderConnection then
		self.renderConnection:Disconnect()
	end
	self.folder:Destroy()
end

return Fx