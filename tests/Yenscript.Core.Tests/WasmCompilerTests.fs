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
