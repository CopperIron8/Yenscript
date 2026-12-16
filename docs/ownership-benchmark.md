# Ownership mode benchmark

Three compilation modes were compared using the same Yenscript source:

- **Legacy**: no ownership directive (the original allocator/lifetime model);
- **MAOM**: `@ManualOwnershipManagment;` (explicit manual mode);
- **AAOM**: `@AutomaticOwnershipManagment;` (automatic reference-counted mode).

The workload exports three functions, each taking an iteration count:
`tables` allocates a four-element `table<int>` per iteration and reads one
element; `strings` allocates `strings:concat("abc", "def")` and reads its
length; `nested` allocates `table<table<int>>` and reads a chained
`values:Get(0):Get(0)`.

Method: 1,000,000 iterations per export, a fresh `AomSession` per run, median of
five runs, Windows x64, .NET 10, Wasmtime 50.0.1. Results are machine-dependent.

| Mode | tables | strings | nested |
| --- | ---: | ---: | ---: |
| Legacy | 38.9 ms | 38.1 ms | 60.9 ms |
| MAOM | 39.5 ms | 37.7 ms | 60.6 ms |
| AAOM | 34.5 ms | 45.3 ms | 76.9 ms |

MAOM and Legacy are equivalent in generated behavior; the small differences are
measurement noise. AAOM pays reference-counting and header overhead on dynamic
strings and nested tables, while table-heavy workloads can benefit from block
reuse. The current AAOM overhead is about 19% for the string workload and about
26% for the nested-table workload in this run; the table workload is about 11%
faster than Legacy in this run.

The memory behavior differs sharply. With a 2 MiB memory ceiling and 100,000
iterations of each workload in one program, Legacy and MAOM both trap on memory
exhaustion, while AAOM completes because its intermediate tables and strings are
released during execution.

AAOM is deterministic reference counting without a garbage collector.
Values returned to the host remain owned by the host; automatic mode does not
reclaim host-held return values.
