use anyhow::{Context, Result, anyhow};
use std::io::{BufRead, Write};
use std::process::ExitCode;
use wasmtime::{Caller, Config, Engine, Linker, Module, Store, StoreLimits, StoreLimitsBuilder};

struct HostState {
    limits: StoreLimits,
}

fn run() -> Result<bool> {
    let path = std::env::args()
        .nth(1)
        .context("Usage: yenscript-wasmtime-test-host program.wasm")?;
    let mut config = Config::new();
    config.consume_fuel(true);
    let engine = Engine::new(&config)?;
    let module = Module::from_file(&engine, &path)?;
    let mut linker = Linker::new(&engine);
    for name in ["console_print", "console_warning", "console_error"] {
        linker.func_wrap(
            "env",
            name,
            move |mut caller: Caller<'_, HostState>, ptr: i32, len: i32| -> Result<()> {
                let memory = caller
                    .get_export("memory")
                    .and_then(|export| export.into_memory())
                    .ok_or_else(|| anyhow!("Missing memory export"))?;
                let start = usize::try_from(ptr).context("Negative string pointer")?;
                let length = usize::try_from(len).context("Negative string length")?;
                let end = start.checked_add(length).context("String range overflow")?;
                let bytes = memory
                    .data(&caller)
                    .get(start..end)
                    .ok_or_else(|| anyhow!("String outside linear memory"))?;
                println!("{name}: {}", std::str::from_utf8(bytes)?);
                Ok(())
            },
        )?;
    }
    linker.func_wrap(
        "env",
        "console_read",
        move |mut caller: Caller<'_, HostState>, ptr: i32, capacity: i32| -> Result<i32> {
            let memory = caller
                .get_export("memory")
                .and_then(|export| export.into_memory())
                .ok_or_else(|| anyhow!("Missing memory export"))?;
            let start = usize::try_from(ptr).context("Negative input buffer pointer")?;
            let capacity = usize::try_from(capacity).context("Negative input capacity")?;
            let end = start
                .checked_add(capacity)
                .ok_or_else(|| anyhow!("Input buffer range overflow"))?;
            if end > memory.data(&caller).len() {
                return Err(anyhow!("Input buffer outside linear memory"));
            }
            let mut line = String::new();
            let stdin = std::io::stdin();
            let read = stdin.lock().read_line(&mut line)?;
            if read == 0 {
                line.clear();
            } else if line.ends_with('\n') {
                line.pop();
                if line.ends_with('\r') {
                    line.pop();
                }
            }
            let bytes = line.as_bytes();
            let count = bytes.len().min(capacity);
            memory
                .data_mut(&mut caller)
                .get_mut(start..start + count)
                .ok_or_else(|| anyhow!("Input buffer outside linear memory"))?
                .copy_from_slice(&bytes[..count]);
            Ok(count as i32)
        },
    )?;
    linker.func_wrap(
        "env",
        "console_beep",
        move |duration: i32, frequency: i32| -> Result<()> {
            if duration < 0 || !(37..=32767).contains(&frequency) {
                anyhow::bail!("Invalid console beep parameters");
            }
            if duration > 0 {
                print!("\x07");
                std::io::stdout().flush()?;
            }
            Ok(())
        },
    )?;
    linker.func_wrap("env", "random_bits", || -> i32 {
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.subsec_nanos() as i32)
            .unwrap_or(0)
    })?;
    let limits = StoreLimitsBuilder::new()
        .memory_size(64 * 1024 * 1024)
        .build();
    let mut store = Store::new(&engine, HostState { limits });
    store.limiter(|state| &mut state.limits);
    store.set_fuel(1_000_000)?;
    let instance = linker.instantiate(&mut store, &module)?;
    let start = instance.get_typed_func::<(), ()>(&mut store, "_start")?;
    match start.call(&mut store, ()) {
        Ok(()) => Ok(true),
        Err(trap) => {
            eprintln!("execution trapped: {trap:#}");
            // Prove trap containment: a typed export remains callable afterwards.
            let alloc = instance.get_typed_func::<i32, i32>(&mut store, "alloc")?;
            anyhow::ensure!(
                alloc.call(&mut store, 8)? > 0,
                "Allocation failed after trap"
            );
            eprintln!("host survived trap");
            Ok(false)
        }
    }
}

fn main() -> ExitCode {
    match run() {
        Ok(true) => ExitCode::SUCCESS,
        Ok(false) => ExitCode::FAILURE,
        Err(error) => {
            eprintln!("host error: {error:#}");
            ExitCode::FAILURE
        }
    }
}
