# Embedded WABT tools

The Yenscript CLI embeds the official WABT `wat2wasm` binaries from release
**1.0.42** and extracts the matching binary to a temporary directory when a build
needs to assemble WAT. The `.ysp` compiler core never starts processes.

| File | Platform | Source | SHA-256 |
| --- | --- | --- | --- |
| `win-x64/wat2wasm.exe` | Windows x64 | `wabt-1.0.42-windows-x64.tar.gz` | `d5d742cb997c15ecc050fa64296bb72f53d005235e8fac66b14f3549d8567e6d` |
| `linux-x64/wat2wasm` | Linux x64 | `wabt-1.0.42-linux-x64.tar.gz` | `9e9ec8f737c890553951defcb1ee7f82de99fcafa32bef54990de27413794e7f` |

Release assets and their `.sha256` files are published at
<https://github.com/WebAssembly/wabt/releases/tag/1.0.42>. The Linux archive checksum
used when these binaries were imported was
`84895407a6bbb80e918f33b16b2fb2206021c150b6bc9ff6f761263a745ab131`; the Windows archive
comes from the same repository toolchain installed by `scripts/install-wabt.py`.
The binaries are unmodified. They are embedded through `Yenscript.Cli.csproj` with
the logical names `Yenscript.Cli.Tools.win-x64.wat2wasm.exe` and
`Yenscript.Cli.Tools.linux-x64.wat2wasm`.

The fixture baseline (`ir-baseline.json`) pins output produced by WABT 1.0.42. Update
these binaries, the baseline, and this file together as a deliberate change.

WABT is licensed under the Apache License 2.0; see `WABT-LICENSE.txt` in this
directory. The license notice is also included with `dist/` builds.
