# Ownership mode benchmark

Three compilation modes were compared using the same Yenscript source:

- **Legacy**: no ownership directive (the original allocator/lifetime model);
- **MAOM**: `@ManualOwnershipManagment;` (explicit manual mode);
- **AAOM**: `@AutomaticOwnershipManagment;` (automatic reference-counted mode).

The benchmark project lives in
[Yenrun](https://github.com/Yenscript/Yenrun/tree/main/benchmarks/OwnershipBenchmark)
and contains the three source variants and precompiled fixtures.

Workloads:

- `tables`: allocate a four-element `table<int>` per iteration and read one
  element;
- `strings`: allocate `strings:concat("abc", "def")` and read its length;
- `nested`: allocate `table<table<int>>` and read a chained
  `values:Get(0):Get(0)`;
- `records`: construct nested records, deep-copy them through a function
  argument, declaration and return, and mutate a field;
- `recordTables`: construct a flat `table<Particle>` per iteration, copy an
  element out with `Get`, mutate it, write it back with `Set`, and read it
  through a temporary record field access;
- `aos`: update a fixed `table<Particle>` one element at a time using `Get`,
  field mutation and `Set` (array-of-structures);
- `soa`: update fixed parallel `table<float>` fields using primitive `Get`/`Set`
  (structure-of-arrays).

Method: fresh `AomSession` per run, median of five runs, Windows x64, .NET 10,
Wasmtime 50.0.1. `tables`, `strings`, `nested`, `aos` and `soa` use 1,000,000
iterations; the allocation-heavy `records` and `recordTables` workloads use
200,000. Results are machine-dependent.

| Mode | tables | strings | nested | records | recordTables | aos | soa |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Legacy | 39.9 ms | 40.3 ms | 64.8 ms | 91.3 ms | 110.2 ms | 216.1 ms | 37.6 ms |
| MAOM | 38.2 ms | 40.2 ms | 64.3 ms | 85.9 ms | 106.0 ms | 211.2 ms | 37.3 ms |
| AAOM | 34.2 ms | 44.0 ms | 77.3 ms | 91.7 ms | 126.7 ms | 246.9 ms | 38.2 ms |

MAOM and Legacy are equivalent in generated behavior; small differences are
measurement noise. AAOM pays reference-counting and ownership bookkeeping on
dynamic strings, nested tables, flat record tables and AoS record access; block
reuse can make allocation-heavy table workloads faster. In this run the AAOM
overhead is about 14% for `recordTables` and `aos`, while `records` and `soa` are
within noise.

The layout result is the important DOD signal: in Legacy, `aos` takes 216.1 ms
versus 37.6 ms for `soa` (about 5.7x slower); in AAOM the gap is about 6.5x.
Current `table<Record>` semantics copy the whole record (including nested
records) on `Get` and `Set`; parallel primitive tables avoid those copies and
allocations. This is the next optimization target for DOD: direct/borrowed
element-field access or views instead of copy-out/copy-in.

The memory behavior differs sharply. With a 2 MiB memory ceiling and 100,000
iterations of each of the original `tables`/`strings`/`nested` workloads in one
program, Legacy and MAOM both trap on memory exhaustion, while AAOM completes
because its intermediate tables and strings are released during execution. A
separate 20,000-iteration record-table/string churn program shows the same split:
Legacy and MAOM trap at 2 MiB and AAOM finishes with `churn-ok`.

AAOM is deterministic reference counting without a garbage collector. Values
returned to the host remain owned by the host; automatic mode does not reclaim
host-held return values.
