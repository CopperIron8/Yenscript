"""Minimal Wasmtime embedder: python -I scripts/run-wasm.py program.wasm.
Requires wasmtime==38.0.0. No WASI imports or OS permissions are linked.
The host caps fuel and memory, and treats one instance as one execution.
"""
import argparse
import hashlib
import json
from pathlib import Path
import random
import sys
import wasmtime


def run(filename, fuel, max_memory_mib):
    path = Path(filename)
    binary = path.read_bytes()
    metadata_path = path.with_suffix(".meta.json")
    metadata = json.loads(metadata_path.read_text()) if metadata_path.exists() else None
    if metadata and metadata["wasmSha256"] != hashlib.sha256(binary).hexdigest():
        raise ValueError("Stale source metadata: binary checksum mismatch")
    config = wasmtime.Config()
    config.consume_fuel = True
    engine = wasmtime.Engine(config)
    store = wasmtime.Store(engine)
    store.set_fuel(fuel)
    store.set_limits(memory_size=max_memory_mib * 1024 * 1024)
    linker = wasmtime.Linker(engine)
    for level in ("print", "warning", "error"):
        def callback(caller, ptr, length, level=level):
            memory = caller.get("memory")
            if ptr < 0 or length < 0 or ptr + length > memory.data_len(caller):
                raise wasmtime.Trap("Invalid console string range")
            text = bytes(memory.read(caller, ptr, ptr + length)).decode("utf-8")
            print(text if level == "print" else level + ": " + text,
                  file=sys.stdout if level == "print" else sys.stderr)
        linker.define_func("env", "console_" + level,
                           wasmtime.FuncType([wasmtime.ValType.i32(), wasmtime.ValType.i32()], []),
                           callback, access_caller=True)
    def console_read(caller, ptr, capacity):
        memory = caller.get("memory")
        if ptr < 0 or capacity < 0 or ptr + capacity > memory.data_len(caller):
            raise wasmtime.Trap("Invalid console input buffer")
        line = sys.stdin.readline()
        if line.endswith("\n"):
            line = line[:-1]
        if line.endswith("\r"):
            line = line[:-1]
        data = line.encode("utf-8")
        if len(data) > capacity:
            data = data[:capacity]
        if data:
            memory.write(caller, data, ptr)
        return len(data)
    linker.define_func("env", "console_read",
                       wasmtime.FuncType([wasmtime.ValType.i32(), wasmtime.ValType.i32()],
                                         [wasmtime.ValType.i32()]),
                       console_read, access_caller=True)
    def console_beep(duration, frequency):
        if duration < 0 or frequency < 37 or frequency > 32767:
            raise wasmtime.Trap("Invalid console beep parameters")
        if duration == 0:
            return
        if sys.platform == "win32":
            try:
                import winsound
                winsound.Beep(frequency, duration)
            except (ImportError, RuntimeError):
                pass
        else:
            sys.stdout.write("\a")
            sys.stdout.flush()
    linker.define_func("env", "console_beep",
                       wasmtime.FuncType([wasmtime.ValType.i32(), wasmtime.ValType.i32()], []),
                       console_beep)
    color_foreground = [30, 34, 32, 36, 31, 35, 33, 37, 90, 94, 92, 96, 91, 95, 93, 97]
    color_background = [40, 44, 42, 46, 41, 45, 43, 47, 100, 104, 102, 106, 101, 105, 103, 107]
    console_colors = {"text": 7, "background": 0}
    def get_text_color():
        return console_colors["text"]
    def set_text_color(value):
        if value < 0 or value > 15:
            raise wasmtime.Trap("Invalid console color")
        console_colors["text"] = value
        sys.stdout.write("\x1b[" + str(color_foreground[value]) + "m")
        sys.stdout.flush()
    def get_background_color():
        return console_colors["background"]
    def set_background_color(value):
        if value < 0 or value > 15:
            raise wasmtime.Trap("Invalid console color")
        console_colors["background"] = value
        sys.stdout.write("\x1b[" + str(color_background[value]) + "m")
        sys.stdout.flush()
    def reset_color():
        console_colors["text"] = 7
        console_colors["background"] = 0
        sys.stdout.write("\x1b[0m")
        sys.stdout.flush()
    linker.define_func("env", "console_get_text_color",
                       wasmtime.FuncType([], [wasmtime.ValType.i32()]), get_text_color)
    linker.define_func("env", "console_set_text_color",
                       wasmtime.FuncType([wasmtime.ValType.i32()], []), set_text_color)
    linker.define_func("env", "console_get_background_color",
                       wasmtime.FuncType([], [wasmtime.ValType.i32()]), get_background_color)
    linker.define_func("env", "console_set_background_color",
                       wasmtime.FuncType([wasmtime.ValType.i32()], []), set_background_color)
    linker.define_func("env", "console_reset_color",
                       wasmtime.FuncType([], []), reset_color)
    def random_bits():
        value = random.getrandbits(32)
        return value - (1 << 32) if value >= (1 << 31) else value
    linker.define_func("env", "random_bits",
                       wasmtime.FuncType([], [wasmtime.ValType.i32()]),
                       random_bits)
    module = wasmtime.Module(engine, binary)
    instance = linker.instantiate(store, module)
    try:
        instance.exports(store)["_start"](store)
    except wasmtime.Trap as trap:
        print("WASM trap:", trap, file=sys.stderr)
        if metadata:
            for frame in trap.frames:
                locations = [m for m in metadata["mappings"]
                             if m["functionIndex"] == frame.func_index and m["offset"] == frame.module_offset]
                if locations:
                    location = locations[0]
                    print(f"  --> {metadata['source']}:{location['line']}:{location['column']}", file=sys.stderr)
                    break
        return 1
    return 0


def main(argv):
    parser = argparse.ArgumentParser(
        description="Run a compiled Yenscript module once with bounded fuel and memory; no WASI.")
    parser.add_argument("filename", help="path to the .wasm file")
    parser.add_argument("--fuel", type=int, default=1_000_000,
                        help="fuel budget for the single _start invocation (default: 1000000)")
    parser.add_argument("--max-memory-mib", type=int, default=64,
                        help="memory ceiling in MiB (default: 64)")
    args = parser.parse_args(argv)
    return run(args.filename, args.fuel, args.max_memory_mib)


if __name__ == "__main__":
    try:
        raise SystemExit(main(sys.argv[1:]))
    except (OSError, ValueError, wasmtime.WasmtimeError) as error:
        print("Host error:", error, file=sys.stderr)
        raise SystemExit(1)
