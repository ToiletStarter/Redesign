local GreedyMesher = require("../RedesignVoxel/GreedyMesher")

local function volume(box)
	return box.width * box.height * box.depth
end

local function assertNoOverlap(boxes)
	for i = 1, #boxes do
		local a = boxes[i]
		for j = i + 1, #boxes do
			local b = boxes[j]
			local overlapX = a.x < b.x + b.width and b.x < a.x + a.width
			local overlapY = a.y < b.y + b.height and b.y < a.y + a.height
			local overlapZ = a.z < b.z + b.depth and b.z < a.z + a.depth
			assert(not (overlapX and overlapY and overlapZ), "greedy boxes overlap")
		end
	end
end

local uniform = GreedyMesher.merge(4, 2, 3, function()
	return "Grass"
end)
assert(#uniform == 1, "uniform volume must merge into one box")
assert(uniform[1].width == 4 and uniform[1].height == 2 and uniform[1].depth == 3, "uniform box bounds must match the volume")
assert(uniform[1].material == "Grass", "uniform box material must be retained")

local strata = GreedyMesher.merge(3, 2, 2, function(_, y)
	return y == 0 and "Grass" or "Soil"
end)
assert(#strata == 2, "two strata must produce two boxes")
assertNoOverlap(strata)
local strataVolume = 0
for _, box in ipairs(strata) do
	strataVolume += volume(box)
end
assert(strataVolume == 12, "strata must cover every solid voxel")

local crater = GreedyMesher.merge(3, 3, 3, function(x, y, z)
	if x == 1 and y == 1 and z == 1 then
		return nil
	end
	return "Rock"
end)
assertNoOverlap(crater)
local craterVolume = 0
for _, box in ipairs(crater) do
	craterVolume += volume(box)
end
assert(craterVolume == 26, "the carved cell must stay empty")
assert(#crater < 27, "solid cells must be merged instead of emitted one by one")

print("PASS uniform greedy merge")
print("PASS material boundary preservation")
print("PASS carved-cell coverage and non-overlap")