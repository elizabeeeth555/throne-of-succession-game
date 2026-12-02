using System.Reflection;
using ThroneOfSuccession.Core.Combat;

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

    // 戦闘の共通土台に試遊段階のカード（M2の斬撃など）を持ち込まない（Issue #10）。
    // カードの定義はコアの外（テストや段階ごとのデータ）から渡す。
    [Fact]
    public void コアは具体的なカードを静的に持たない()
    {
        var core = typeof(Card).Assembly;
        const BindingFlags flags = BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.DeclaredOnly;

        var cardMembers = core.GetTypes()
            .SelectMany(t => t.GetFields(flags).Select(f => (Owner: t, f.Name, Type: f.FieldType))
                .Concat(t.GetProperties(flags).Select(p => (Owner: t, p.Name, Type: p.PropertyType))))
            .Where(m => m.Type == typeof(Card) || typeof(IEnumerable<Card>).IsAssignableFrom(m.Type))
            .Select(m => $"{m.Owner.FullName}.{m.Name}");

        Assert.Empty(cardMembers);
    }
}
