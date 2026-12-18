# Benchmark records

`2026-12-18_studio.json` contains measured Studio Play output from the local server and one client. It records the 512-cell naive-versus-greedy fixture, the 8-rocket chunk/batch tuning runs and plateau passes, plus the non-destructive full-production-plot barrage.

Run `BenchServer.run()` or `BenchServer.runProduction()` in the Studio Server DataModel while one client is connected. The module returns the measured JSON report; retain that exact return value as a dated record here. Memory values use Roblox Stats and gcinfo; frame metrics use actual Heartbeat/RenderStepped samples; crater and remesh times use os.clock. If a Stats network counter is not exposed on a client, the report marks it unavailable rather than filling in a value.

The fixture ratio is not an end-to-end place ratio. The full 2,620,860-cell one-part-per-cell baseline is intentionally not instantiated; use the production barrage and its correctness checks for place-level measurements.