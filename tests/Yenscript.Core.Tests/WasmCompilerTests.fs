namespace Yenscript.Core.Tests

open Xunit
open Yenscript.Core

module WasmCompilerTests =
    [<Theory>]
    [<InlineData("export fn add(left: int, right: int): int { return left + right; } fn main() {}")>]
    [<InlineData("export fn ping() {} fn main() {}")>]
    let ``export fn emits a host-visible module export`` source =
        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("(export \"_start\"", wat)
            Assert.Contains("(export \"", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("export fn _start() {} fn main() {}", "E207")>]
    [<InlineData("export fn alloc() {} fn main() {}", "E207")>]
    [<InlineData("export fn free() {} fn main() {}", "E207")>]
    [<InlineData("export fn memory() {} fn main() {}", "E207")>]
    let ``reserved export names are rejected`` source code =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Fact>]
    let ``compileWithPackagesProgress reports frontend stages in order`` () =
        let stages = ResizeArray<string>()

        let result =
            WasmCompiler.compileWithPackagesProgress Map.empty "fn main() {}" stages.Add

        match result with
        | Ok _ -> Assert.Equal<string list>([ "parse"; "resolve"; "lower"; "emit" ], List.ofSeq stages)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``exporting main is allowed and keeps the start export`` () =
        match WasmCompiler.compile "export fn main() {}" with
        | Ok wat ->
            Assert.Contains("(export \"main\"", wat)
            Assert.Contains("(export \"_start\"", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``string equality lowers to bytewise comparison`` () =
        let source =
            "fn main() { var a: string = \"x\"; var b: bool = a == \"x\"; var c: bool = a != \"y\"; }"

        match WasmCompiler.compile source with
        | Ok wat -> Assert.Contains("call $builtin_string_equal", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var b: bool = \"a\" < \"b\"; }")>]
    [<InlineData("fn main() { var b: bool = \"a\" + \"b\"; }")>]
    [<InlineData("fn main() { var b: bool = \"a\" * \"b\"; }")>]
    let ``string ordering and arithmetic are rejected`` source =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal("E105", d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("using package system; from system import *; fn main() { var s: string = CONVERT:INTTOSTRING(5); }")>]
    [<InlineData("using package system; from system import *; fn main() { var s: string = convert:IntToString(5); console:PRINT(s); }")>]
    [<InlineData("using package math; from math import *; fn main() { var n: int = math:FACTORIAL(5); var p: int = math:PoW(2, 3); var r: float = math:SQRT(9.0); }")>]
    [<InlineData("using package json; from json import *; fn main() { var doc: JSON = json:PARSE(\"null\"); var ok: bool = doc:ISNULL(); var s: string = json:STRINGIFY(doc); }")>]
    [<InlineData("using package json; from json import *; fn main() { var doc: Json = json:NewObject(); var n: int = doc.LENGTH; var s: string = json:Stringify(doc); }")>]
    [<InlineData("fn main() { var a: table<int> = {1,2,3}; var x: int = a:GET(0); a:set(1,4); var n: int = a.length; var s: string = \"abc\"; var l: int = s.length; }")>]
    let ``built-in package functions and members are case-insensitive`` source =
        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``user-defined functions remain case-sensitive`` () =
        match WasmCompiler.compile "fn helper(): int { return 1; } fn main() { var x: int = Helper(); }" with
        | Error [ d ] -> Assert.Equal("E100", d.Code)
        | other -> failwithf "%A" other

    [<Fact>]
    let ``distinct user function casing is preserved`` () =
        match
            WasmCompiler.compile
                "fn helper(): int { return 1; } fn Helper(): int { return 2; } fn main() { var a: int = helper(); var b: int = Helper(); }"
        with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``strings equals is available from the system package`` () =
        let source =
            "using package system; from system import *; fn main() { var b: bool = strings:equals(\"a\", \"a\"); }"

        match WasmCompiler.compile source with
        | Ok wat -> Assert.Contains("call $builtin_string_equal", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() {}")>]
    [<InlineData("fn main(): void {}")>]
    let ``main generates explicit start export`` source =
        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("(export \"_start\")", wat)
            Assert.DoesNotContain("(start ", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("using package system; from system import *; fn main() { console:print(\"hello\"); }")>]
    [<InlineData("using package system as s; fn main() { s.console:warning(\"hello\"); }")>]
    let ``system console is an object not a package`` source =
        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("(import ", wat)
            Assert.Contains("(data ", wat)
        | Error diagnostics -> failwithf "%A" diagnostics

    [<Fact>]
    let ``arithmetic precedence and control flow lower to WASM IR`` () =
        let source =
            "using package system; from system import *; fn main() { var x: int = 1 + 2 * 3; var ok: bool = x == 7; if (ok) { console:print(\"yes\"); } else { console:error(\"bad\"); } while (x > 0) { x = x - 1; } }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("i32.mul", wat)
            Assert.Contains("i32.add", wat)
            Assert.Contains("br_if 1", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``integer arithmetic uses checked overflow helpers`` () =
        let source =
            "fn main() { var x: int = 1 + 2 * 3; var y: int = x - 1; var z: int = -y; x += 2; x++; }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("call $checked_add", wat)
            Assert.Contains("call $checked_sub", wat)
            Assert.Contains("call $checked_mul", wat)
            Assert.Contains("(func $overflow", wat)
            Assert.Contains("(func $checked_add", wat)
            Assert.Contains("i32.div_s", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``float arithmetic keeps floating-point opcodes`` () =
        match WasmCompiler.compile "fn main() { var x: float = 1.0 + 2.0 * 3.0; }" with
        | Ok wat ->
            Assert.Contains("f32.add", wat)
            Assert.Contains("f32.mul", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``math factorial uses checked integer multiplication`` () =
        let source =
            "using package math; from math import *; fn main() { var n: int = factorial(5); }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("call $checked_mul", wat)
            Assert.Contains("call $overflow", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``cyrillic variable names are rejected`` () =
        match WasmCompiler.compile "fn main() { var n\u0438: int = 1; }" with
        | Error [ diagnostic ] ->
            Assert.Equal("E213", diagnostic.Code)
            Assert.Contains("Cyrillic", diagnostic.Message)
        | other -> failwithf "%A" other

    [<Fact>]
    let ``cyrillic parameter names are rejected`` () =
        match WasmCompiler.compile "fn f(n\u0438: int): int { return n\u0438; } fn main() { var x: int = f(1); }" with
        | Error [ diagnostic ] ->
            Assert.Equal("E213", diagnostic.Code)
            Assert.Contains("Cyrillic", diagnostic.Message)
        | other -> failwithf "%A" other

    [<Fact>]
    let ``cyrillic text and comments remain allowed`` () =
        let source = "// привет\nfn main() { var s: string = \"привет\"; }"

        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var x: int = 1; if (true) { var x: bool = false; } x = 2; }")>]
    [<InlineData("fn main() { for (var i: int = 0; i < 3; i = i + 1) { var j: int = i; } }")>]
    [<InlineData("fn main() { var b: bool = false && (1 / 0 == 0); var c: bool = true || (1 / 0 == 0); }")>]
    [<InlineData("fn main() { var x: int = 3; var y: int = -x * 2; var z: int = -(x + 2); }")>]
    [<InlineData("fn main() { var x: int = -2147483648; }")>]
    let ``scopes for loops and short circuit compile`` source =
        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn identity(s: string): string { return s; } fn main() { var s: string = identity(\"hello\"); }")>]
    [<InlineData("fn main() { var a: table<int> = {1,2,3}; var n: int = a.Length; }")>]
    [<InlineData("fn main() { var a: table<table<int>> = {{1},{2,3}}; }")>]
    [<InlineData("fn main() { var a: table<int> = {}; var s: string; }")>]
    [<InlineData("fn accept(a: table<int>) {} fn main() { accept({}); var a: table<int> = {1}; a = {}; a = null; }")>]
    [<InlineData("fn main() { var a: table<table<int>> = {{},{}}; }")>]
    [<InlineData("fn main() { var a: table<table<int>> = {{},{1}}; var b: table<int> = a:Get(1); b:Set(0,2); }")>]
    let ``string and table values use linear memory`` source =
        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("(export \"alloc\")", wat)
            Assert.Contains("(export \"free\")", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var a: table<int> = {1,true}; }", "E107")>]
    [<InlineData("fn main() { var s: string = 1; }", "E105")>]
    [<InlineData("fn main() { var a: table<void>; }", "E104")>]
    [<InlineData("fn main() { var a: int = null; }", "E105")>]
    [<InlineData("fn main() { var a: string = null; }", "E105")>]
    [<InlineData("fn main() { var a: table<int> = {1}; a:Set(0,true); }", "E105")>]
    [<InlineData("fn main() { var a: table<int> = {1}; var x: int = a:Get(false); }", "E105")>]
    let ``memory value type errors are diagnosed`` source code =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn sum(a: int, b: int): int { return a + b; } fn main() { var x: int = sum(2,3); }")>]
    [<InlineData("fn main() { var x: int = fact(5); } fn fact(n: int): int { if (n <= 1) { return 1; } else { return n * fact(n - 1); } }")>]
    [<InlineData("fn helper() {} fn main() { helper(); }")>]
    let ``runtime functions parameters forward calls and recursion compile`` source =
        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn f(): int { if (true) { return 1; } } fn main() {}", "E114")>]
    [<InlineData("fn f(): int { return true; } fn main() {}", "E105")>]
    [<InlineData("fn f(x: int) {} fn main() { f(); }", "E110")>]
    [<InlineData("fn f(x: int) {} fn main() { f(true); }", "E105")>]
    [<InlineData("fn f(x: int,x: int) {} fn main() {}", "E112")>]
    [<InlineData("fn f() { return 1; } fn main() {}", "E113")>]
    [<InlineData("fn main() { if (true) { var x: int = 1; } x = 2; }", "E100")>]
    [<InlineData("fn main() { for (var i: int = 0; i < 2; i = i + 1) {} i = 0; }", "E100")>]
    [<InlineData("fn main() { var x: int; var x: bool; }", "E112")>]
    [<InlineData("fn main() { if (true) { var x: int; var x: int; } }", "E112")>]
    [<InlineData("fn main() { var b: bool = true && 1; }", "E105")>]
    [<InlineData("fn main() { for (var i: int = 0; 1; i = i + 1) {} }", "E105")>]
    [<InlineData("fn main() { if (1) {} }", "E105")>]
    [<InlineData("fn main() { while (1) {} }", "E105")>]
    [<InlineData("fn main() { var x: int = true + 1; }", "E105")>]
    [<InlineData("using package console; fn main() {}", "E101")>]
    [<InlineData("from system import *; fn main() {}", "E101")>]
    [<InlineData("fn main() { console:print(\"hello\"); }", "E100")>]
    [<InlineData("", "E201")>]
    [<InlineData("var x: int = 1;", "E200")>]
    [<InlineData("fn main(x: int) {}", "E203")>]
    [<InlineData("fn main(): int { return 1; }", "E203")>]
    [<InlineData("fn main() {} fn main() {}", "E202")>]
    [<InlineData("fn main() { var x: int = true; }", "E105")>]
    let ``unsupported programs are never silently discarded`` source code =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn main() { var i: int = 0; while (i < 3) { i++; if (i == 1) { continue; } if (i == 2) { break; } } }")>]
    [<InlineData("fn main() { for (var i: int = 0; i < 3; i++) { if (i == 1) { continue; } if (i == 2) { break; } } }")>]
    [<InlineData("fn main() { var x: int = 1; if (x == 1) { x = 2; } else if (x == 2) { x = 3; } else { x = 4; } }")>]
    [<InlineData("fn main() { var x: int = 1; x += 2; x -= 1; x *= 3; x /= 2; x %= 2; x++; ++x; x--; --x; }")>]
    [<InlineData("fn f() { return; } fn main() { f(); }")>]
    let ``M1.3 control flow lowers`` source =
        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``break and continue use the enclosing loop depths`` () =
        let source =
            "fn main() { for (var i: int = 0; i < 3; i++) { if (i == 1) { continue; } if (i == 2) { break; } } }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("    br 3", wat)
            Assert.Contains("    br 1", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { break; }")>]
    [<InlineData("fn main() { continue; }")>]
    [<InlineData("fn main() { if (true) { break; } }")>]
    let ``break and continue require an enclosing loop`` source =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal("E208", d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn f(): int { return; } fn main() {}", "E113")>]
    [<InlineData("fn f() { return 1; } fn main() {}", "E113")>]
    [<InlineData("fn main() { var s: string; s += \"x\"; }", "E105")>]
    [<InlineData("fn main() { var b: bool = true; b++; }", "E105")>]
    let ``return and compound assignment types are checked`` source code =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Fact>]
    let ``float arithmetic lowers to f32 instructions`` () =
        let source =
            "fn main() { var x: float = 1.5; var y: float = x * 2.0 + 1.0; var less: bool = y < 4.0; var neg: float = -y; }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("f32.mul", wat)
            Assert.Contains("f32.add", wat)
            Assert.Contains("f32.lt", wat)
            Assert.Contains("f32.neg", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``float functions and table<float> use f32 machine types`` () =
        let source =
            "fn twice(value: float): float { return value * 2.0; } fn main() { var x: float = twice(1.25); var values: table<float> = {x, 2.0}; values:Set(1, 3.5); }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("(param f32)", wat)
            Assert.Contains("(result f32)", wat)
            Assert.Contains("f32.store offset=8", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``float conversions compile through the system package`` () =
        let source =
            "using package system; from system import *; fn main() { var i: int = convert:floatToInt(1.75); var f: float = convert:intToFloat(i); }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("f32.convert_i32_s", wat)
            Assert.Contains("i32.trunc_f32_s", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var x: float = 1 + 2.0; }", "E105")>]
    [<InlineData("fn main() { var x: int = 1.5; }", "E105")>]
    [<InlineData("fn main() { var x: float = 1.0 % 2.0; }", "E105")>]
    [<InlineData("fn main() { var x: float = -true; }", "E105")>]
    [<InlineData("fn main() { var x: float = null; }", "E105")>]
    let ``float type errors are diagnosed`` source code =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn main() { var n: int = convert:stringToInt(\"123\"); }")>]
    [<InlineData("fn main() { var f: float = convert:stringToFloat(\"1.5\"); }")>]
    [<InlineData("fn main() { var b: bool = convert:stringToBool(\"true\"); }")>]
    [<InlineData("fn main() { var s: string = convert:floatToString(1.5); }")>]
    let ``string and float conversions compile through the system package`` source =
        match WasmCompiler.compile ("using package system; from system import *; " + source) with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``string and float conversions call the portable runtime`` () =
        let source =
            "using package system; from system import *; fn main() { var n: int = convert:stringToInt(\"1\"); var f: float = convert:stringToFloat(\"1.0\"); var b: bool = convert:stringToBool(\"true\"); var s: string = convert:floatToString(f); }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("call $builtin_string_to_int", wat)
            Assert.Contains("call $builtin_string_to_float", wat)
            Assert.Contains("call $builtin_string_to_bool", wat)
            Assert.Contains("call $builtin_float_to_string", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``string and float conversion names are case-insensitive`` () =
        let source =
            "using package system; from system import *; fn main() { var n: int = CONVERT:STRINGTOINT(\"1\"); var f: float = Convert:StringToFloat(\"1.0\"); var b: bool = convert:STRINGTOBOOL(\"true\"); var s: string = CONVERT:FloatToString(f); }"

        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var n: int = convert:stringToInt(5); }", "E105")>]
    [<InlineData("fn main() { var f: float = convert:stringToFloat(1.5); }", "E105")>]
    [<InlineData("fn main() { var b: bool = convert:stringToBool(true); }", "E105")>]
    [<InlineData("fn main() { var s: string = convert:floatToString(1); }", "E105")>]
    [<InlineData("fn main() { var n: int = convert:stringToBool(\"true\"); }", "E105")>]
    let ``string and float conversion types are checked`` source code =
        match WasmCompiler.compile ("using package system; from system import *; " + source) with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn main() { var x: float = random(); }")>]
    [<InlineData("fn main() { var n: int = randomInt(1, 6); }")>]
    [<InlineData("fn main() { seedRandom(42); }")>]
    let ``math random functions compile`` source =
        match WasmCompiler.compile ("using package math; from math import *; " + source) with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``math random calls the portable runtime`` () =
        let source =
            "using package math; from math import *; fn main() { seedRandom(1); var x: float = random(); var n: int = randomInt(0, 10); }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("call $builtin_seed_random", wat)
            Assert.Contains("call $builtin_random", wat)
            Assert.Contains("call $builtin_random_int", wat)
            Assert.Contains("(global $rng_state (mut i64)", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``math random names are case-insensitive`` () =
        let source =
            "using package math; from math import *; fn main() { math:SEEDRANDOM(1); var x: float = Random(); var n: int = math:RandomInt(0, 10); }"

        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var x: int = random(); }", "E105")>]
    [<InlineData("fn main() { var n: int = randomInt(1.0, 6); }", "E105")>]
    [<InlineData("fn main() { seedRandom(\"x\"); }", "E105")>]
    [<InlineData("fn main() { var n: int = randomInt(1); }", "E110")>]
    [<InlineData("fn main() { var x: float = random(1); }", "E110")>]
    let ``math random types and arity are checked`` source code =
        match WasmCompiler.compile ("using package math; from math import *; " + source) with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Fact>]
    let ``fixedRandomInt compiles and calls the fixed-stream runtime`` () =
        let source =
            "using package math; from math import *; fn main() { var n: int = fixedRandomInt(0, 10); var m: int = FIXEDRANDOMINT(-5, 5); }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("call $builtin_fixed_random_int", wat)
            Assert.Contains("(global $fixed_rng_state (mut i64)", wat)
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``start seeds the random generator from host entropy`` () =
        let withMath =
            WasmCompiler.compile "using package math; from math import *; fn main() { var x: float = random(); }"

        let withoutMath = WasmCompiler.compile "fn main() { var x: int = 1; }"

        match withMath, withoutMath with
        | Ok watMath, Ok watPlain ->
            Assert.Contains("(func (export \"_start\") call $host", watMath)
            Assert.Contains("call $builtin_seed_random call $f", watMath)
            Assert.Contains("(func (export \"_start\") call $host", watPlain)
            Assert.Contains("call $builtin_seed_random call $f", watPlain)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn main() { var n: int = fixedRandomInt(1.0, 6); }", "E105")>]
    [<InlineData("fn main() { var n: int = fixedRandomInt(1); }", "E110")>]
    [<InlineData("fn main() { var n: float = fixedRandomInt(1, 6); }", "E105")>]
    let ``fixedRandomInt types and arity are checked`` source code =
        match WasmCompiler.compile ("using package math; from math import *; " + source) with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn main() { var text: string = \"x\"; var s: string = $\"Это {text}\"; }")>]
    [<InlineData("fn main() { var n: int = 20; var s: string = $\"Мне {n} лет\"; }")>]
    [<InlineData("fn main() { var s: string = $\"{true} {1.5} {1 + 2}\"; }")>]
    [<InlineData("fn main() { var s: string = $\"\"; }")>]
    [<InlineData("fn main() { var s: string = $\"no holes\"; }")>]
    [<InlineData("fn main() { var s: string = $\"{{escaped}}\"; }")>]
    [<InlineData("fn main() { var n: int = 1; var s: string = $\"nested {$\"inner {n}\"} outer\"; }")>]
    [<InlineData("fn main() { var s: string = $\"no imports {5}\"; }")>]
    let ``string interpolation compiles`` source =
        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``string interpolation lowers to concat and convert calls`` () =
        let source =
            "fn main() { var n: int = 1; var b: bool = true; var f: float = 1.5; var t: string = \"x\"; var s: string = $\"{t}{n}{b}{f}\"; }"

        match WasmCompiler.compile source with
        | Ok wat ->
            Assert.Contains("call $builtin_concat", wat)
            Assert.Contains("call $builtin_int_to_string", wat)
            Assert.Contains("call $builtin_bool_to_string", wat)
            Assert.Contains("call $builtin_float_to_string", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var s: string = $\"{null}\"; }", "E105")>]
    [<InlineData("fn main() { var t: table<int> = {1}; var s: string = $\"{t}\"; }", "E105")>]
    [<InlineData("fn main() { var s: string = $\"unterminated", "E020")>]
    [<InlineData("fn main() { var s: string = $\"bad } brace\"; }", "E020")>]
    [<InlineData("fn main() { var s: string = $\"empty {} hole\"; }", "E020")>]
    let ``string interpolation errors are diagnosed`` source code =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn main() { var x: int = if (true) 1 else 2; }")>]
    [<InlineData("fn main() { var s: string = if (false) \"a\" else \"b\"; }")>]
    [<InlineData("fn main() { var x: int = if (true) 1 else if (false) 2 else 3; }")>]
    [<InlineData("fn main() { var f: float = if (true) 1.5 else 2.5; }")>]
    [<InlineData("fn main() { var b: bool = if (true) true else false; }")>]
    [<InlineData("fn main() { var x: int = 1; var y: int = if (x > 0) x * 2 else 0; }")>]
    [<InlineData("fn main() { var s: string = if (true) $\"v={1}\" else \"no\"; }")>]
    [<InlineData("fn f(): int { return if (true) 1 else 2; } fn main() {}")>]
    [<InlineData("fn main() { var t: table<int> = if (true) null else {1}; }")>]
    let ``if expressions compile`` source =
        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``if expressions lower to a typed if value`` () =
        match WasmCompiler.compile "fn main() { var x: int = if (true) 1 else 2; }" with
        | Ok wat -> Assert.Contains("if (result i32)", wat)
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var x: int = if (true) 1; }", "E020")>]
    [<InlineData("fn main() { var x: int = if (1) 1 else 2; }", "E105")>]
    [<InlineData("fn main() { var x: int = if (true) 1 else \"s\"; }", "E107")>]
    [<InlineData("fn main() { var s: string = if (true) null else \"x\"; }", "E107")>]
    let ``if expression errors are diagnosed`` source code =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other

    [<Theory>]
    [<InlineData("fn main() { var x: int = switch (1) { 1 => 10, else => 20 }; }")>]
    [<InlineData("fn main() { var x: int = switch (1) { 1, 2 => 10, else => 20 }; }")>]
    [<InlineData("fn main() { var x: int = switch (-5) { -5 => 50, else => 0 }; }")>]
    [<InlineData("fn main() { var s: string = switch (\"a\") { \"a\" => \"x\", else => \"y\" }; }")>]
    [<InlineData("fn main() { var s: string = switch (true) { true => \"y\", false => \"n\" }; }")>]
    [<InlineData("fn main() { switch (1) { 1 => { var x: int = 1; } else => { var y: int = 2; } } }")>]
    [<InlineData("fn main() { switch (1) { 1 => { var x: int = 1; } 2 => { var y: int = 2; } else => {} } }")>]
    [<InlineData("fn main() { var x: int = switch (1) { 1 => switch (2) { 2 => 5, else => 6 }, else => 7 }; }")>]
    [<InlineData("fn main() { var x: int = switch (1) { else => 20 }; }")>]
    [<InlineData("fn main() { var x: int = switch (1) { 1 => 10, else => 20, }; }")>]
    let ``switch forms compile`` source =
        match WasmCompiler.compile source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Fact>]
    let ``enum switch can be exhaustive without else`` () =
        let package = "package p; version \"1\"; native enum Color { Red; Green; Blue; }"

        let source =
            "using package p; from p import *; fn main() { var c: Color = Color.Red; var n: int = switch (c) { Color.Red => 1, Color.Green => 2, Color.Blue => 3 }; }"

        match WasmCompiler.compileWithPackages (Map.ofList [ "p", package ]) source with
        | Ok _ -> ()
        | Error errors -> failwithf "%A" errors

    [<Theory>]
    [<InlineData("fn main() { var x: int = switch (1) { 1 => 10 }; }", "E214")>]
    [<InlineData("fn main() { var x: int = switch (1) { 1 => 10, 1 => 20, else => 0 }; }", "E215")>]
    [<InlineData("fn main() { var x: int = switch (1) { 1 => 10, 1 + 1 => 20, else => 0 }; }", "E216")>]
    [<InlineData("fn main() { var x: int = switch (1) { \"s\" => 10, else => 0 }; }", "E105")>]
    [<InlineData("fn main() { var x: int = switch (1) { 1 => \"s\", else => 0 }; }", "E107")>]
    [<InlineData("fn main() { var x: int = switch (1.5) { 1.5 => 1, else => 0 }; }", "E105")>]
    [<InlineData("fn main() { var x: int = switch (1) { else => 0, 1 => 10 }; }", "E020")>]
    let ``switch errors are diagnosed`` source code =
        match WasmCompiler.compile source with
        | Error [ d ] -> Assert.Equal(code, d.Code)
        | other -> failwithf "%A" other
