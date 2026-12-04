using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 陣営ごとの抽選数・プール上限（M4-BAT-002「英雄の通常抽選3個、プール最大2。敵の値は M4-ENEMY-001〜003」）
public class CombatantValuesTests
{
    private static CombatantSetup SetupWith(int drawCount, int maxPoolSize) =>
        new(Hp, Hand(), StandardBag, drawCount, maxPoolSize);

    [Fact]
    public void 自ターン開始時は陣営ごとの抽選数だけ引く()
    {
        var random = new ScriptedRandom();
        var battle = new Battle(SetupWith(drawCount: 3, maxPoolSize: 2), SetupWith(drawCount: 1, maxPoolSize: 0), random);

        Assert.Equal(3, battle.Hero.AvailableMana.Count);
        Assert.Equal(3, battle.Hero.DrawCount);
        Assert.Equal(2, battle.Hero.MaxPoolSize);

        battle.EndTurn([]);

        Assert.Single(battle.Enemy.AvailableMana);
        Assert.Equal(1, battle.Enemy.DrawCount);
        Assert.Equal(0, battle.Enemy.MaxPoolSize);
        Assert.Equal(3 + 1, random.Calls);
    }

    [Fact]
    public void 保存できる個数は陣営ごとのプール上限まで()
    {
        var battle = new Battle(SetupWith(drawCount: 3, maxPoolSize: 2), SetupWith(drawCount: 2, maxPoolSize: 1), new ScriptedRandom());
        battle.EndTurn([.. battle.Hero.AvailableMana.Take(2).Select(m => m.Id)]);
        var two = battle.Enemy.AvailableMana.Select(m => m.Id).ToArray();
        var before = Snapshot(battle);

        Assert.Throws<InvalidOperationException>(() => battle.EndTurn(two));
        Assert.Equal(before, Snapshot(battle));

        battle.EndTurn([two[0]]);

        Assert.Equal([two[0]], battle.Enemy.Pool.Select(m => m.Id));
        Assert.Equal(2, battle.Hero.AvailableMana.Count(m => m.IsCarried));
    }

    [Fact]
    public void プール上限が0の陣営は何も保存できない()
    {
        var battle = new Battle(Setup(), SetupWith(drawCount: 1, maxPoolSize: 0), new ScriptedRandom());
        battle.EndTurn([]);
        var drawn = battle.Enemy.AvailableMana.Single().Id;

        Assert.Throws<InvalidOperationException>(() => battle.EndTurn([drawn]));

        battle.EndTurn([]);
        Assert.Empty(battle.Enemy.Pool);
    }

    [Fact]
    public void 途中の状態は陣営ごとの抽選数とプール上限を超えるマナを持てない()
    {
        // 手番の陣営の当ターン抽選分は抽選数まで、持ち越し分と相手のプールはプール上限まで。
        Assert.Throws<ArgumentException>(() => new BattleStateBuilder
        {
            Enemy = new() { DrawCount = 1, MaxPoolSize = 0, Available = [ManaColor.Red, ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build());
        Assert.Throws<ArgumentException>(() => new BattleStateBuilder
        {
            Enemy = new() { DrawCount = 1, MaxPoolSize = 0, Carried = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build());
        Assert.Throws<ArgumentException>(() => new BattleStateBuilder
        {
            Enemy = new() { DrawCount = 1, MaxPoolSize = 0, Pool = [ManaColor.Red] },
        }.Build());

        var battle = new BattleStateBuilder
        {
            Enemy = new() { DrawCount = 2, MaxPoolSize = 1, Available = [ManaColor.Red, ManaColor.Red], Carried = [ManaColor.Blue] },
            ActiveSide = Side.Enemy,
        }.Build();
        Assert.Equal(3, battle.Enemy.AvailableMana.Count);
    }
}
