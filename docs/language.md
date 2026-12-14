# Yenscript language reference

Yenscript compiles typed source to core WebAssembly through WAT and WABT.
[Packages](packages.md) describes native APIs; [Embedding](embedding.md) describes the ABI.

## Program structure

```yenscript
using package system;
from system import *;

fn twice(value: int): int { return value * 2; }
fn main() {
    var value: int = twice(21);
    console:print(convert:intToString(value));
}
```

Exactly one `fn main()` is required. It takes no arguments and returns void;
`: void` may be explicit or omitted. Executable top-level statements are rejected.
Imports and other function declarations remain at module scope. Functions execute
at runtime, support forward calls and recursion, and have fresh locals per call.
By default only `_start`, `memory`, `alloc`, and `free` are exported; `export fn`
adds named host-visible exports (see below) and other functions stay internal.
A host must invoke `_start` once. There is no implicit WASM start section.

## Lexical rules

Names are case-sensitive. Identifiers start with a letter or `_`, then letters,
digits or `_`. Keywords cannot be variable/function names.
`//` line comments and `/* ... */` block comments are supported.
Statements end with `;`. Function/control-flow blocks end with `}` without `;`.

## Packages and imports

```yenscript
using package system;
using package tools as t;
using package "../packages/host.ysp" as host;
using package "C:/Users/Me/Documents/other.ysp" as other;
from system import *;
from host import *;
```

`using package` adds a package under its declared alias or manifest name.
`from alias import *;` imports unqualified declarations from an already added package.
Use the alias if one is set. Named imports and empty `import ;` are rejected.
Each file is its own compilation unit; imports do not leak between files.
Use quoted paths; parenthesized quoted paths are also accepted.
Paths are resolved by the CLI or embedding host, never by the pure compiler core.

## Types and values

| Type | Representation | Default |
| --- | --- | --- |
| int | signed i32 | 0 |
| float | IEEE-754 f32 | 0.0 |
| bool | i32, canonical 0/1 inside generated code | false |
| string | immutable UTF-8 descriptor reference | empty string |
| void | no value | invalid for locals/parameters/table elements |
| table<T> | mutable descriptor/reference collection | null |
| Native package type | opaque i32 host handle | null (handle 0) |
| Package enum | distinct i32 type; case ordinals from declaration order | first case |

```yenscript
fn main() {
    var n: int = 2;
    var message: string;
    var values: table<int> = {1, 2, 3};
    var nested: table<table<int>> = {{1}, {2, 3}};
}
```

Type annotations are mandatory; `var n = 2;` is invalid. `null` is accepted only
for tables and opaque native types, not int/bool/string/enums. There are no implicit
numeric/string conversions. `1` is an int literal; a decimal point or exponent makes
a float literal (`1.5`, `2e-3`, `-2.5`). Package types must be qualified or
wildcard-imported. Handles of different native types and distinct enum types are not
interchangeable.

## Floats (M1.1)

Source `float` is IEEE-754 f32. `+`, `-`, `*`, `/`, `==`, `!=`, `<`, `>`, `<=`, `>=`
and unary `-` operate homogeneously on floats; `%` is int-only. Float division by
zero yields infinity or NaN instead of trapping, and NaN compares unequal to
everything including itself. Explicit conversions come from the `system` package:
`convert:intToFloat(int)` and `convert:floatToInt(float)`; the latter truncates toward
zero and traps on NaN or values outside the i32 range. There are no implicit numeric
conversions.

## Operators

Precedence, from low to high:

1. `||`
2. `&&`
3. `==`, `!=`
4. `<`, `>`, `<=`, `>=`
5. `+`, `-`
6. `*`, `/`, `%`
7. Unary `!`, `-`
8. Calls and member access

Parentheses group expressions. `&&` and `||` require bool and short-circuit:
`false && (1 / 0 == 0)` does not divide at runtime.
Arithmetic and ordering comparisons operate on int or float with both operands of the
same type; mixing int and float is a type error. Int addition/subtraction/multiplication
wrap as i32; int division by zero and signed division overflow trap. Float operations
are IEEE-754: division by zero yields infinity or NaN, and NaN is unequal to itself.
`%` is int-only. `math:abs(-2147483648)` traps rather than silently lying.
String equality (`==`, `!=`) compares UTF-8 bytes and is implemented (same semantics
as `strings:equals`). String ordering and arithmetic are not implemented, and tables
have no structural equality. Use `strings:concat` for concatenation. Enum/handle
equality compares i32 values with static type checking. Host-produced bool values
must be 0 or 1.

String escapes: `\"`, `\\`, `\n`, `\r`, `\t`. Literal raw newlines are rejected.
UTF-8 length is measured in bytes, not Unicode codepoints.

## Control flow and scopes

```yenscript
fn main() {
    var total: int = 0;
    for (var i: int = 0; i < 5; i++) {
        var doubled: int = i * 2;
        total = total + doubled;
    }
    while (total > 0) { total = total - 1; }
    if (total == 0) { var ready: bool = true; }
    else { var ready: bool = false; }
}
```

Conditions must be bool. Each block introduces a lexical scope: shadowing an outer
variable is allowed, duplicate declarations in the same scope are rejected.
A `for` initializer variable is visible in its condition/body/increment, not after
the loop.

`if` and `else` accept a block or `else if`, which is equivalent to nesting the next
`if` as the only statement of the `else` branch. Loop and branch bodies still use
braces.

`while` and `for` support `break;` and `continue;`. `break` leaves the innermost
loop; `continue` starts the next iteration. In a `for` loop, `continue` still
executes the increment before re-checking the condition. `break` and `continue`
outside a loop are rejected (`E208`). Optional for-header clauses are not
implemented. Infinite loops are possible; the embedding host must set fuel/time
limits.

## Assignment statements

Assignment targets are variables or properties. Simple assignment uses `=`. For
`int` variables and `int` properties, the compound forms `+=`, `-=`, `*=`, `/=`, and
`%=` are supported; the right-hand side must be `int`. Statement-level `i++`/`++i`
and `i--`/`--i` are shorthand for adding or subtracting `1`. `++` and `--` are
statements, not expressions, and cannot appear inside an expression such as `f(i++)`.
A property getter and setter are each called once for a compound assignment.

## Functions

```yenscript
fn factorial(n: int): int {
    if (n <= 1) { return 1; }
    else { return n * factorial(n - 1); }
}
```

Non-void functions must provably return on every path. The analysis recognizes
return statements and both returning branches of an if/else, not general termination
proofs for loops. Void functions finish at the end or at a bare `return;`; non-void
functions accept only `return expr;`, and a bare `return;` there is rejected
(`E113`).
Arguments are passed by value. Strings/tables/native objects pass reference/handle
values, not deep copies. Table mutation is visible to aliases.

### Exported functions

A top-level function may be declared with `export`:

```yenscript
export fn add(left: int, right: int): int {
    return left + right;
}
```

`export fn` is an ordinary function for Yenscript code; it is additionally visible to
the host as a WASM export named after the function. `main` stays required and is still
invoked through `_start`; exporting `main` only adds a second, direct export. Export
names share the module namespace with the generated ABI entries, so `_start`, `memory`,
`alloc`, and `free` are rejected (`E207`).

Exported signatures use the same representation as internal calls: every parameter and
result is a single i32. Strings are descriptor pointers, tables/native values are
references/handles, enums are ordinals, and bool must be 0 or 1. A host calling an
exported function must supply valid values. `void` parameters are rejected at compile
time; a `void` result is allowed.

## Tables

```yenscript
fn main() {
    var data: table<int> = {1, 2, 3};
    data:Set(1, 42);
    var second: int = data:Get(1);
    var count: int = data.Length;
}
```

Table literals use braces. Entries must be compatible with the element type.
Empty literals need an expected type. Trailing commas, keyed tables and `[]`
index syntax are not supported. `Get`/`Set` use zero-based indices; negative or
out-of-range indices trap. Reading Length/Get/Set on null traps.
Nested tables store references and may be passed/returned from functions.
Memory is not garbage-collected; see allocation ownership in [ABI](embedding.md).

## Native APIs

- `host:Function(args)`: package function.
- `console:print(text)`: imported package object method.
- `object:Method(args)`: method on an opaque host handle.
- `object.Property`: property getter; assignment calls a declared setter.
- `host.Type.Static` / `Type.Static`: static host getter.
- `host.Enum.Case` / `Enum.Case`: enum constant.

Native functions/methods are declarations, not dynamic code loading. The host must
link their imports and validate opaque handles. See [package reference](packages.md).

## Diagnostics

| Code | Meaning |
| --- | --- |
| E020 | Source syntax |
| E100-E114 | Unknown/ambiguous names, type mismatches, call/assignment/return errors |
| E200 | Executable code outside a function |
| E201-E203 | Missing/duplicate main or invalid entry signature |
| E204 | Unsupported expression/statement |
| E205 | Filesystem, WABT or binary metadata error |
| E206 | Compilation resource limit (source size, nesting depth) |
| E207 | Invalid or reserved export declaration |
| E208 | `break`/`continue` outside a loop |
| E210-E212 | Package syntax, duplicate declaration, dependency/conflict error |

Positions are one-based. Metadata currently maps runtime instructions to statement
starts; it is not an expression-level debugger. A trap in an internal runtime helper
may have no direct map; use the closest mapped caller frame.

Independent errors are reported together: body errors from different functions,
invalid signatures, invalid host declarations, duplicate variables within a block,
and package manifest errors are all accumulated. Lowering stops at the first error
inside a single function body, and code generation does not start while any
diagnostic is present.

## Deliberate limits

No classes, user-defined generics, named imports, string interpolation,
exception syntax, WASI, direct pointer operations, or async functions.
No filesystem/network access is provided by the built-in system package.

Nesting is limited to 256 levels in the parser and in lowering. Deeply nested
parentheses, blocks, call arguments, table literals, and `table<...>` types are
rejected with `E020`; an expression tree that is deep without being syntactically
nested (for example a chain of hundreds of `+` operators) is rejected with `E206`.
A source file may not exceed 4 MiB, and package text may not exceed 16 MiB in
total (`E206`). These bounds exist because unbounded recursion exhausts the
process stack instead of producing a diagnostic, and a stack overflow cannot be
caught by the embedding host.
