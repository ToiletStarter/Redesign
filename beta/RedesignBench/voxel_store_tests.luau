local VoxelStore = require("../RedesignVoxel/VoxelStore")

local store = VoxelStore.new({
	width = 6,
	height = 6,
	depth = 6,
	chunkSize = 2,
	cellSize = 1,
	originX = -3,
	originZ = -3,
	topY = 4,
	layers = {
		{from = 0, to = 1, material = "Grass"},
		{from = 1, to = 3, material = "Soil"},
		{from = 3, to = 6, material = "Rock"},
	},
})

assert(store:getMaterial(0, 0, 0) == "Grass", "top layer must be grass")
assert(store:getMaterial(0, 1, 0) == "Soil", "subsurface layer must be soil")
assert(store:getMaterial(0, 4, 0) == "Rock", "deep layer must be rock")
assert(store:getMaterial(-1, 0, 0) == nil, "out-of-bounds cells must be empty")

local cellX, cellY, cellZ = store:worldToCell(-2.5, 3.5, -2.5)
assert(cellX == 0 and cellY == 0 and cellZ == 0, "world coordinates must map to the top corner cell")

local bounds = store:getChunkBounds(2, 2, 2)
assert(bounds.x == 4 and bounds.y == 4 and bounds.z == 4, "chunk bounds must start at the correct voxel")
assert(bounds.width == 2 and bounds.height == 2 and bounds.depth == 2, "edge chunk dimensions must be clipped")

local removed, dirty = store:carveCrater({ x = 0, y = 4, z = 0 }, 2.5, 4)
assert(removed > 0, "crater must remove intersecting voxels")
assert(removed == 36, "optimized crater path must preserve the reference cell count")
assert(store:getMaterial(3, 0, 3) == nil, "crater must remove the center surface cell")
assert(store:getMaterial(0, 0, 0) == "Grass", "crater must preserve distant cells")
assert(store:getMaterial(5, 0, 3) == "Grass", "crater must preserve cells outside its radial edge")
assert(store:getMaterial(3, 4, 3) == "Rock", "crater must stay within its requested depth")
assert(#dirty > 0, "carved chunks must be marked dirty")

local repeated, repeatedDirty = store:carveCrater({ x = 0, y = 4, z = 0 }, 2.5, 4)
assert(repeated == 0 and #repeatedDirty == 0, "repeated carving must be idempotent")

print("PASS layered sparse voxel store")
print("PASS world and chunk coordinates")
print("PASS crater carving and dirty-chunk invalidation")