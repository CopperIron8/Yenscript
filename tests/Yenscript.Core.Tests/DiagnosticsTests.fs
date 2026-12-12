namespace Yenscript.Core.Tests

open Xunit
open Yenscript.Core

/// Pins diagnostic text, not only codes: type formatting is part of the
/// compiler's observable behaviour and must not drift silently.
module DiagnosticsTests =
    let private objectsPackage =
        """package objects;
version "1.0.0";
native enum Mode { First; Second; }
native type Counter {
    property Value: int @get "host" "counter_get" @set "host" "counter_set";
    method Add(amount: int): int @host "host" "counter_add";
}
native function create(): Counter @host "host" "counter_create";
"""

    let private packages = Map.ofList [ "objects.ysp", objectsPackage ]

    let private expectDiagnostic (packageSources: Map<string, string>) source code message =
        match WasmCompiler.compileWithPackages packageSources source with
        | Error [ diagnostic ] ->
            Assert.Equal(code, diagnostic.Code)
            Assert.Equal(message, diagnostic.Message)
        | Error diagnostics -> failwithf "Expected one %s diagnostic, got %A" code diagnostics
        | Ok _ -> failwith "Expected compilation to fail"

    [<Theory>]
    [<InlineData("fn main() { var x: int = true; }", "E105", "Expected int, got bool")>]
    [<InlineData("fn main() { var s: string = null; }", "E105", "Expected string, got null")>]
    [<InlineData("fn main() { var x: int = -(true); }", "E105", "Expected int, got bool")>]
    [<InlineData("fn f(x: int) {} fn main() { f(true); }", "E105", "Expected int, got bool")>]
    [<InlineData("fn main() { var a: table<int> = {1,true}; }", "E107", "Table elements must have compatible types")>]
    [<InlineData("fn main() { var a: table<void>; }", "E104", "table<void> is invalid")>]
    [<InlineData("fn main() { var a: table<int> = {1}; a:Set(0,true); }",
                 "E105",
                 "Use table:Get(int) or table:Set(int, element)")>]
    let ``primitive and table diagnostics keep their exact text`` source code message =
        expectDiagnostic Map.empty source code message

    [<Fact>]
    let ``native type names are fully qualified in diagnostics`` () =
        let source =
            "using package \"objects.ysp\" as o; from o import *; fn main() { var c: Counter = 1; }"

        expectDiagnostic packages source "E105" "Expected native:objects.Counter, got int"

    [<Fact>]
    let ``enum type names are fully qualified in diagnostics`` () =
        let source =
            "using package \"objects.ysp\" as o; from o import *; fn main() { var m: Mode = 1; }"

        expectDiagnostic packages source "E105" "Expected enum:objects.Mode, got int"

    [<Fact>]
    let ``nesting diagnostics keep their exact text`` () =
        let source =
            "fn main() { var x: int = "
            + String.replicate 300 "("
            + "1"
            + String.replicate 300 ")"
            + "; }"

        expectDiagnostic Map.empty source "E020" "Nesting depth exceeds the supported limit of 256"
