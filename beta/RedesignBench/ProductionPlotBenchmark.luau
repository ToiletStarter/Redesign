local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Stats = game:GetService("Stats")
local Config = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("Config"))
local VoxelRuntime = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("VoxelRuntime"))
local BenchmarkCore = require(script.Parent:WaitForChild("BenchmarkCore"))

local ProductionPlotBenchmark = {}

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
			or string.find(name, "sent data packets", 1, true)
			or string.find(name, "received data packets", 1, true)
			or string.find(name, "totalpackets", 1, true)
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

local function clonePlotForBenchmark(source)
	local root = Instance.new("Folder")
	root.Name = "RedesignBenchProductionPlot"
	for name, value in pairs(source:GetAttributes()) do
		root:SetAttribute(name, value)
	end
	root.Parent = ServerStorage
	local children = source:GetChildren()
	for index, child in ipairs(children) do
		local clone = child:Clone()
		clone.Parent = root
		if index % 32 == 0 then
			RunService.Heartbeat:Wait()
		end
	end
	return root
end

function ProductionPlotBenchmark.run(control, resultRemote, player)
	assert(RunService:IsServer(), "the production plot benchmark must run on the server")
	player = player or Players:GetPlayers()[1]
	assert(player, "a Studio client must be connected to capture frame times")
	control = control or ReplicatedStorage:WaitForChild("RedesignBenchControl")
	resultRemote = resultRemote or control:WaitForChild("Result")
	local source = workspace:FindFirstChild("RedesignVoxelPlot")
	assert(source and source:GetAttribute("BakedAtEditTime") == true, "the edit-time plot is required")
	local memoryBefore = memorySample()
	local root = clonePlotForBenchmark(source)
	local runtime = VoxelRuntime.new(root, Config.plot)
	local partsBefore = countParts(root)
	local chunksBefore = #root:GetChildren()
	local memoryStart = memorySample()
	local heapStart = memoryStart.luauHeapKb
	local heapPrevious = heapStart
	local heapPeakDelta = 0
	local heapFloorDelta = 0
	local heapFrameSpike = 0
	local networkStart = networkSnapshot()
	local networkPeak = {}
	local networkSamples = 0
	local networkFrame = 0
	local frames = {}
	local recording = true
	local frameConnection = RunService.Heartbeat:Connect(function(deltaTime)
		if not recording then
			return
		end
		table.insert(frames, deltaTime)
		local heap = gcinfo()
		local difference = heap - heapStart
		heapPeakDelta = math.max(heapPeakDelta, difference)
		heapFloorDelta = math.min(heapFloorDelta, difference)
		heapFrameSpike = math.max(heapFrameSpike, math.abs(heap - heapPrevious))
		heapPrevious = heap
		networkFrame += 1
		if networkFrame % 30 == 0 then
			networkSamples += 1
			for name, value in pairs(networkSnapshot()) do
				networkPeak[name] = math.max(networkPeak[name] or -math.huge, value)
			end
		end
	end)
	local clientMetrics
	local received = Instance.new("BindableEvent")
	local resultConnection = resultRemote.OnServerEvent:Connect(function(from, kind, payload)
		if from == player and kind == "ClientMetrics" then
			clientMetrics = payload
			received:Fire()
		end
	end)
	local fxRemote = ReplicatedStorage:WaitForChild("RedesignRemotes"):WaitForChild("ProjectileFx")
	local lightRemote = ReplicatedStorage:WaitForChild("RedesignRemotes"):WaitForChild("LightFlash")
	local centerX = root:GetAttribute("CenterX")
	local centerZ = root:GetAttribute("CenterZ")
	local topY = root:GetAttribute("TopY")
	assert(type(centerX) == "number" and type(centerZ) == "number" and type(topY) == "number", "baked plot coordinates are missing")
	local centers = {
		Vector3.new(centerX - 80, topY, centerZ - 80),
		Vector3.new(centerX - 40, topY, centerZ - 80),
		Vector3.new(centerX, topY, centerZ - 80),
		Vector3.new(centerX + 40, topY, centerZ - 80),
		Vector3.new(centerX + 80, topY, centerZ - 80),
		Vector3.new(centerX - 80, topY, centerZ - 40),
		Vector3.new(centerX, topY, centerZ - 40),
		Vector3.new(centerX + 80, topY, centerZ - 40),
	}
	local removedCells = 0
	local dirtyChunks = 0
	local rebuiltChunks = 0
	local carveMs = 0
	local remeshCpuMs = 0
	local remeshWallMs = 0
	local craters = {}
	control:SetAttribute("Active", true)
	RunService.Heartbeat:Wait()
	for index, center in ipairs(centers) do
		local carve = runtime:carveCrater(center, Config.weapon.craterRadius, Config.weapon.craterDepth)
		assert(carve.removedCells > 0 and carve.dirtyChunks > 0, "production crater did not invalidate plot chunks")
		removedCells += carve.removedCells
		dirtyChunks += carve.dirtyChunks
		carveMs += carve.carveMs
		fxRemote:FireAllClients("Explosion", center, Config.weapon.craterRadius)
		lightRemote:FireAllClients(center, 0.12)
		local remesh = runtime:waitForIdle()
		assert(remesh.rebuiltChunks > 0, "production crater did not remesh dirty plot chunks")
		rebuiltChunks += remesh.rebuiltChunks
		remeshCpuMs += remesh.remeshCpuMs
		remeshWallMs += remesh.remeshWallMs
		table.insert(craters, {
			index = index,
			removedCells = carve.removedCells,
			dirtyChunks = carve.dirtyChunks,
			rebuiltChunks = remesh.rebuiltChunks,
			carveMs = carve.carveMs,
			remeshCpuMs = remesh.remeshCpuMs,
			remeshWallMs = remesh.remeshWallMs,
		})
		task.wait(0.18)
	end
	local memoryAfter = memorySample()
	local networkEnd = networkSnapshot()
	local partsAfter = countParts(root)
	local serverFrames = BenchmarkCore.frameMetrics(frames)
	recording = false
	frameConnection:Disconnect()
	control:SetAttribute("Active", false)
	local deadline = os.clock() + 4
	while not clientMetrics and os.clock() < deadline do
		task.wait()
	end
	resultConnection:Disconnect()
	received:Destroy()
	local report = {
		plotDimensionsStuds = { Config.plot.width, Config.plot.height, Config.plot.depth },
		voxelSize = Config.plot.cellSize,
		chunkSize = Config.plot.chunkSize,
		chunksBefore = chunksBefore,
		partsBefore = partsBefore,
		partsAfter = partsAfter,
		rockets = #centers,
		removedCells = removedCells,
		dirtyChunksQueued = dirtyChunks,
		rebuiltChunks = rebuiltChunks,
		carveMs = carveMs,
		remeshCpuMs = remeshCpuMs,
		remeshWallMs = remeshWallMs,
		serverFrames = serverFrames,
		serverHeapStartKb = heapStart,
		serverHeapPeakDeltaKb = heapPeakDelta,
		serverHeapFloorDeltaKb = heapFloorDelta,
		serverHeapFrameSpikeKb = heapFrameSpike,
		serverMemoryBeforeCloneMb = memoryBefore.totalMemoryMb,
		serverMemoryStartMb = memoryStart.totalMemoryMb,
		serverMemoryEndMb = memoryAfter.totalMemoryMb,
		serverMemoryDeltaMb = BenchmarkCore.memoryDelta(memoryBefore, memoryAfter).totalMemoryMb,
		serverNetworkSamples = networkSamples,
		serverNetworkPeak = networkPeak,
		serverNetworkDelta = networkDelta(networkStart, networkEnd),
		serverNetworkCountersAvailable = next(networkPeak) ~= nil,
		client = clientMetrics,
		craters = craters,
		correctness = "all production fixture impacts removed voxels and remeshed dirty chunks",
	}
	root:Destroy()
	RunService.Heartbeat:Wait()
	return report
end

return ProductionPlotBenchmark