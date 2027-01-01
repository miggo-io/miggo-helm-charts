# Notes for coding agents

[CONTRIBUTING.md](CONTRIBUTING.md) has the test commands and what CI checks. This file has the decisions behind the chart that a change could undo by accident. Add to it when a change brings a new one. This repository is public: no customer names, internal hosts or ticket details.

## Memory

By default a Collector (64Mi) runs on every node of a cluster, and so does the Runtime (256Mi) once it is enabled, so their limits are budgets. Raise a default only with a measurement that shows why.

- **The chart and its images ship together.** These limits need the images the chart ships, or later ones. An older Collector image does not start with this chart's configuration, and an older Runtime needs 700Mi.
- **Sizes follow `resources.limits.memory`.** The Collector's `memory_limiter` takes percentages of it, and `GOMEMLIMIT` is 50% of it (`collectorGomemlimit`), since the Collector's own binary takes most of the other half. The other components get 80% (`gomemlimit`). Don't add an absolute size: it stays behind when someone changes the limit.
- **The Collector's built-in queues are on disk, limited in bytes, with one consumer each.** Only the 1 MiB queue for diagnostics is in memory. An exporter added with `miggoCollector.extraExporters` queues in memory unless its `sending_queue` sets `storage: file_storage/queue`, as the chart's README shows. While the backend is down, a queue in memory or a second consumer gets a 64Mi Collector killed.
- **An exporter's `max_size` stays above the largest record.** A larger record is dropped after its sender got a success.
- **The Runtime's liveness and readiness probes both use `/health`, on purpose.** With too little memory the Runtime is not killed: it goes quiet and stops reporting. `/health` fails when it falls behind, so the pod turns not ready and restarts, and its log says which value to raise.
- **Judge a Collector by the memory the kernel can't drop:** `container_memory_usage_bytes` minus `container_memory_cache`. The working set, which `kubectl top` shows, also counts pages of the program file, which the kernel drops when it needs room, so a healthy Collector can show 57 of 64Mi. The sign of too little is a rate of `container_memory_failures_total{failure_type="pgmajfault"}`, page faults that read from disk, that stays up after start-up. A burst at start-up is normal, and so are `pgfault` ones at any time.

In `charts/miggo/tests`, `collector-footprint`, `collector-per-node`, `exporter-size-limits` and `runtime-profiler` hold the limits and queues in place. Render the example snapshots with Helm 4, as CI does: Helm 3's output differs.

## Defaults

- **`miggoRuntime.profiler.samplesPerSecond` is 19 and stays free of common factors with 10.** CPU limits work in periods of 100 ms, so 10 a second. 20 samples a second always hit the same 2 points of the period and 18 the same 9, so a container at its CPU limit can go unseen. 19 hits 19 different points. To compare rates, run a few dozen busy containers with `--cpus 0.1` and count the samples of each one: none may have zero.

The Linux packages of the sensor use this chart's keys and defaults. A new key or a changed default is needed there too.
