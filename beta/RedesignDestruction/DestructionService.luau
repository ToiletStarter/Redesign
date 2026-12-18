local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local VoxelRuntime = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("VoxelRuntime"))
local Config = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("Config"))

local DestructionService = {}
DestructionService.__index = DestructionService

function DestructionService.new()
	local plot = workspace:FindFirstChild("RedesignVoxelPlot")
	assert(plot, "the edit-time voxel plot is not installed")
	local runtime = VoxelRuntime.new(plot)
	local remotes = ReplicatedStorage:WaitForChild("RedesignRemotes")
	return setmetatable({
		runtime = runtime,
		fxRemote = remotes:WaitForChild("ProjectileFx"),
		lightRemote = remotes:WaitForChild("LightFlash"),
		debrisPool = nil,
		assets = ServerStorage:WaitForChild("RedesignAssets"),
	}, DestructionService)
end

function DestructionService:explode(position, owner)
	local result = self.runtime:carveCrater(position, Config.weapon.craterRadius, Config.weapon.craterDepth)
	self.fxRemote:FireAllClients("Explosion", position, Config.weapon.craterRadius)
	self.lightRemote:FireAllClients(position, 0.35)
	return result
end

function DestructionService:getRocketTemplate()
	return self.assets:WaitForChild("RocketTemplate")
end

function DestructionService:getRuntime()
	return self.runtime
end

return DestructionService