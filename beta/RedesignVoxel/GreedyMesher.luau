local GreedyMesher = {}

local function linearIndex(x, y, z, width, depth)
	return x + width * (z + depth * y)
end

function GreedyMesher.merge(width, height, depth, materialAt)
	assert(type(materialAt) == "function", "materialAt must be a function")
	if width <= 0 or height <= 0 or depth <= 0 then
		return {}
	end

	local claimed = {}
	local boxes = {}

	local function available(x, y, z, material)
		local index = linearIndex(x, y, z, width, depth)
		if claimed[index] then
			return false
		end
		return materialAt(x, y, z) == material
	end

	for y = 0, height - 1 do
		for z = 0, depth - 1 do
			for x = 0, width - 1 do
				local firstIndex = linearIndex(x, y, z, width, depth)
				local material = not claimed[firstIndex] and materialAt(x, y, z) or nil
				if material ~= nil then
					local maxX = x
					while maxX + 1 < width and available(maxX + 1, y, z, material) do
						maxX += 1
					end

					local maxY = y
				while maxY + 1 < height do
						local canExtend = true
						for nextX = x, maxX do
							if not available(nextX, maxY + 1, z, material) then
							canExtend = false
							break
						end
						end
						if not canExtend then
						break
						end
						maxY += 1
					end

					local maxZ = z
				while maxZ + 1 < depth do
					local canExtend = true
					for nextY = y, maxY do
						for nextX = x, maxX do
							if not available(nextX, nextY, maxZ + 1, material) then
							canExtend = false
							break
						end
						end
						if not canExtend then
						break
						end
					end
					if not canExtend then
						break
					end
					maxZ += 1
				end

					for markY = y, maxY do
						for markZ = z, maxZ do
							for markX = x, maxX do
								claimed[linearIndex(markX, markY, markZ, width, depth)] = true
							end
						end
					end

					table.insert(boxes, {
						x = x,
						y = y,
						z = z,
						width = maxX - x + 1,
						height = maxY - y + 1,
						depth = maxZ - z + 1,
						material = material,
					})
				end
			end
		end
	end

	return boxes
end

return GreedyMesher