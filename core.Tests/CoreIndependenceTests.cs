using System.Reflection;

namespace ThroneOfSuccession.Core.Tests;

public class CoreIndependenceTests
{
    // コアはゲームエンジンから独立させる方針（PROJECT「将来のゲームエンジン移行を見据えた実装方針」）。
    // 誤ってGodotを参照したらここで落とす。仮ルールを消しても残るよう、型ではなくアセンブリ名で読む。
    [Fact]
    public void コアはGodotのアセンブリを参照しない()
    {
        var core = Assembly.Load("ThroneOfSuccession.Core");

        var referenced = core.GetReferencedAssemblies();

        Assert.NotEmpty(referenced);
        Assert.DoesNotContain(referenced, name => name.Name!.StartsWith("Godot", StringComparison.OrdinalIgnoreCase));
    }
}
