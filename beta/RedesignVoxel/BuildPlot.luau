local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local voxelFolder = ReplicatedStorage:WaitForChild("Redesign Voxel")
local Config = require(voxelFolder:WaitForChild("Config"))
local VoxelStore = require(voxelFolder:WaitForChild("VoxelStore"))
local VoxelWorld = require(voxelFolder:WaitForChild("VoxelWorld"))

local BuildPlot = {}

function BuildPlot.run(configOverride)
	assert(not RunService:IsRunning(), "the base plot must be baked in Studio Edit mode")
	local workspace = game:GetService("Workspace")
	local spawn = workspace:FindFirstChild("SpawnLocation")
	assert(spawn and spawn:IsA("SpawnLocation"), "Workspace.SpawnLocation is required")
	assert(not workspace:FindFirstChild("RedesignVoxelPlot"), "Workspace.RedesignVoxelPlot already exists")

	local config = table.clone(configOverride or Config.plot)
	config.originX = spawn.Position.X - config.width * config.cellSize / 2
	config.originZ = spawn.Position.Z - config.depth * config.cellSize / 2
	config.topY = spawn.Position.Y + spawn.Size.Y / 2
	local store = VoxelStore.new(config)
	local plot = Instance.new("Folder")
	plot.Name = "RedesignVoxelPlot"
	plot:SetAttribute("RedesignGenerated", true)
	plot:SetAttribute("BakedAtEditTime", true)
	plot:SetAttribute("VoxelSize", config.cellSize)
	plot:SetAttribute("ChunkSize", config.chunkSize)
	plot:SetAttribute("PlotWidthStuds", config.width * config.cellSize)
	plot:SetAttribute("PlotDepthStuds", config.depth * config.cellSize)
	plot:SetAttribute("PlotHeightStuds", config.height * config.cellSize)
	plot:SetAttribute("OriginX", config.originX)
	plot:SetAttribute("OriginZ", config.originZ)
	plot:SetAttribute("TopY", config.topY)
	plot:SetAttribute("CenterX", spawn.Position.X)
	plot:SetAttribute("CenterZ", spawn.Position.Z)
	plot:SetAttribute("SpawnPreserved", true)
	plot.Parent = workspace

	local streamingEnabled = workspace.StreamingEnabled
	if not streamingEnabled then
		local ok = pcall(function()
			workspace.StreamingEnabled = true
		end)
		streamingEnabled = ok and workspace.StreamingEnabled
	end
	local targetRadius = workspace.StreamingTargetRadius
	local requestedTargetRadius = math.max(workspace.StreamingMinRadius, 96)
	if targetRadius > requestedTargetRadius then
		pcall(function()
			workspace.StreamingTargetRadius = requestedTargetRadius
		end)
	end
	plot:SetAttribute("StreamingEnabled", streamingEnabled)
	plot:SetAttribute("StreamingMinRadius", workspace.StreamingMinRadius)
	plot:SetAttribute("StreamingTargetRadius", workspace.StreamingTargetRadius)

	local chunks = store:listChunks()
	local partCount = 0
	for index, chunk in ipairs(chunks) do
		local model, count = VoxelWorld.createChunkModel(store, chunk, config)
		model:SetAttribute("RedesignGenerated", true)
		model.Parent = plot
		partCount += count
		if index % 16 == 0 then
			task.wait()
		end
	end

	local report = {
		status = "baked",
		mode = "Edit",
		voxelCells = config.width * config.height * config.depth,
		voxelSize = config.cellSize,
		chunkSize = config.chunkSize,
		chunks = #chunks,
		parts = partCount,
		widthStuds = config.width * config.cellSize,
		depthStuds = config.depth * config.cellSize,
		depthBelowSpawnTopStuds = config.height * config.cellSize,
		topY = config.topY,
		streamingEnabled = streamingEnabled,
	}
	return game:GetService("HttpService"):JSONEncode(report)
end

return BuildPlot