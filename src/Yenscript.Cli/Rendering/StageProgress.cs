using System.Globalization;

namespace Yenscript.Cli.Rendering;

/// <summary>Writes numbered compilation stages to an optional progress stream.</summary>
public sealed class StageProgress
{
    private readonly TextWriter? writer;
    private readonly int total;
    private int current;

    public StageProgress(TextWriter? writer, int total)
    {
        this.writer = writer;
        this.total = total;
    }

    public void Start(string name)
    {
        if (writer is null)
            return;

        current++;
        writer.WriteLine(string.Create(CultureInfo.InvariantCulture, $"[{current}/{total}] {name}"));
        writer.Flush();
    }
}
