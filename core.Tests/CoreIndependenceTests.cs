using System.Reflection;

namespace ThroneOfSuccession.Core.Tests;

public class CoreIndependenceTests
{
    // コアはゲームエンジンから独立させる方針（PROJECT「Godot＋C#版の実装方針」）。
    // 誤ってGodotを参照したらここで落とす。特定の型に左右されないよう、型ではなくアセンブリ名で読む。
    // 戦闘の共通土台が具体的なカードを知らないこと（参照は content → core の一方向）は、プロジェクトの参照関係でコンパイラが守る。
    [Fact]
    public void コアはGodotのアセンブリを参照しない()
    {
        var core = Assembly.Load("ThroneOfSuccession.Core");

        var referenced = core.GetReferencedAssemblies();

        Assert.NotEmpty(referenced);
        Assert.DoesNotContain(referenced, name => name.Name!.StartsWith("Godot", StringComparison.OrdinalIgnoreCase));
    }
}
