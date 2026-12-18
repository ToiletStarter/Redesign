local BenchmarkCore = {}

function BenchmarkCore.frameMetrics(samples)
	local count = #samples
	if count == 0 then
		return {
			samples = 0,
			averageFrameMs = nil,
			p99FrameMs = nil,
			worstFrameMs = nil,
			onePercentAvgFrameMs = nil,
			onePercentLowFps = nil,
		}
	end

	local sorted = table.clone(samples)
	table.sort(sorted)
	local total = 0
	for _, frameTime in ipairs(sorted) do
		total += frameTime
	end
	local tailCount = math.max(1, math.ceil(count * 0.01))
	local tailTotal = 0
	for index = count - tailCount + 1, count do
		tailTotal += sorted[index]
	end
	local tailAverage = tailTotal / tailCount
	local p99Index = math.min(count, math.ceil(count * 0.99))
	local p99 = sorted[p99Index]
	return {
		samples = count,
		averageFrameMs = total / count * 1000,
		p99FrameMs = p99 * 1000,
		worstFrameMs = sorted[count] * 1000,
		onePercentAvgFrameMs = tailAverage * 1000,
		onePercentLowFps = 1 / tailAverage,
	}
end

function BenchmarkCore.memoryDelta(before, after)
	return {
		totalMemoryMb = after.totalMemoryMb and before.totalMemoryMb and after.totalMemoryMb - before.totalMemoryMb or nil,
		luauHeapKb = after.luauHeapKb and before.luauHeapKb and after.luauHeapKb - before.luauHeapKb or nil,
	}
end

function BenchmarkCore.relativeImprovement(previous, current)
	if type(previous) ~= "number" or type(current) ~= "number" or previous <= 0 then
		return nil
	end
	return (previous - current) / previous
end

return BenchmarkCore