local fs = require("@lune/fs")

local paths = {
	"beta/RedesignVoxel/GreedyMesher.luau",
	"beta/RedesignVoxel/VoxelStore.luau",
	"beta/RedesignVoxel/Config.luau",
	"beta/RedesignVoxel/VoxelWorld.luau",
	"beta/RedesignVoxel/BuildPlot.luau",
	"beta/RedesignVoxel/VoxelRuntime.luau",
	"beta/RedesignDestruction/DestructionService.luau",
	"beta/RedesignDestruction/InstallAssets.luau",
	"beta/RedesignFx/Fx.luau",
	"beta/RedesignFx/ClientBootstrap.lua",
	"beta/RedesignLight/Light.luau",
	"beta/RedesignRuntime/WeaponServer.server.luau",
	"beta/RedesignBench/BenchmarkCore.luau",
	"beta/RedesignBench/BenchServer.luau",
	"beta/RedesignBench/ProductionPlotBenchmark.luau",
	"beta/RedesignBench/BenchmarkClient.lua",
}

for _, path in ipairs(paths) do
	local source = fs.readFile(path)
	local chunk, err = loadstring(source, path)
	assert(chunk, path .. ": " .. tostring(err))
	print("PASS parse " .. path)
end