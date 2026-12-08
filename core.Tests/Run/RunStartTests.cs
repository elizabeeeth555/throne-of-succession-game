using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using static ThroneOfSuccession.Core.Tests.Run.RunTestSupport;

namespace ThroneOfSuccession.Core.Tests.Run;

// ランの開始と初期構成（M4-RUN-001）。
public class RunStartTests
{
    public static TheoryData<CardStyle, string> Styles { get; } = new()
    {
        { CardStyle.Power, "power_strike" },
        { CardStyle.Guard, "parry" },
        { CardStyle.Technique, "branch_art" },
    };

    [Theory]
    [MemberData(nameof(Styles))]
    public void 開始時はHP40所持金0で初期デッキは共通4枚と流派のカード1枚で控えは空(CardStyle style, string styleCard)
    {
        var run = Start(style: style);

        Assert.Equal(40, run.Hp);
        Assert.Equal(0, run.Gold);
        Assert.Equal(["basic_attack", "basic_attack", "basic_defense", "basic_support", styleCard], run.Deck.Select(c => c.Card.Value));
        Assert.Equal([1, 2, 3, 4, 5], run.Deck.Select(c => c.Id.Value));
        Assert.All(run.Deck, c => Assert.False(c.IsUpgraded));
        Assert.Empty(run.Reserve);
        Assert.Equal(style, run.Hero.Style);
        Assert.Equal(Kit(style).Inscription, run.Inscription);
    }

    [Fact]
    public void 開始時の恒久袋は赤3青3黄3で個体ごとに別のIDを持つ()
    {
        var run = Start();

        Assert.Equal(3, run.Bag.Count(m => m.Color == ManaColor.Red));
        Assert.Equal(3, run.Bag.Count(m => m.Color == ManaColor.Blue));
        Assert.Equal(3, run.Bag.Count(m => m.Color == ManaColor.Yellow));
        Assert.Equal(9, run.Bag.Select(m => m.Id).Distinct().Count());
    }

    [Fact]
    public void 開始時はマップの段階でまだどのマスにも入っておらず撃破数とプレイ時間は0()
    {
        var run = Start();

        Assert.Equal(RunPhase.Map, run.Phase);
        Assert.Null(run.Current);
        Assert.Null(run.CurrentEncounter);
        Assert.Empty(run.Route);
        Assert.Null(run.Outcome);
        Assert.Equal(0, run.Defeated);
        Assert.Equal(TimeSpan.Zero, run.PlayTime);
    }

    [Fact]
    public void 同じ種からは同じマップと乱数の状態になり別の種では乱数の状態が変わる()
    {
        var a = Start(seed: 7);
        var b = Start(seed: 7);
        var c = Start(seed: 8);

        Assert.Equal(a.Map.Nodes, b.Map.Nodes);
        Assert.Equal(a.RandomState, b.RandomState);
        Assert.NotEqual(a.RandomState, c.RandomState);
    }

    [Fact]
    public void 初期デッキの種類IDはカタログから定義を引ける()
    {
        foreach (var style in new[] { CardStyle.Power, CardStyle.Guard, CardStyle.Technique })
        {
            Assert.All(Start(style: style).Deck, c => CardCatalog.Get(c.Card));
        }
    }

    [Fact]
    public void 英雄の流派は力護技のいずれかで名前と容姿が必要()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => new Hero(CardStyle.Common, "名前", "portrait"));
        Assert.Throws<ArgumentException>(() => new Hero(CardStyle.Power, " ", "portrait"));
        Assert.Throws<ArgumentException>(() => new Hero(CardStyle.Power, "名前", ""));
    }

    [Fact]
    public void 初期デッキは5枚で刻印のIDが必要()
    {
        var inscription = Kit().Inscription;

        Assert.Throws<ArgumentException>(() => new StarterKit([.. Kit().Deck.Take(4)], inscription));
        Assert.Throws<ArgumentException>(() => new StarterKit([.. Kit().Deck, new CardId("basic_attack")], inscription));
        Assert.Throws<ArgumentException>(() => new StarterKit([.. Kit().Deck.Take(4), default], inscription));
        Assert.Throws<ArgumentException>(() => new StarterKit(Kit().Deck, inscription with { Effect = default }));
    }

    [Fact]
    public void 敵の候補は通常敵が区間ごとに2種類以上で重複がなくエリートが1種類以上()
    {
        EnemyId[] two = [Sentry, Caster];
        Assert.Throws<ArgumentException>(() => new EncounterTable(Sentry, [Sentry], two, two, [EliteA], King));
        Assert.Throws<ArgumentException>(() => new EncounterTable(Sentry, two, [Caster, Caster], two, [EliteA], King));
        Assert.Throws<ArgumentException>(() => new EncounterTable(Sentry, two, two, two, [], King));
        Assert.Throws<ArgumentException>(() => new EncounterTable(default, two, two, two, [EliteA], King));
        Assert.Throws<ArgumentException>(() => new EncounterTable(Sentry, two, two, two, [EliteA], default));
    }
}
