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

    private sealed record UnexpectedChoice : CardChoice;

    [Fact]
    public void 固有の選択は受け付けず選択が付いた要求は状態を変えずに不正になる()
    {
        var slash = new CardInstance(new(1), CardCatalog.Slash, isUpgraded: false);
        var others = Enumerable.Range(10, Battle.HandSize - 1).Select(i => new CardInstance(new(i), CardCatalog.Ward, isUpgraded: false));
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [slash, .. others], Available = [ManaColor.Red] },
        }.Build();
        var red = battle.Hero.AvailableMana[0].Id;
        var before = CombatTestSupport.Snapshot(battle);

        Assert.False(battle.CanPlayCard(new(slash.Id, [red], new UnexpectedChoice())));
        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(new(slash.Id, [red], new UnexpectedChoice())));
        Assert.Equal(before, CombatTestSupport.Snapshot(battle));

        battle.PlayCard(new(slash.Id, [red]));
        Assert.Equal(CombatTestSupport.Hp - 5, battle.Enemy.Hp);
    }
}
