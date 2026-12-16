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

Method: 500,000 iterations per export, a fresh `AomSession` per run, median of
three runs, Windows x64, .NET 10, Wasmtime 50.0.1. Results are machine-dependent.

| Mode | tables | strings | nested |
| --- | ---: | ---: | ---: |
| Legacy | 18.0 ms | 18.3 ms | 28.9 ms |
| MAOM | 18.2 ms | 18.8 ms | 28.3 ms |
| AAOM | 16.5 ms | 21.1 ms | 35.8 ms |

MAOM and Legacy are equivalent in generated behavior; the small differences are
measurement noise. AAOM pays reference-counting and header overhead on dynamic
strings and nested tables, while table-heavy workloads can benefit from block
reuse. The current AAOM overhead is about 15% for the string workload and about
24% for the nested-table workload in this run.

The memory behavior differs sharply. With a 2 MiB memory ceiling and 100,000
iterations of each workload in one program, Legacy and MAOM both trap on memory
exhaustion, while AAOM completes because its intermediate tables and strings are
released during execution.

AAOM is deterministic reference counting without a garbage collector.
Values returned to the host remain owned by the host; automatic mode does not
reclaim host-held return values.
