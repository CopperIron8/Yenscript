namespace Yenscript.Core.Tests

open System
open System.Diagnostics
open System.Text
open System.Text.RegularExpressions
open Xunit
open Yenscript.Core

/// Guards the chunked statement lowering: a long function must stay linear and
/// keep its statements in source order.
module LargeFunctionTests =
    let private statementCount = 20_000

    let private largeSource () =
        let builder = StringBuilder()
        builder.AppendLine("fn main() {") |> ignore
        builder.AppendLine("var x: int = 0;") |> ignore

        for _ in 1..statementCount do
            builder.AppendLine("x = x + 1;") |> ignore

        builder.AppendLine("}") |> ignore
        builder.ToString()

    [<Fact>]
    let ``large function keeps statement markers in source order`` () =
        match WasmCompiler.compile (largeSource ()) with
        | Error diagnostics -> failwithf "%A" diagnostics
        | Ok wat ->
            let markers =
                Regex.Matches(wat, @";; ys:(\d+):(\d+)")
                |> Seq.map (fun matched -> int matched.Groups.[1].Value)
                |> Seq.toList

            Assert.Equal(statementCount + 1, markers.Length)

            Assert.True(
                markers |> List.pairwise |> List.forall (fun (first, second) -> first <= second),
                "source markers are not in source order"
            )

    [<Fact>]
    let ``large function lowering stays linear`` () =
        let source = largeSource ()
        let stopwatch = Stopwatch.StartNew()

        match WasmCompiler.compile source with
        | Error diagnostics -> failwithf "%A" diagnostics
        | Ok _ -> ()

        stopwatch.Stop()

        // The previous O(N^2) accumulation needed roughly 40 s for this input;
        // the ceiling only has to separate linear from quadratic behavior.
        Assert.True(stopwatch.Elapsed < TimeSpan.FromSeconds 20.0, sprintf "lowering took %O" stopwatch.Elapsed)
