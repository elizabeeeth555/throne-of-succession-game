using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// ダメージの2軸（発生源・軽減）・貫通・結果（M4-BAT-001/003/004）
public class DamageTests
{
    /// <summary>敵のHP・バリアを決めて、英雄が1回だけダメージを与え、その結果を返す。</summary>
    private static (Battle Battle, DamageResult Result) Deal(
        int enemyHp,
        int enemyBarrier,
        int amount,
        DamageMitigation mitigation,
        int piercing = 0,
        DamageOrigin origin = DamageOrigin.Direct)
    {
        DamageResult result = default;
        var (battle, card) = CreateWithEffect(
            new ActionEffect(context => result = context.DealDamage(amount, origin, mitigation, piercing)),
            new CombatantState { Hp = enemyHp, Barrier = enemyBarrier });
        PlayScripted(battle, card);
        return (battle, result);
    }

    [Fact]
    public void 通常ダメージはバリアが先に吸収し残りをHPに与える()
    {
        var (battle, result) = Deal(enemyHp: Hp, enemyBarrier: 6, amount: 10, DamageMitigation.Normal);

        Assert.Equal(new DamageResult(BarrierDamage: 6, HpDamage: 4, Nullified: 0), result);
        Assert.Equal(0, battle.Enemy.Barrier);
        Assert.Equal(Hp - 4, battle.Enemy.Hp);
    }

    [Fact]
    public void バリア無視のダメージはバリアを削らず全量をHPに与える()
    {
        var (battle, result) = Deal(enemyHp: Hp, enemyBarrier: 6, amount: 10, DamageMitigation.IgnoreBarrier);

        Assert.Equal(new DamageResult(BarrierDamage: 0, HpDamage: 10, Nullified: 0), result);
        Assert.Equal(6, battle.Enemy.Barrier);
        Assert.Equal(Hp - 10, battle.Enemy.Hp);
    }

    // 貫通量はバリアに吸収させない最大量。ダメージの総量は増やさない。
    [Theory]
    [InlineData(8, 5, 3, 5)] // 一部が貫通し、残りはバリアが吸収する
    [InlineData(3, 5, 0, 3)] // 貫通量が総量を超えても、通るのは総量まで
    [InlineData(8, 8, 0, 8)] // 総量と同じ貫通量なら、バリアは削られない
    [InlineData(8, 0, 8, 0)] // 貫通量0は通常ダメージと同じ
    public void 貫通量だけバリアに吸収されずにHPへ通る(int amount, int piercing, int expectedBarrierDamage, int expectedHpDamage)
    {
        var (battle, result) = Deal(enemyHp: Hp, enemyBarrier: 10, amount, DamageMitigation.Normal, piercing);

        Assert.Equal(new DamageResult(expectedBarrierDamage, expectedHpDamage, Nullified: 0), result);
        Assert.Equal(10 - expectedBarrierDamage, battle.Enemy.Barrier);
        Assert.Equal(Hp - expectedHpDamage, battle.Enemy.Hp);
    }

    [Fact]
    public void 貫通しない分のうちバリアの残りだけを吸収し残りと貫通分をHPに与える()
    {
        // 8ダメージ・貫通3・バリア2：貫通しない5のうち2をバリアが吸収し、残り3と貫通分3がHPへ。
        var (battle, result) = Deal(enemyHp: Hp, enemyBarrier: 2, amount: 8, DamageMitigation.Normal, piercing: 3);

        Assert.Equal(new DamageResult(BarrierDamage: 2, HpDamage: 6, Nullified: 0), result);
        Assert.Equal(0, battle.Enemy.Barrier);
        Assert.Equal(Hp - 6, battle.Enemy.Hp);
    }

    [Fact]
    public void バリアと同じ量の通常ダメージはバリアをちょうど0にしてHPを削らない()
    {
        var (battle, result) = Deal(enemyHp: 1, enemyBarrier: 6, amount: 6, DamageMitigation.Normal);

        Assert.Equal(new DamageResult(BarrierDamage: 6, HpDamage: 0, Nullified: 0), result);
        Assert.Equal(0, battle.Enemy.Barrier);
        Assert.Equal(1, battle.Enemy.Hp);
        Assert.False(battle.IsOver);
    }

    [Fact]
    public void バリアを超えた分でHPがちょうど0になれば決着する()
    {
        var (battle, result) = Deal(enemyHp: 4, enemyBarrier: 6, amount: 10, DamageMitigation.Normal);

        Assert.Equal(new DamageResult(BarrierDamage: 6, HpDamage: 4, Nullified: 0), result);
        Assert.Equal(0, battle.Enemy.Hp);
        Assert.Equal(Side.Hero, battle.Winner);
    }

    [Fact]
    public void HPを削った量は残りのHPまでしか数えない()
    {
        var (battle, result) = Deal(enemyHp: 3, enemyBarrier: 0, amount: 10, DamageMitigation.IgnoreBarrier);

        Assert.Equal(3, result.HpDamage);
        Assert.Equal(0, battle.Enemy.Hp);
    }

    // 発生源の軸と軽減の軸は別々で、独立した発生源のダメージも通常ならバリアで軽減される。
    [Theory]
    [InlineData(DamageOrigin.Direct)]
    [InlineData(DamageOrigin.Independent)]
    public void 発生源の軸は軽減の計算を変えない(DamageOrigin origin)
    {
        var (_, result) = Deal(enemyHp: Hp, enemyBarrier: 6, amount: 10, DamageMitigation.Normal, origin: origin);

        Assert.Equal(new DamageResult(BarrierDamage: 6, HpDamage: 4, Nullified: 0), result);
    }

    // 計算済みの結果を反映する側でも、今のバリア・HPを超えて削れないことを保証する。
    [Theory]
    [InlineData(4, 0)] // バリアを超える
    [InlineData(0, 6)] // HPを超える
    [InlineData(-1, 0)]
    [InlineData(0, -1)]
    public void 陣営は今のバリアとHPを超える結果を反映できない(int barrierDamage, int hpDamage)
    {
        var target = new BattleStateBuilder { Enemy = new() { Hp = 5, Barrier = 3 } }.Build().Enemy;

        Assert.Throws<ArgumentOutOfRangeException>(() => target.ApplyDamage(new DamageResult(barrierDamage, hpDamage, Nullified: 0)));

        Assert.Equal((5, 3), (target.Hp, target.Barrier));
    }

    [Fact]
    public void 陣営は今のバリアとHPちょうどまでの結果を反映できる()
    {
        var target = new BattleStateBuilder { Enemy = new() { Hp = 5, Barrier = 3 } }.Build().Enemy;

        target.ApplyDamage(new DamageResult(BarrierDamage: 3, HpDamage: 5, Nullified: 0));

        Assert.Equal((0, 0), (target.Hp, target.Barrier));
    }

    [Fact]
    public void 文脈は発生源の陣営とカードとその種類を持つ()
    {
        var card = new CardInstance(new(1), TestCards.Blue1Barrier6Definition, isUpgraded: false);

        var context = new DamageContext(Side.Enemy, card, DamageOrigin.Independent, DamageMitigation.IgnoreBarrier, piercing: 0);

        Assert.Equal(Side.Enemy, context.Source);
        Assert.Same(card, context.SourcePlayable);
        Assert.Equal(CardKind.Defense, context.CardKind);
        Assert.False(context.IsDirect);
        Assert.Equal(DamageMitigation.IgnoreBarrier, context.Mitigation);
    }

    [Fact]
    public void カードによらないダメージの文脈はカードの種類を持たない()
    {
        var context = new DamageContext(Side.Hero, sourcePlayable: null, DamageOrigin.Independent, DamageMitigation.Normal, piercing: 0);

        Assert.Null(context.CardKind);
    }

    [Fact]
    public void 貫通量は負にできない()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() =>
            new DamageContext(Side.Hero, null, DamageOrigin.Direct, DamageMitigation.Normal, piercing: -1));
    }

    [Fact]
    public void バリア無視のダメージには貫通量を指定できない()
    {
        Assert.Throws<ArgumentException>(() =>
            new DamageContext(Side.Hero, null, DamageOrigin.Direct, DamageMitigation.IgnoreBarrier, piercing: 1));
    }

    [Fact]
    public void 範囲外の軸の値は指定できない()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() =>
            new DamageContext(Side.Hero, null, (DamageOrigin)99, DamageMitigation.Normal, piercing: 0));
        Assert.Throws<ArgumentOutOfRangeException>(() =>
            new DamageContext(Side.Hero, null, DamageOrigin.Direct, (DamageMitigation)99, piercing: 0));
        Assert.Throws<ArgumentOutOfRangeException>(() =>
            new DamageContext((Side)99, null, DamageOrigin.Direct, DamageMitigation.Normal, piercing: 0));
    }
}
