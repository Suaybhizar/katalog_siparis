using System.Runtime.CompilerServices;
using System.Text.RegularExpressions;

namespace KatalogSiparis.UnitTests;

/// <summary>Kaynak kodda kalıcı güvenlik kuralları (CLAUDE.md §8).</summary>
public sealed partial class SourceRulesTests
{
    /// <summary>SQL enjeksiyonunun yolu kapalı kalsın: sorgular yalnızca EF Core LINQ ile yazılır.</summary>
    [Fact]
    public void Source_has_no_raw_sql()
    {
        var files = SourceFiles().Where(f => !f.Contains($"{Path.DirectorySeparatorChar}Migrations{Path.DirectorySeparatorChar}")).ToList();
        files.Should().HaveCountGreaterThan(100, "kaynak klasörü bulunmalı");

        files.Where(f => RawSql().IsMatch(File.ReadAllText(f))).Should().BeEmpty();
    }

    /// <summary>Migration'daki SQL sabit metindir; değer birleştirilmez.</summary>
    [Fact]
    public void Migrations_do_not_build_sql_from_values() =>
        SourceFiles().Where(f => InterpolatedMigrationSql().IsMatch(File.ReadAllText(f))).Should().BeEmpty();

    private static IEnumerable<string> SourceFiles([CallerFilePath] string here = "")
    {
        var src = Path.GetFullPath(Path.Combine(Path.GetDirectoryName(here)!, "..", "..", "src"));
        return Directory.EnumerateFiles(src, "*.cs", SearchOption.AllDirectories)
            .Where(f => !f.Contains($"{Path.DirectorySeparatorChar}obj{Path.DirectorySeparatorChar}"));
    }

    [GeneratedRegex(@"\b(FromSql\w*|ExecuteSql\w*|SqlQuery\w*|SqlCommand|CreateCommand|CommandText|CreateDbCommand)\b")]
    private static partial Regex RawSql();

    [GeneratedRegex(@"\.Sql\(\s*(\$|@\$|\$@|[^""@\s])")]
    private static partial Regex InterpolatedMigrationSql();
}
