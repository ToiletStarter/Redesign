local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local Config = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("Config"))
local GreedyMesher = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("GreedyMesher"))
local VoxelStore = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("VoxelStore"))
local VoxelWorld = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("VoxelWorld"))
local VoxelRuntime = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("VoxelRuntime"))
local BenchmarkCore = require(script.Parent:WaitForChild("BenchmarkCore"))

local BenchServer = {}

local function memorySample()
	local ok, totalMemoryMb = pcall(function()
		return Stats:GetTotalMemoryUsageMb()
	end)
	return {
		totalMemoryMb = ok and totalMemoryMb or nil,
		luauHeapKb = gcinfo(),
	}
end

local function readStatsValue(instance)
	local ok, value = pcall(function()
		return instance:GetValue()
	end)
	if not ok then
		ok, value = pcall(function()
			return instance.Value
		end)
	end
	if not ok then
		return nil
	end
	if type(value) == "number" then
		return value
	end
	return tonumber(tostring(value))
end

local function networkSnapshot()
	local values = {}
	for _, instance in ipairs(Stats:GetDescendants()) do
		local name = string.lower(instance.Name)
		if string.find(name, "data send", 1, true)
			or string.find(name, "data receive", 1, true)
			or string.find(name, "replication", 1, true)
			or string.find(name, "packet", 1, true)
			or string.find(name, "ping", 1, true) then
			local value = readStatsValue(instance)
			if value then
				values[instance.Name] = value
			end
		end
	end
	return values
end

local function networkDelta(before, after)
	local delta = {}
	for name, value in pairs(after) do
		if before[name] ~= nil then
			delta[name] = value - before[name]
		end
	end
	return delta
end

local function countParts(root)
	local count = 0
	for _, instance in ipairs(root:GetDescendants()) do
		if instance:IsA("BasePart") then
			count += 1
		end
	end
	return count
end

local function createBenchPart(parent, name, size, position, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.CanTouch = false
	part.CanQuery = true
	part.Size = size
	part.Position = position
	part.Material = material
	part.Parent = parent
	return part
end

local function runPartComparison()
	local root = Instance.new("Folder")
	root.Name = "RedesignBenchPartFixture"
	root.Parent = ServerStorage
	local baseline = Instance.new("Folder")
	baseline.Name = "NaivePerVoxel"
	baseline.Parent = root
	local before = memorySample()
	local startTime = os.clock()
	for y = 0, 7 do
		for z = 0, 7 do
			for x = 0, 7 do
				createBenchPart(baseline, "Voxel", Vector3.one, Vector3.new(x, y, z), Enum.Material.Grass)
			end
		end
	end
	local baselineMs = (os.clock() - startTime) * 1000
	local baselineAfter = memorySample()
	local baselineParts = countParts(baseline)
	local baselineInstances = #baseline:GetDescendants()
	baseline:Destroy()
	RunService.Heartbeat:Wait()

	local optimized = Instance.new("Folder")
	optimized.Name = "GreedyCuboids"
	optimized.Parent = root
	local optimizedBefore = memorySample()
	startTime = os.clock()
	local boxes = GreedyMesher.merge(8, 8, 8, function()
		return "Grass"
	end)
	for index, box in ipairs(boxes) do
		createBenchPart(
			optimized,
			"MergedVoxelBox_" .. tostring(index),
			Vector3.new(box.width, box.height, box.depth),
			Vector3.new(box.x + box.width / 2 - 4, box.y + box.height / 2 - 4, box.z + box.depth / 2 - 4),
			Enum.Material.Grass
		)
	end
	local optimizedMs = (os.clock() - startTime) * 1000
	local optimizedAfter = memorySample()
	local optimizedParts = countParts(optimized)
	local optimizedInstances = #optimized:GetDescendants()
	local result = {
		fixtureVoxels = 512,
		baseline = {
			parts = baselineParts,
			instances = baselineInstances,
			buildMs = baselineMs,
			memoryBeforeMb = before.totalMemoryMb,
			memoryAfterMb = baselineAfter.totalMemoryMb,
			memoryDeltaMb = BenchmarkCore.memoryDelta(before, baselineAfter).totalMemoryMb,
			luauHeapBeforeKb = before.luauHeapKb,
			luauHeapAfterKb = baselineAfter.luauHeapKb,
			luauHeapDeltaKb = BenchmarkCore.memoryDelta(before, baselineAfter).luauHeapKb,
		},
		optimized = {
			parts = optimizedParts,
			instances = optimizedInstances,
			buildMs = optimizedMs,
			memoryBeforeMb = optimizedBefore.totalMemoryMb,
			memoryAfterMb = optimizedAfter.totalMemoryMb,
			memoryDeltaMb = BenchmarkCore.memoryDelta(optimizedBefore, optimizedAfter).totalMemoryMb,
			luauHeapBeforeKb = optimizedBefore.luauHeapKb,
			luauHeapAfterKb = optimizedAfter.luauHeapKb,
			luauHeapDeltaKb = BenchmarkCore.memoryDelta(optimizedBefore, optimizedAfter).luauHeapKb,
		},
		partReductionRatio = optimizedParts > 0 and baselineParts / optimizedParts or nil,
		instanceReductionRatio = optimizedInstances > 0 and baselineInstances / optimizedInstances or nil,
		buildTimeReductionRatio = optimizedMs > 0 and baselineMs / optimizedMs or nil,
	}
	optimized:Destroy()
	root:Destroy()
	RunService.Heartbeat:Wait()
	return result
end

local function createControl()
	local control = ReplicatedStorage:FindFirstChild("RedesignBenchControl")
	if not control then
		control = Instance.new("Folder")
		control.Name = "RedesignBenchControl"
		control:SetAttribute("Active", false)
		control.Parent = ReplicatedStorage
	end
	local result = control:FindFirstChild("Result")
	if not result then
		result = Instance.new("RemoteEvent")
		result.Name = "Result"
		result.Parent = control
	end
	return control, result
end

local function runBarragePass(chunkSize, batchSize, player, control, resultRemote)
	local config = {
		width = 96,
		height = 60,
		depth = 96,
		cellSize = 1,
		chunkSize = chunkSize,
		remeshBatchSize = batchSize,
		originX = 0,
		originZ = 0,
		topY = 60,
		layers = {
			{ from = 0, to = 60, material = "Grass" },
		},
	}
	local root = Instance.new("Folder")
	root.Name = "RedesignBenchCraterFixture_" .. tostring(chunkSize) .. "_" .. tostring(math.floor(os.clock() * 1000))
	root:SetAttribute("BakedAtEditTime", true)
	root:SetAttribute("OriginX", config.originX)
	root:SetAttribute("OriginZ", config.originZ)
	root:SetAttribute("TopY", config.topY)
	root.Parent = ServerStorage
	local store = VoxelStore.new(config)
	local chunks = store:listChunks()
	local staticPartCount = 0
	for index, chunk in ipairs(chunks) do
		local model, parts = VoxelWorld.createChunkModel(store, chunk, config)
		model.Parent = root
		staticPartCount += parts
		if index % 32 == 0 then
			RunService.Heartbeat:Wait()
		end
	end
	local runtime = VoxelRuntime.new(root, config)
	local fxRemote = ReplicatedStorage:FindFirstChild("RedesignRemotes") and ReplicatedStorage.RedesignRemotes:FindFirstChild("ProjectileFx")
	local lightRemote = ReplicatedStorage:FindFirstChild("RedesignRemotes") and ReplicatedStorage.RedesignRemotes:FindFirstChild("LightFlash")
	local serverFrames = {}
	local heapStart = gcinfo()
	local heapPrevious = heapStart
	local heapPeakDelta = 0
	local heapFloorDelta = 0
	local heapFrameSpike = 0
	local memoryStart = memorySample()
	local networkStart = networkSnapshot()
	local memoryPeakDelta = 0
	local networkPeak = {}
	local networkSamples = 0
	local networkFrame = 0
	local memoryFrame = 0
	local recording = true
	local frameConnection = RunService.Heartbeat:Connect(function(deltaTime)
		if not recording then
			return
		end
		table.insert(serverFrames, deltaTime)
		local heap = gcinfo()
		local heapDelta = heap - heapStart
		heapPeakDelta = math.max(heapPeakDelta, heapDelta)
		heapFloorDelta = math.min(heapFloorDelta, heapDelta)
		heapFrameSpike = math.max(heapFrameSpike, math.abs(heap - heapPrevious))
		heapPrevious = heap
		memoryFrame += 1
		if memoryFrame % 30 == 0 then
			local currentMemory = memorySample().totalMemoryMb
			if currentMemory and memoryStart.totalMemoryMb then
				memoryPeakDelta = math.max(memoryPeakDelta, currentMemory - memoryStart.totalMemoryMb)
			end
		end
		networkFrame += 1
		if networkFrame % 30 == 0 then
			networkSamples += 1
			for name, value in pairs(networkSnapshot()) do
				networkPeak[name] = math.max(networkPeak[name] or -math.huge, value)
			end
		end
	end)

	local clientMetrics
	local metricsReceived = Instance.new("BindableEvent")
	local resultConnection = resultRemote.OnServerEvent:Connect(function(from, kind, payload)
		if from == player and kind == "ClientMetrics" then
			clientMetrics = payload
			metricsReceived:Fire()
		end
	end)
	control:SetAttribute("Active", true)
	RunService.Heartbeat:Wait()
	local centers = {
		Vector3.new(20, 60, 20),
		Vector3.new(48, 60, 20),
		Vector3.new(76, 60, 20),
		Vector3.new(20, 60, 48),
		Vector3.new(48, 60, 48),
		Vector3.new(76, 60, 48),
		Vector3.new(20, 60, 76),
		Vector3.new(76, 60, 76),
	}
	local carveMs = 0
	local removedCells = 0
	local dirtyChunks = 0
	local remeshCpuMs = 0
	local remeshWallMs = 0
	local rebuiltChunks = 0
	local craterRows = {}
	for index, center in ipairs(centers) do
		local carve = runtime:carveCrater(center, 18, 48)
		assert(carve.removedCells > 0, "benchmark crater failed to remove voxels")
		removedCells += carve.removedCells
		dirtyChunks += carve.dirtyChunks
		carveMs += carve.carveMs
		if fxRemote then
			fxRemote:FireAllClients("Explosion", center, 18)
		end
		if lightRemote then
			lightRemote:FireAllClients(center, 0.12)
		end
		local remesh = runtime:waitForIdle()
		assert(remesh.rebuiltChunks > 0, "benchmark crater failed to remesh dirty chunks")
		remeshCpuMs += remesh.remeshCpuMs
		remeshWallMs += remesh.remeshWallMs
		rebuiltChunks += remesh.rebuiltChunks
		table.insert(craterRows, {
			index = index,
			removedCells = carve.removedCells,
			dirtyChunks = carve.dirtyChunks,
			carveMs = carve.carveMs,
			remeshCpuMs = remesh.remeshCpuMs,
			remeshWallMs = remesh.remeshWallMs,
		})
		task.wait(0.18)
	end
	local memoryAfter = memorySample()
	local networkEnd = networkSnapshot()
	local instanceCount = #root:GetDescendants()
	local partCount = countParts(root)
	local serverFrameMetrics = BenchmarkCore.frameMetrics(serverFrames)
	recording = false
	frameConnection:Disconnect()
	control:SetAttribute("Active", false)
	local deadline = os.clock() + 4
	while not clientMetrics and os.clock() < deadline do
		task.wait()
	end
	resultConnection:Disconnect()
	metricsReceived:Destroy()
	local result = {
		chunkSize = chunkSize,
		batchSize = batchSize,
		staticChunks = #chunks,
		staticParts = staticPartCount,
		partsAfterBarrage = partCount,
		instancesAfterBarrage = instanceCount,
		removedCells = removedCells,
		dirtyChunksQueued = dirtyChunks,
		rebuiltChunks = rebuiltChunks,
		carveMs = carveMs,
		remeshCpuMs = remeshCpuMs,
		remeshWallMs = remeshWallMs,
		serverFrames = serverFrameMetrics,
		serverHeapStartKb = heapStart,
		serverHeapPeakDeltaKb = heapPeakDelta,
		serverHeapFloorDeltaKb = heapFloorDelta,
		serverHeapFrameSpikeKb = heapFrameSpike,
		serverMemoryStartMb = memoryStart.totalMemoryMb,
		serverMemoryEndMb = memoryAfter.totalMemoryMb,
		serverMemoryPeakDeltaMb = memoryPeakDelta,
		serverNetworkSamples = networkSamples,
		serverNetworkStart = networkStart,
		serverNetworkPeak = networkPeak,
		serverNetworkEnd = networkEnd,
		serverNetworkDelta = networkDelta(networkStart, networkEnd),
		serverNetworkCountersAvailable = next(networkPeak) ~= nil,
		client = clientMetrics,
		craters = craterRows,
	}
	root:Destroy()
	RunService.Heartbeat:Wait()
	return result
end

local function summarizePass(pass)
	local client = pass.client or {}
	local maximumCarveMs = 0
	local maximumRemeshCpuMs = 0
	local maximumRemeshWallMs = 0
	for _, crater in ipairs(pass.craters) do
		maximumCarveMs = math.max(maximumCarveMs, crater.carveMs)
		maximumRemeshCpuMs = math.max(maximumRemeshCpuMs, crater.remeshCpuMs)
		maximumRemeshWallMs = math.max(maximumRemeshWallMs, crater.remeshWallMs)
	end
	return {
		chunkSize = pass.chunkSize,
		batchSize = pass.batchSize,
		staticChunks = pass.staticChunks,
		staticParts = pass.staticParts,
		partsAfterBarrage = pass.partsAfterBarrage,
		removedCells = pass.removedCells,
		dirtyChunksQueued = pass.dirtyChunksQueued,
		rebuiltChunks = pass.rebuiltChunks,
		carveMs = pass.carveMs,
		maxCarveMsPerRocket = maximumCarveMs,
		remeshCpuMs = pass.remeshCpuMs,
		maxRemeshCpuMsPerRocket = maximumRemeshCpuMs,
		remeshWallMs = pass.remeshWallMs,
		maxRemeshWallMsPerRocket = maximumRemeshWallMs,
		serverFrames = pass.serverFrames,
		serverHeapFrameSpikeKb = pass.serverHeapFrameSpikeKb,
		serverHeapPeakDeltaKb = pass.serverHeapPeakDeltaKb,
		serverHeapFloorDeltaKb = pass.serverHeapFloorDeltaKb,
		serverMemoryPeakDeltaMb = pass.serverMemoryPeakDeltaMb,
		serverNetworkSamples = pass.serverNetworkSamples,
		serverNetworkDelta = pass.serverNetworkDelta,
		serverNetworkCountersAvailable = pass.serverNetworkCountersAvailable,
		relativeRemeshWallImprovement = pass.relativeRemeshWallImprovement,
		client = {
			frames = client.frames,
			luauHeapPeakDeltaKb = client.luauHeapPeakDeltaKb,
			luauHeapFloorDeltaKb = client.luauHeapFloorDeltaKb,
			totalMemoryPeakDeltaMb = client.totalMemoryPeakDeltaMb,
			networkSamples = client.networkSamples,
			networkDelta = client.networkDelta,
			networkCountersAvailable = client.networkCountersAvailable,
		},
		clientFrameGuardPassed = client.frames ~= nil and client.frames.onePercentLowFps >= 45,
		correctnessPassed = pass.removedCells > 0 and pass.rebuiltChunks > 0,
	}
end

function BenchServer.run()
	assert(RunService:IsServer(), "the benchmark must be run in the Studio server")
	local player = Players:GetPlayers()[1]
	assert(player, "a Studio client must be connected to capture client frame times")
	local control, resultRemote = createControl()
	local comparison = runPartComparison()
	local candidateSettings = {
		{ chunkSize = 8, batchSize = 24 },
		{ chunkSize = 16, batchSize = 12 },
		{ chunkSize = 32, batchSize = 1 },
	}
	local candidates = {}
	for _, setting in ipairs(candidateSettings) do
		table.insert(candidates, runBarragePass(setting.chunkSize, setting.batchSize, player, control, resultRemote))
	end
	local selected = nil
	local fallback = candidates[1]
	for _, candidate in ipairs(candidates) do
		local candidateLow = candidate.client and candidate.client.frames and candidate.client.frames.onePercentLowFps or 0
		local fallbackLow = fallback.client and fallback.client.frames and fallback.client.frames.onePercentLowFps or 0
		if candidateLow > fallbackLow then
			fallback = candidate
		end
		if candidateLow >= 45 and candidate.remeshWallMs and candidate.removedCells > 0 and candidate.rebuiltChunks > 0 then
			if not selected or candidate.remeshWallMs < selected.remeshWallMs then
				selected = candidate
			end
		end
	end
	selected = selected or fallback
	local plateauPasses = {}
	local consecutivePlateauPasses = 0
	local previous = nil
	for index = 1, 8 do
		local current = runBarragePass(selected.chunkSize, selected.batchSize, player, control, resultRemote)
		if previous then
			local improvement = BenchmarkCore.relativeImprovement(previous.remeshWallMs, current.remeshWallMs)
			current.relativeRemeshWallImprovement = improvement
			if improvement and math.abs(improvement) < 0.03 then
				consecutivePlateauPasses += 1
			else
				consecutivePlateauPasses = 0
			end
		end
		table.insert(plateauPasses, current)
		previous = current
		if consecutivePlateauPasses >= 2 then
			break
		end
	end
	local candidateSummaries = {}
	local plateauSummaries = {}
	for _, pass in ipairs(candidates) do
		table.insert(candidateSummaries, summarizePass(pass))
	end
	for _, pass in ipairs(plateauPasses) do
		table.insert(plateauSummaries, summarizePass(pass))
	end
	return HttpService:JSONEncode({
		status = "completed",
		mode = "Studio Play",
		date = DateTime.now():ToIsoDate(),
		partComparison = comparison,
		candidateChunkSizes = candidateSummaries,
		selectedChunkSize = selected.chunkSize,
		selectedRemeshBatchSize = selected.batchSize,
		selectionMetric = "lowest remeshWallMs among correctness-passing candidates with client 1% low >= 45 FPS",
		plateauTargetImprovement = 0.03,
		plateauPasses = plateauSummaries,
		plateauReached = consecutivePlateauPasses >= 2,
		correctness = "each barrage pass reported removed voxel counts and completed dirty-chunk remeshes",
	})
end

function BenchServer.runProduction()
	assert(RunService:IsServer(), "the production plot benchmark must run on the server")
	local player = Players:GetPlayers()[1]
	local control, resultRemote = createControl()
	local ProductionPlotBenchmark = require(script.Parent:WaitForChild("ProductionPlotBenchmark"))
	return HttpService:JSONEncode(ProductionPlotBenchmark.run(control, resultRemote, player))
end

return BenchServer