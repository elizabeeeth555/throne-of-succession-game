using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;

namespace ThroneOfSuccession.Core.Tests.Cards;

// 数値だけのカードの共通効果
public class FixedEffectTests
{
    [Theory]
    [InlineData(-1, 0, 0, 0)]
    [InlineData(0, -1, 0, 0)]
    [InlineData(0, 0, -1, 0)]
    [InlineData(0, 0, 0, -1)]
    public void 直接ダメージとバリアは通常も強化後も負にできない(int damage, int upgradedDamage, int barrier, int upgradedBarrier)
    {
        Assert.Throws<ArgumentOutOfRangeException>(() =>
            new FixedEffect(damage: (damage, upgradedDamage), barrier: (barrier, upgradedBarrier)));
    }

    // 0の値は適用しない。バリアだけのカードは0のダメージを与えた扱い（履歴・受けたダメージの通知）にならず、ダメージだけのカードはバリアを得た扱いにならない。
    [Fact]
    public void 値が0のダメージとバリアは適用しない()
    {
        var ward = new CardInstance(new(1), CardCatalog.Ward, isUpgraded: false);
        var slash = new CardInstance(new(2), CardCatalog.Slash, isUpgraded: false);
        var others = Enumerable.Range(10, CombatTestSupport.HandSize - 2).Select(i => new CardInstance(new(i), CardCatalog.BasicAttack, isUpgraded: false));
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [ward, slash, .. others], Available = [ManaColor.Blue, ManaColor.Red] },
        }.Build();
        var notified = 0;
        battle.DamageTaken += (_, _, _) => notified++;
        var blue = battle.Hero.AvailableMana.Single(m => m.Color == ManaColor.Blue).Id;
        var red = battle.Hero.AvailableMana.Single(m => m.Color == ManaColor.Red).Id;

        battle.Play(new(ward.Id, [blue]));

        Assert.Equal(0, notified);
        Assert.Empty(battle.Hero.TurnRecord.Plays[0].BodyDamage);
        Assert.Equal(4, battle.Hero.TurnRecord.BarrierGained);

        battle.Play(new(slash.Id, [red]));

        Assert.Equal(1, notified);
        Assert.Equal([new DamageResult(0, 5, 0)], battle.Hero.TurnRecord.Plays[1].BodyDamage);
        Assert.Equal(4, battle.Hero.TurnRecord.BarrierGained);
    }

    private sealed record UnexpectedChoice : CardChoice;

    [Fact]
    public void 固有の選択は受け付けず選択が付いた要求は状態を変えずに不正になる()
    {
        var slash = new CardInstance(new(1), CardCatalog.Slash, isUpgraded: false);
        var others = Enumerable.Range(10, CombatTestSupport.HandSize - 1).Select(i => new CardInstance(new(i), CardCatalog.Ward, isUpgraded: false));
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [slash, .. others], Available = [ManaColor.Red] },
        }.Build();
        var red = battle.Hero.AvailableMana[0].Id;
        var before = CombatTestSupport.Snapshot(battle);

        Assert.False(battle.CanPlay(new(slash.Id, [red], new UnexpectedChoice())));
        Assert.Throws<InvalidOperationException>(() => battle.Play(new(slash.Id, [red], new UnexpectedChoice())));
        Assert.Equal(before, CombatTestSupport.Snapshot(battle));

        battle.Play(new(slash.Id, [red]));
        Assert.Equal(CombatTestSupport.Hp - 5, battle.Enemy.Hp);
    }
}
