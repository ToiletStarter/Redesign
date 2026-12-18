local GreedyMesher = require(script.Parent.GreedyMesher)

local VoxelWorld = {}

local materials = {
	Grass = { material = Enum.Material.Grass, color = Color3.fromRGB(84, 130, 58) },
	Soil = { material = Enum.Material.Ground, color = Color3.fromRGB(115, 79, 50) },
	Clay = { material = Enum.Material.Mud, color = Color3.fromRGB(91, 65, 49) },
	Rock = { material = Enum.Material.Rock, color = Color3.fromRGB(99, 96, 89) },
	Bedrock = { material = Enum.Material.Slate, color = Color3.fromRGB(60, 63, 69) },
}

local function shadeFor(materialName, chunk)
	local palette = materials[materialName]
	local hash = math.abs(chunk.x * 73856093 + chunk.z * 19349663 + chunk.y * 83492791) % 9
	local amount = (hash - 4) / 1000
	local color = palette.color
	return Color3.new(
		math.clamp(color.R + amount, 0, 1),
		math.clamp(color.G + amount, 0, 1),
		math.clamp(color.B + amount, 0, 1)
	)
end

local function createGeometry(store, chunk, config)
	local bounds = store:getChunkBounds(chunk.x, chunk.y, chunk.z)
	assert(bounds, "chunk is outside the voxel plot")
	local boxes = GreedyMesher.merge(bounds.width, bounds.height, bounds.depth, function(x, y, z)
		return store:getMaterial(bounds.x + x, bounds.y + y, bounds.z + z)
	end)
	local geometry = Instance.new("Folder")
	geometry.Name = "Geometry"
	for index, box in ipairs(boxes) do
		local appearance = materials[box.material]
		assert(appearance, "unknown voxel material " .. tostring(box.material))
		local part = Instance.new("Part")
		part.Name = "VoxelBox_" .. tostring(index)
		part.Anchored = true
		part.CanCollide = true
		part.CanTouch = false
		part.CanQuery = true
		part.CastShadow = true
		part.Material = appearance.material
		part.Color = shadeFor(box.material, chunk)
		part.Size = Vector3.new(box.width, box.height, box.depth) * config.cellSize
		part.Position = Vector3.new(
			config.originX + (bounds.x + box.x + box.width / 2) * config.cellSize,
			config.topY - (bounds.y + box.y + box.height / 2) * config.cellSize,
			config.originZ + (bounds.z + box.z + box.depth / 2) * config.cellSize
		)
		part:SetAttribute("VoxelMaterial", box.material)
		part.Parent = geometry
	end
	return geometry, #boxes
end

function VoxelWorld.createChunkModel(store, chunk, config)
	local bounds = store:getChunkBounds(chunk.x, chunk.y, chunk.z)
	assert(bounds, "chunk is outside the voxel plot")
	local model = Instance.new("Model")
	model.Name = string.format("Chunk_%d_%d_%d", chunk.x, chunk.y, chunk.z)
	model:SetAttribute("ChunkX", chunk.x)
	model:SetAttribute("ChunkY", chunk.y)
	model:SetAttribute("ChunkZ", chunk.z)
	model:SetAttribute("VoxelSize", config.cellSize)
	model:SetAttribute("VoxelWidth", bounds.width)
	model:SetAttribute("VoxelHeight", bounds.height)
	model:SetAttribute("VoxelDepth", bounds.depth)
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	local geometry, partCount = createGeometry(store, chunk, config)
	geometry.Parent = model
	return model, partCount
end

function VoxelWorld.rebuildChunk(store, chunkModel, config)
	local chunk = {
		x = chunkModel:GetAttribute("ChunkX"),
		y = chunkModel:GetAttribute("ChunkY"),
		z = chunkModel:GetAttribute("ChunkZ"),
	}
	assert(type(chunk.x) == "number" and type(chunk.y) == "number" and type(chunk.z) == "number", "chunk coordinates are missing")
	local geometry, partCount = createGeometry(store, chunk, config)
	geometry.Parent = chunkModel
	local previous = chunkModel:FindFirstChild("Geometry")
	if previous and previous ~= geometry then
		previous:Destroy()
	end
	return partCount
end

return VoxelWorld