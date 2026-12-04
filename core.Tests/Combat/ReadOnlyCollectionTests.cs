using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 公開コレクションは、キャストしても外部から書き換えられない（Issue #10 の修正承認 1）。
public class ReadOnlyCollectionTests
{
    [Fact]
    public void 使えるマナとプールはキャストしても書き換えられない()
    {
        var battle = Create();
        // 英雄が1個保存して手番を終えると、英雄のプールと敵の使えるマナの両方に中身がある。
        battle.EndTurn([battle.Hero.AvailableMana[0].Id]);

        AssertCannotModify(battle.Enemy.AvailableMana);
        AssertCannotModify(battle.Hero.Pool);
    }

    [Fact]
    public void 補充用構成はキャストしても書き換えられない()
    {
        var battle = Create();

        AssertCannotModify(battle.Hero.Bag.RefillComposition);
        Assert.Equal(StandardBag, battle.Hero.Bag.RefillComposition);
    }

    [Fact]
    public void 印字コストと手札はキャストしても書き換えられない()
    {
        var battle = Create();

        AssertCannotModify(Red2Damage14.Cost);
        AssertCannotModify(battle.Hero.Playables);
        Assert.Equal([CostSlot.Red, CostSlot.Red], Red2Damage14.Cost);
        Assert.Equal(TestCards.Hand(), battle.Hero.Playables);
    }

    /// <summary>可変のコレクション型へキャストできず、IList としての変更操作もすべて拒否され、中身が変わらないこと。</summary>
    private static void AssertCannotModify<T>(IReadOnlyList<T> collection)
    {
        Assert.NotEmpty(collection);
        var before = collection.ToArray();

        Assert.False(collection is T[]);
        Assert.False(collection is List<T>);

        var list = Assert.IsAssignableFrom<IList<T>>(collection);
        Assert.True(list.IsReadOnly);
        Assert.Throws<NotSupportedException>(() => list[0] = before[^1]);
        Assert.Throws<NotSupportedException>(() => list.Add(before[0]));
        Assert.Throws<NotSupportedException>(() => list.Insert(0, before[0]));
        Assert.Throws<NotSupportedException>(() => list.Remove(before[0]));
        Assert.Throws<NotSupportedException>(() => list.RemoveAt(0));
        Assert.Throws<NotSupportedException>(() => list.Clear());

        Assert.Equal(before, collection);
    }
}
