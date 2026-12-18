local BenchmarkCore = require("./BenchmarkCore")

local samples = table.create(100, 0.016)
samples[100] = 0.2
local result = BenchmarkCore.frameMetrics(samples)
assert(result.samples == 100, "frame sample count must be reported")
assert(math.abs(result.p99FrameMs - 16) < 0.001, "p99 frame time must use the nearest-rank percentile")
assert(math.abs(result.onePercentAvgFrameMs - 200) < 0.001, "the worst one percent must be averaged")
assert(math.abs(result.onePercentLowFps - 5) < 0.001, "1% low must use the slowest one-percent average")
assert(math.abs(result.averageFrameMs - 17.84) < 0.001, "average frame time must be computed from all samples")

local empty = BenchmarkCore.frameMetrics({})
assert(empty.samples == 0 and empty.onePercentLowFps == nil, "empty samples must not invent a frame rate")

print("PASS frame percentile metrics")
print("PASS empty frame sample handling")