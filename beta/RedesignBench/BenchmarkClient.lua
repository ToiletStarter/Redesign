local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local BenchmarkCore = require(script.Parent:WaitForChild("BenchmarkCore"))
local player = Players.LocalPlayer
local control = ReplicatedStorage:WaitForChild("RedesignBenchControl")
local results = control:WaitForChild("Result")
local recording = false
local frameSamples = {}
local heapStart = 0
local heapPeakDelta = 0
local heapFloorDelta = 0
local memoryStart = nil
local memoryPeakDelta = nil
local networkPeak = {}
local networkStart = {}
local networkSamples = 0
local networkFrame = 0
local memoryFrame = 0

local function totalMemoryMb()
	local ok, value = pcall(function()
		return Stats:GetTotalMemoryUsageMb()
	end)
	return ok and value or nil
end

local function numericValue(instance)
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

local function networkCounters()
	local output = {}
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
			local value = numericValue(instance)
			if value then
				output[instance.Name] = value
			end
		end
	end
	return output
end

local function beginCapture()
	recording = true
	frameSamples = {}
	heapStart = gcinfo()
	heapPeakDelta = 0
	heapFloorDelta = 0
	memoryStart = totalMemoryMb()
	memoryPeakDelta = 0
	networkPeak = {}
	networkStart = networkCounters()
	networkSamples = 0
	networkFrame = 0
	memoryFrame = 0
end

local function finishCapture()
	recording = false
	local frameMetrics = BenchmarkCore.frameMetrics(frameSamples)
	local counters = networkCounters()
	local networkDifference = {}
	for name, value in pairs(counters) do
		networkPeak[name] = math.max(networkPeak[name] or -math.huge, value)
		if networkStart[name] ~= nil then
			networkDifference[name] = value - networkStart[name]
		end
	end
	results:FireServer("ClientMetrics", {
		frames = frameMetrics,
		luauHeapStartKb = heapStart,
		luauHeapPeakDeltaKb = heapPeakDelta,
		luauHeapFloorDeltaKb = heapFloorDelta,
		totalMemoryStartMb = memoryStart,
		totalMemoryPeakDeltaMb = memoryPeakDelta,
		networkSamples = networkSamples,
		networkStart = networkStart,
		networkPeak = networkPeak,
		networkDelta = networkDifference,
		networkCountersAvailable = next(networkPeak) ~= nil,
	})
end

local function updateCaptureState()
	if control:GetAttribute("Active") == true then
		if not recording then
			beginCapture()
		end
	elseif recording then
		finishCapture()
	end
end

control:GetAttributeChangedSignal("Active"):Connect(updateCaptureState)
RunService.RenderStepped:Connect(function(deltaTime)
	if not recording then
		return
	end
	table.insert(frameSamples, deltaTime)
	local heapDelta = gcinfo() - heapStart
	heapPeakDelta = math.max(heapPeakDelta, heapDelta)
	heapFloorDelta = math.min(heapFloorDelta, heapDelta)
	memoryFrame += 1
	if memoryStart and memoryFrame % 30 == 0 then
		local memory = totalMemoryMb()
		if memory then
			memoryPeakDelta = math.max(memoryPeakDelta or -math.huge, memory - memoryStart)
		end
	end
	networkFrame += 1
	if networkFrame % 30 == 0 then
		local counters = networkCounters()
		networkSamples += 1
		for name, value in pairs(counters) do
			networkPeak[name] = math.max(networkPeak[name] or -math.huge, value)
		end
	end
end)

if player and control:GetAttribute("Active") == true then
	beginCapture()
end