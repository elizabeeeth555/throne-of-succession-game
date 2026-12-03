using System.Reflection;

namespace ThroneOfSuccession.Core.Tests;

public class CoreIndependenceTests
{
    // ルール（core）とゲームの中身（content）はゲームエンジンから独立させる方針（PROJECT「Godot＋C#版の実装方針」）。
    // 誤ってGodotを参照したらここで落とす。特定の型に左右されないよう、型ではなくアセンブリ名で読む。
    // 戦闘の共通土台が具体的なカードを知らないこと（参照は content → core の一方向）は、プロジェクトの参照関係でコンパイラが守る。
    [Theory]
    [InlineData("ThroneOfSuccession.Core")]
    [InlineData("ThroneOfSuccession.Content")]
    public void コアとコンテンツはGodotのアセンブリを参照しない(string assemblyName)
    {
        var assembly = Assembly.Load(assemblyName);

        var referenced = assembly.GetReferencedAssemblies();

        Assert.NotEmpty(referenced);
        Assert.DoesNotContain(referenced, name => name.Name!.StartsWith("Godot", StringComparison.OrdinalIgnoreCase));
    }
}
