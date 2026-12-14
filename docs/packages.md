# Packages and standard library

`.ysp` files are manifests, native host declarations, and optionally Yenscript
function implementations compiled into the importing module. They are not executable
plugins: `system`, `math`, and `json` are embedded, and other packages come from files
or host-supplied text.

## Resolution

```yenscript
using package system;
using package local as l;
using package "../packages/custom.ysp" as custom;
using package "C:/Users/Me/Documents/host.ysp" as host;
from system import *;
from custom import *;
fn main() { console:print("ready"); }
```

Named `local` resolves to `local.ysp` beside the source. Explicit relative paths
resolve against the source directory. Dependencies resolve against the declaring
package's directory, not the process working directory. Absolute paths are supported.
Use forward slashes on Windows or escape backslashes inside quoted strings.

`using` registers a package; wildcard `from` exposes its declarations. An alias
replaces the package's source-visible name. `from` must follow its `using`.
Bindings are per source file. Only wildcard imports are supported.

Each package file must be referenced consistently. If the same file is reached through
two different reference strings (for example `custom.ysp` and `./custom.ysp`), the CLI
rejects the program instead of loading the package twice. The compiler core keys package
sources by the exact reference string, so an embedding host must supply a map keyed by
every reference that appears in the source and in dependency declarations. Canonical
package identities are a planned API change; until then a file has exactly one reference.

The resolver rejects cycles, missing files, conflicting references, and invalid
manifests. The core validates missing/cyclic dependencies and exact version matches
also for embedding callers. Version constraints are **exact strings**, not semver
ranges or a package manager. A dependency is loaded for type checking/linking, not
automatically wildcard-imported into source scope. Files sharing a manifest name
must have identical declarations/version; conflicting definitions are rejected.

## Embedded packages

`system`, `math`, and `json` are built in. Their `.ysp` texts are embedded resources
of the `Yenscript.Core` assembly (`Wasm/system.ysp`, `Wasm/math.ysp`,
`Wasm/json.ysp`, with logical names `Yenscript.Core.Wasm.<name>.ysp`).
`WasmPackages.loadBuiltin` reads one through `GetManifestResourceStream`,
`WasmPackages.loadSystem` is the `system` shortcut, and `WasmPackages.loadBuiltins`
returns all three. The published compiler embeds `Yenscript.Core` (and therefore
these resources) inside `yenscriptc.exe` through Native AOT.

The CLI resolver skips built-in references instead of looking for files, and the
compiler core adds all three packages to its package map before validation. A
host-supplied source map containing a `system`, `math`, or `json` key is rejected
with `E212` ("The built-in ... package cannot be replaced"). User packages cannot
declare one of those package names or use the reserved `__yenscript` host module.

Built-in native declarations target either the host-facing `env` module (`console`)
or the internal `__yenscript` module. The latter resolves to portable runtime
functions emitted by the compiler (`WasmBuiltins.fs` and `WasmJson.fs`) and adds no
external imports. Built-in packages are always present in the compiler's package
map; other packages still require explicit `using package` declarations.

## Manifest and host declarations

```text
package custom;
version "1.0.0";
requires "base.ysp" version "1.0.0";

native function add(left: int, right: int): int @host "host" "add";
native object output {
    method write(message: string): void @host "host" "write";
}
native enum Mode { First; Second; }
native type Counter {
    property Value: int @get "host" "counter_get" @set "host" "counter_set";
    method Add(amount: int): int @host "host" "counter_add";
    static Default: Counter @host "host" "counter_default";
}
native function create(): Counter @host "host" "counter_create";
```

- Package header and version are required; dependencies precede declarations.
- `@host "module" "name"` identifies a WASM import, not an F# implementation.
- Functions and objects use the listed parameters.
- Instance methods receive an implicit first i32 handle parameter.
- Property getters take the handle; setters take handle then value. Omit `@set`
  for read-only properties. Properties are backed by the host, not compiler memory fields.
- Static members are zero-argument host getters.
- Enum cases are distinct typed constants numbered from zero.
- String host arguments expand to `(ptr, len)`. String returns are a descriptor
  reference. Table/native values are i32 references/handles. See [ABI](embedding.md).
- Opaque type declarations may have empty bodies. User-defined classes or generic
  package types are not implemented. `table<T>` is a built-in type constructor.
- `system`, `math`, `json`, and module namespace `__yenscript` are reserved.

At instantiation the embedder must provide the declared host imports, including
imports of resolved dependencies even when not called by the entry function.
Do not declare operating-system capabilities unless the host intends to grant them.

## Yenscript functions in packages

A `.ysp` file may contain ordinary `fn` declarations alongside `native` declarations.
Package functions are compiled into the importing module; they are not host imports.

```text
package helpers;
version "1.0.0";

native function add(a: int, b: int): int @host "host" "add";

fn square(value: int): int {
    return value * value;
}

fn addThenSquare(a: int, b: int): int {
    return square(add(a, b));
}
```

Main source imports package functions like native functions: `from alias import *;`
makes them callable by name, and `alias:name(...)` calls them qualified. Native and
Yenscript declarations share the package namespace, so duplicate names are rejected
(`E211`). `export fn` is not allowed in packages (`E210`).

Package functions may call each other and themselves recursively, call native functions
and object methods declared in the same package, and use the package's native
types/enums. Statement-level source markers are not emitted for package bodies, so
`meta.json` describes the main source only. Errors inside package functions name the
package and its line/column in the diagnostic message; the diagnostic position is
reported at `1:1` of the main source.

Cross-package calls from package functions are not implemented yet: a `requires`
dependency is still resolved and validated and can supply qualified type names, but a
package function cannot call another package's functions or objects.

## Machine signatures

Native declarations are resolved to typed internal and external `FuncSig` values:
`float` is f32; int/bool/enums/handles/tables are i32. An internal string argument is
still one i32 descriptor reference; its external host import still receives two i32
values (ptr/len). Explicit string-parameter metadata preserves this adaptation without
storing source-type strings in WASM IR.

`float` is a valid `.ysp` type and maps to `f32` in both internal and external host
signatures. Package versions still match exactly, and there are no implicit numeric
conversions.

## Built-in system

```yenscript
using package system;
from system import *;
fn main() {
    console:print(strings:concat("answer=", convert:intToString(42)));
    console:warning("warning");
    console:error("error message, not a trap");
}
```

### console

| Method | Signature | Implementation |
| --- | --- | --- |
| print | (message: string): void | env.console_print(ptr,len) |
| warning | (message: string): void | env.console_warning(ptr,len) |
| error | (message: string): void | env.console_error(ptr,len) |

These three functions are supplied by the host. Error logging does not abort the program.
`console` is an object in `system`, not a standalone package.

### strings

- `byteLength(value: string): int` - UTF-8 byte length, not codepoint count.
- `concat(left: string,right: string): string` - allocates a new immutable string.
- `equals(left: string,right: string): bool` - bytewise equality; identical to `==`.
- `value.Length` provides the same byte length.

### convert

- `intToString(value: int): string` - signed decimal, including -2147483648.
- `boolToString(value: bool): string` - `"true"` or `"false"`.
- `intToFloat(value: int): float` - `f32.convert_i32_s`; may round for large ints.
- `floatToInt(value: float): int` - `i32.trunc_f32_s`; truncates toward zero and traps
  on NaN or values outside the int32 range.

## Built-in math

```yenscript
using package math;
from math import *;

fn main() {
    var x: float = sqrt(9.0);
    var n: int = clamp(99, 0, 10);
    var p: int = math:pow(2, 5);
}
```

Functions are top-level declarations in the `math` package. `from math import *;`
makes them callable unqualified; `math:name(...)` calls them through the package alias.
Integer functions execute in generated WASM:

- `abs(value)` - absolute value; minimum signed i32 traps.
- `min(a,b)`, `max(a,b)` - signed comparison.
- `clamp(value,low,high)` - traps if low > high.
- `pow(value,exponent)` - integer exponentiation; negative exponent traps;
  overflow wraps as i32, and exponent zero returns 1.

Float functions use core f32 instructions and keep their arguments/result as `float`:

- `sqrt(value)`, `floor(value)`, `ceil(value)`, `trunc(value)`.
- `round(value)` - nearest, ties to even (`f32.nearest`).
- `fabs(value)` - float absolute value.
- `fmin(a,b)`, `fmax(a,b)` - f32 min/max; NaN propagates.
- `fclamp(value,low,high)` - traps if low > high.
- `copysign(magnitude,sign)` - magnitude with the sign bit of `sign`.
- `pi()`, `e()` - f32 approximations.

Transcendental functions (`sin`, `cos`, `log`, `exp`, and float `pow`) are not
provided: WASM has no core opcodes for them and they would require an explicit host
or software implementation.

## Built-in json

The `json` package declares an opaque `Json` handle type and top-level functions for
parsing, serializing, accessors, and construction. `from json import *;` imports the
`Json` type and functions unqualified; `json:parse`, `json:stringify`, and the other
qualified names remain available through the package alias. The implementation is a
portable WASM runtime and adds no host imports.

```yenscript
using package system;
using package json;
from system import *;
from json import *;

fn main() {
    var doc: Json = json:parse("{\"name\":\"Yen\",\"values\":[1,2.5,true,null]}");
    if (doc == null) { return; }
    console:print(doc:Get("name"):AsString());
    var values: Json = doc:Get("values");
    console:print(convert:intToString(values.Length));
    console:print(json:stringify(doc));
}
```

Values and limits:

- `json:parse(text)` returns a `Json` node, or the null handle (`doc == null`) when
  the text is malformed or nested deeper than 128 containers. JSON `null` is a real
  node and is detected with `doc:IsNull()`, not by comparing the handle to `null`.
- Numbers keep their original JSON token text. `json:stringify` emits that text
  unchanged, so parsed numbers round-trip exactly without float formatting;
  `json:newNumber(text)` returns null unless `text` is a valid JSON number token, and
  `json:newInt(value)` builds a decimal token.
- Strings are UTF-8 Yenscript strings. The parser decodes the standard escapes and
  `\uXXXX` including surrogate pairs; the stringifier escapes quotes, backslashes, and
  control bytes (`\u00XX`), and passes all other bytes through. Unescaped control
  characters are rejected by the parser.
- Objects preserve member order; a duplicate key keeps its first position and takes
  the last value. `json:stringify` produces compact JSON (no whitespace).
- DOM allocations are never reclaimed: the backend has no garbage collector, and the
  program's memory limit bounds total JSON allocation.

Accessors and builders:

| API | Behavior |
| --- | --- |
| `doc:Kind()` | 0 null, 1 bool, 2 number, 3 string, 4 array, 5 object; -1 for a null handle |
| `doc:IsNull()`, `IsBool()`, `IsNumber()`, `IsString()`, `IsArray()`, `IsObject()` | type tests |
| `doc.Length` | element/member count for arrays and objects; 0 otherwise |
| `doc:Get(key)` | object member; null handle when missing or not an object |
| `doc:At(index)` | array element; null handle when out of range or not an array |
| `doc:Key(index)` | object key by ordinal; empty string when out of range |
| `doc:AsString()`, `AsBool()`, `AsInt()`, `AsFloat()` | typed value; default/empty on type mismatch |
| `json:newNull()`, `newBool(v)`, `newInt(v)`, `newString(s)`, `newNumber(text)`, `newArray()`, `newObject()` | constructors |
| `json:set(object,key,value)` | replace an existing member or append a new one |
| `json:push(array,value)` | append an element |
| `json:stringify(value)` | compact JSON text; a null handle stringifies as `null` |

Accessors on a null handle return defaults instead of trapping. `AsInt` reads only
the leading integer digits of a number token and ignores any fraction or exponent;
use `AsFloat` for decimal/exponent numbers (it parses into f32, capping enormous
exponents). `set` and `push` ignore a null value handle; create JSON null explicitly
with `json:newNull()`. There is no delete operation, pretty-printer, or arbitrary
precision number support.

## table<T>

A built-in constructor, not an external generic package declaration.

- `values.Length`: element count.
- `values:Get(index: int): T`.
- `values:Set(index: int,value: T): void`.

Accesses are bounds-checked and null-checked. No resize, append, automatic GC,
or keyed-table API is claimed.

## Extending the host

The built-in packages intentionally provide no filesystem, network, process, clock,
or random capability. Declare such APIs in an external `.ysp` and link them in
an embedding application. A package file alone does not implement its functions.
