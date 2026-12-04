using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Heroes;

// 英雄の初期構成（M4-RUN-001「最大・初期HP40、初期袋は赤3青3黄3。共通カード4枚＋流派固有1枚」、
// M4-BAT-001「英雄・王は固定5枚を常時保持」、M4-BAT-002「英雄の通常抽選3個、プール最大2」）
public class HeroLoadoutTests
{
    // 期待値はSPECの文から独立に書く。
    public static TheoryData<CardStyle, string> StyleCards { get; } = new()
    {
        { CardStyle.Power, "power_strike" },
        { CardStyle.Guard, "parry" },
        { CardStyle.Technique, "branch_art" },
    };

    [Theory]
    [MemberData(nameof(StyleCards))]
    public void 初期手札は共通4枚と流派のカード1枚(CardStyle style, string styleCardId)
    {
        var hand = HeroLoadout.StarterHand(style);

        Assert.Equal(
            ["basic_attack", "basic_attack", "basic_defense", "basic_support", styleCardId],
            hand.Select(c => c.Definition.Id.Value));
        Assert.All(hand, c => Assert.False(c.IsUpgraded));
        Assert.Equal([1, 2, 3, 4, 5], hand.Select(c => c.Id.Value));
    }

    [Fact]
    public void 共通は流派として選べない()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => HeroLoadout.StarterHand(CardStyle.Common));
        Assert.Throws<ArgumentOutOfRangeException>(() => HeroLoadout.StarterHand((CardStyle)99));
    }

    [Fact]
    public void 英雄の条件はSPECどおり()
    {
        var hand = HeroLoadout.StarterHand(CardStyle.Power);

        var setup = HeroLoadout.CreateSetup(hand);

        Assert.Equal(40, setup.Hp);
        Assert.Equal(hand, setup.Playables);
        Assert.Equal(
            [ManaColor.Red, ManaColor.Red, ManaColor.Red, ManaColor.Blue, ManaColor.Blue, ManaColor.Blue, ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow],
            setup.BagComposition.Order());
        Assert.Equal(3, setup.DrawCount);
        Assert.Equal(2, setup.MaxPoolSize);
    }

    [Fact]
    public void 手札の枚数は5枚()
    {
        Assert.Equal(5, HeroLoadout.HandSize);
    }

    [Theory]
    [InlineData(4)]
    [InlineData(6)]
    [InlineData(0)]
    public void 手札がちょうど5枚でなければ条件を作れない(int count)
    {
        var hand = Enumerable.Range(1, count).Select(i => new CardInstance(new(i), CardCatalog.BasicAttack, isUpgraded: false)).ToArray();

        Assert.Throws<ArgumentException>(() => HeroLoadout.CreateSetup(hand));
    }

    [Theory]
    [InlineData(CardStyle.Power)]
    [InlineData(CardStyle.Guard)]
    [InlineData(CardStyle.Technique)]
    public void 初期構成で戦闘を始められ英雄が先に3個引く(CardStyle style)
    {
        var setup = HeroLoadout.CreateSetup(HeroLoadout.StarterHand(style));

        var battle = new Battle(setup, EnemyCatalog.SootBladeSentry.Setup, new DeterministicRandom(1));

        Assert.Equal(Side.Hero, battle.ActiveSide);
        Assert.Equal(3, battle.Hero.AvailableMana.Count);
        Assert.Equal(5, battle.Hero.Playables.Count);
    }
}
