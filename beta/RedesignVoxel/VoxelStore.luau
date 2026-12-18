local VoxelStore = {}
VoxelStore.__index = VoxelStore

local function chunkKey(x, y, z)
	return tostring(x) .. ":" .. tostring(y) .. ":" .. tostring(z)
end

local function cellKey(x, y, z, chunkSize)
	local localX = x % chunkSize
	local localY = y % chunkSize
	local localZ = z % chunkSize
	return localX + chunkSize * (localZ + chunkSize * localY)
end

local function chunkOrder(a, b)
	if a.y ~= b.y then
		return a.y < b.y
	end
	if a.z ~= b.z then
		return a.z < b.z
	end
	return a.x < b.x
end

function VoxelStore.new(config)
	assert(type(config) == "table", "config must be a table")
	assert(config.width > 0 and config.height > 0 and config.depth > 0, "grid dimensions must be positive")
	assert(config.chunkSize > 0 and config.cellSize > 0, "chunk and cell sizes must be positive")
	assert(type(config.layers) == "table" and #config.layers > 0, "layers must be provided")
	local materialByY = table.create(config.height)
	for y = 0, config.height - 1 do
		for _, layer in ipairs(config.layers) do
			if y >= layer.from and y < layer.to then
				materialByY[y + 1] = layer.material
				break
			end
		end
	end
	return setmetatable({
		width = config.width,
		height = config.height,
		depth = config.depth,
		chunkSize = config.chunkSize,
		cellSize = config.cellSize,
		originX = config.originX,
		originZ = config.originZ,
		topY = config.topY,
		layers = config.layers,
		materialByY = materialByY,
		carved = {},
		pendingDirty = {},
	}, VoxelStore)
end

function VoxelStore:contains(x, y, z)
	return x >= 0 and x < self.width and y >= 0 and y < self.height and z >= 0 and z < self.depth
end

function VoxelStore:worldToCell(x, y, z)
	return math.floor((x - self.originX) / self.cellSize),
		math.floor((self.topY - y) / self.cellSize),
		math.floor((z - self.originZ) / self.cellSize)
end

function VoxelStore:cellCenter(x, y, z)
	return self.originX + (x + 0.5) * self.cellSize,
		self.topY - (y + 0.5) * self.cellSize,
		self.originZ + (z + 0.5) * self.cellSize
end

function VoxelStore:getChunkBounds(chunkX, chunkY, chunkZ)
	local x = chunkX * self.chunkSize
	local y = chunkY * self.chunkSize
	local z = chunkZ * self.chunkSize
	if x >= self.width or y >= self.height or z >= self.depth or x < 0 or y < 0 or z < 0 then
		return nil
	end
	return {
		x = x,
		y = y,
		z = z,
		width = math.min(self.chunkSize, self.width - x),
		height = math.min(self.chunkSize, self.height - y),
		depth = math.min(self.chunkSize, self.depth - z),
	}
end

function VoxelStore:getMaterial(x, y, z)
	if not self:contains(x, y, z) then
		return nil
	end
	local cx = math.floor(x / self.chunkSize)
	local cy = math.floor(y / self.chunkSize)
	local cz = math.floor(z / self.chunkSize)
	local cells = self.carved[chunkKey(cx, cy, cz)]
	if cells and cells[cellKey(x, y, z, self.chunkSize)] then
		return nil
	end
	return self.materialByY[y + 1]
end

function VoxelStore:listChunks()
	local chunks = {}
	local countX = math.ceil(self.width / self.chunkSize)
	local countY = math.ceil(self.height / self.chunkSize)
	local countZ = math.ceil(self.depth / self.chunkSize)
	for chunkY = 0, countY - 1 do
		for chunkZ = 0, countZ - 1 do
			for chunkX = 0, countX - 1 do
				table.insert(chunks, {
					x = chunkX,
					y = chunkY,
					z = chunkZ,
					key = chunkKey(chunkX, chunkY, chunkZ),
				})
			end
		end
	end
	return chunks
end

function VoxelStore:takeDirtyChunks()
	local chunks = {}
	for key, chunk in pairs(self.pendingDirty) do
		chunk.key = key
		table.insert(chunks, chunk)
	end
	table.sort(chunks, chunkOrder)
	self.pendingDirty = {}
	return chunks
end

function VoxelStore:carveCrater(center, radius, depth)
	assert(type(center) == "table" and type(center.x) == "number" and type(center.y) == "number" and type(center.z) == "number", "center must have numeric x, y, z fields")
	assert(radius > 0 and depth > 0, "radius and depth must be positive")

	local firstX = math.max(0, math.floor((center.x - radius - self.originX) / self.cellSize))
	local lastX = math.min(self.width - 1, math.floor((center.x + radius - self.originX) / self.cellSize))
	local firstZ = math.max(0, math.floor((center.z - radius - self.originZ) / self.cellSize))
	local lastZ = math.min(self.depth - 1, math.floor((center.z + radius - self.originZ) / self.cellSize))
	local firstY = math.max(0, math.floor((self.topY - center.y) / self.cellSize))
	local lastY = math.min(self.height - 1, math.floor((self.topY - (center.y - depth)) / self.cellSize))
	if firstX > lastX or firstZ > lastZ or firstY > lastY then
		return 0, {}
	end

	local removed = 0
	local touched = {}
	local chunkKeysByY = {}
	local function cachedChunkKey(chunkX, chunkY, chunkZ)
		local byZ = chunkKeysByY[chunkY]
		if not byZ then
			byZ = {}
			chunkKeysByY[chunkY] = byZ
		end
		local byX = byZ[chunkZ]
		if not byX then
			byX = {}
			byZ[chunkZ] = byX
		end
		local key = byX[chunkX]
		if not key then
			key = chunkKey(chunkX, chunkY, chunkZ)
			byX[chunkX] = key
		end
		return key
	end
	local radiusSquared = radius * radius
	local xOffsetSquared = table.create(lastX - firstX + 1)
	local xChunk = table.create(lastX - firstX + 1)
	local xLocal = table.create(lastX - firstX + 1)
	for x = firstX, lastX do
		local offset = self.originX + (x + 0.5) * self.cellSize - center.x
		xOffsetSquared[x] = offset * offset
		xChunk[x] = math.floor(x / self.chunkSize)
		xLocal[x] = x % self.chunkSize
	end
	local zOffsetSquared = table.create(lastZ - firstZ + 1)
	local zChunk = table.create(lastZ - firstZ + 1)
	local zLocal = table.create(lastZ - firstZ + 1)
	for z = firstZ, lastZ do
		local offset = self.originZ + (z + 0.5) * self.cellSize - center.z
		zOffsetSquared[z] = offset * offset
		zChunk[z] = math.floor(z / self.chunkSize)
		zLocal[z] = z % self.chunkSize
	end
	for y = firstY, lastY do
		local cellY = self.topY - (y + 0.5) * self.cellSize
		local depthAtCell = center.y - cellY
		local material = self.materialByY[y + 1]
		if material and depthAtCell >= 0 and depthAtCell <= depth then
			local radialLimit = radiusSquared * (1 - depthAtCell / depth)
			local chunkY = math.floor(y / self.chunkSize)
			local localY = y % self.chunkSize
			for z = firstZ, lastZ do
				local remainingRadius = radialLimit - zOffsetSquared[z]
				if remainingRadius >= 0 then
					local currentChunkZ = zChunk[z]
					local currentLocalZ = zLocal[z]
					for x = firstX, lastX do
						if xOffsetSquared[x] <= remainingRadius then
							local currentChunkX = xChunk[x]
							local key = cachedChunkKey(currentChunkX, chunkY, currentChunkZ)
							local cells = self.carved[key]
							local index = xLocal[x] + self.chunkSize * (currentLocalZ + self.chunkSize * localY)
							if not (cells and cells[index]) then
								if not cells then
									cells = {}
									self.carved[key] = cells
								end
								cells[index] = true
								local chunk = touched[key]
								if not chunk then
									chunk = { x = currentChunkX, y = chunkY, z = currentChunkZ }
									touched[key] = chunk
									self.pendingDirty[key] = chunk
								end
								removed += 1
							end
						end
					end
				end
			end
		end
	end

	local dirty = {}
	for key, chunk in pairs(touched) do
		chunk.key = key
		table.insert(dirty, chunk)
	end
	table.sort(dirty, chunkOrder)
	return removed, dirty
end

return VoxelStore