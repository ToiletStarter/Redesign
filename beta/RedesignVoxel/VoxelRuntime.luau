local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local voxelFolder = ReplicatedStorage:WaitForChild("Redesign Voxel")
local Config = require(voxelFolder:WaitForChild("Config"))
local VoxelStore = require(voxelFolder:WaitForChild("VoxelStore"))
local VoxelWorld = require(voxelFolder:WaitForChild("VoxelWorld"))

local VoxelRuntime = {}
VoxelRuntime.__index = VoxelRuntime

local function chunkName(chunk)
	return string.format("Chunk_%d_%d_%d", chunk.x, chunk.y, chunk.z)
end

function VoxelRuntime.new(plotRoot, configOverride)
	assert(plotRoot and plotRoot:GetAttribute("BakedAtEditTime") == true, "a pre-baked edit-time plot is required")
	local config = table.clone(configOverride or Config.plot)
	config.originX = plotRoot:GetAttribute("OriginX")
	config.originZ = plotRoot:GetAttribute("OriginZ")
	config.topY = plotRoot:GetAttribute("TopY")
	assert(type(config.originX) == "number" and type(config.originZ) == "number" and type(config.topY) == "number", "baked plot coordinates are missing")
	return setmetatable({
		plotRoot = plotRoot,
		config = config,
		store = VoxelStore.new(config),
		pending = {},
		workerRunning = false,
		batchSize = config.remeshBatchSize or 3,
		lastCarveMs = 0,
		lastRemeshCpuMs = 0,
		lastRemeshWallMs = 0,
		lastRemovedCells = 0,
		lastDirtyChunks = 0,
		lastRebuiltChunks = 0,
		totalRemovedCells = 0,
		totalRemeshCpuMs = 0,
	}, VoxelRuntime)
end

function VoxelRuntime:_startRemeshWorker()
	if self.workerRunning then
		return
	end
	self.workerRunning = true
	task.spawn(function()
		local wallStart = os.clock()
		local cpuMs = 0
		local rebuilt = 0
		while next(self.pending) do
			local batch = 0
			for key, chunk in pairs(self.pending) do
				self.pending[key] = nil
				local model = self.plotRoot:FindFirstChild(chunkName(chunk))
				if model then
					local startTime = os.clock()
					local partCount = VoxelWorld.rebuildChunk(self.store, model, self.config)
					cpuMs += (os.clock() - startTime) * 1000
					model:SetAttribute("LastRemeshPartCount", partCount)
					model:SetAttribute("LastRemeshAt", os.clock())
					rebuilt += 1
				end
				batch += 1
				if batch >= self.batchSize then
					break
				end
			end
			RunService.Heartbeat:Wait()
		end
		self.lastRemeshCpuMs = cpuMs
		self.lastRemeshWallMs = (os.clock() - wallStart) * 1000
		self.lastRebuiltChunks = rebuilt
		self.totalRemeshCpuMs += cpuMs
		self.workerRunning = false
	end)
end

function VoxelRuntime:carveCrater(position, radius, depth)
	local startTime = os.clock()
	local removed, dirty = self.store:carveCrater({ x = position.X, y = position.Y, z = position.Z }, radius, depth)
	self.lastCarveMs = (os.clock() - startTime) * 1000
	self.lastRemovedCells = removed
	self.lastDirtyChunks = #dirty
	self.totalRemovedCells += removed
	for _, chunk in ipairs(dirty) do
		self.pending[chunk.key] = chunk
	end
	if #dirty > 0 then
		self:_startRemeshWorker()
	end
	return {
		removedCells = removed,
		dirtyChunks = #dirty,
		carveMs = self.lastCarveMs,
	}
end

function VoxelRuntime:waitForIdle()
	while self.workerRunning or next(self.pending) do
		task.wait()
	end
	return {
		removedCells = self.lastRemovedCells,
		dirtyChunks = self.lastDirtyChunks,
		rebuiltChunks = self.lastRebuiltChunks,
		carveMs = self.lastCarveMs,
		remeshCpuMs = self.lastRemeshCpuMs,
		remeshWallMs = self.lastRemeshWallMs,
	}
end

function VoxelRuntime:getStore()
	return self.store
end

return VoxelRuntime