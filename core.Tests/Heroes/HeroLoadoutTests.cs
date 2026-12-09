using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using static ThroneOfSuccession.Core.Tests.Run.RunTestSupport;

namespace ThroneOfSuccession.Core.Tests.Heroes;

// 英雄の初期構成（M4-RUN-001「共通カード4枚＋流派固有1枚」「初期刻印：力＝同調（赤）＋即時通常ダメージ1、護＝同調（青）＋バリア1、
// 技＝同調（黄）＋次カードの正のダメージ／バリア1加算」、M4-BAT-001「英雄・王は固定5枚を常時保持」、M4-BAT-002「英雄の通常抽選3個、プール最大2」）
public class HeroLoadoutTests
{
    // 期待値はSPECの文から独立に書く。
    public static TheoryData<CardStyle, string, ManaColor, string> Styles { get; } = new()
    {
        { CardStyle.Power, "power_strike", ManaColor.Red, "starter_damage" },
        { CardStyle.Guard, "parry", ManaColor.Blue, "starter_barrier" },
        { CardStyle.Technique, "branch_art", ManaColor.Yellow, "starter_next_card_bonus" },
    };

    [Theory]
    [MemberData(nameof(Styles))]
    public void 初期デッキは共通4枚と流派のカード1枚で初期刻印は同調と流派の効果(CardStyle style, string styleCardId, ManaColor color, string effect)
    {
        var kit = HeroLoadout.Kit(style);

        Assert.Equal(["basic_attack", "basic_attack", "basic_defense", "basic_support", styleCardId], kit.Deck.Select(c => c.Value));
        Assert.Equal(new Inscription(new InscriptionConditionId("attunement"), color, new InscriptionEffectId(effect)), kit.Inscription);
    }

    [Fact]
    public void 初期デッキのカードはすべてカタログにある()
    {
        foreach (var style in new[] { CardStyle.Power, CardStyle.Guard, CardStyle.Technique })
        {
            Assert.All(HeroLoadout.Kit(style).Deck, id => CardCatalog.Get(id));
        }
    }

    [Fact]
    public void 共通は流派として選べない()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => HeroLoadout.Kit(CardStyle.Common));
        Assert.Throws<ArgumentOutOfRangeException>(() => HeroLoadout.Kit((CardStyle)99));
    }

    [Fact]
    public void 名前と容姿の抽選のもとから3人の候補を作れる()
    {
        var selection = HeroSelection.Generate(HeroLoadout.Looks, seed: 1);

        Assert.Equal([CardStyle.Power, CardStyle.Guard, CardStyle.Technique], selection.Candidates.Select(c => c.Style));
        Assert.All(selection.Candidates, c => Assert.Contains(c.Name, HeroLoadout.Looks.Names));
        Assert.All(selection.Candidates, c => Assert.Contains(c.Appearance, HeroLoadout.Looks.Appearances));
    }

    [Fact]
    public void ランの初期構成から作る英雄の条件はSPECどおり()
    {
        var setup = HeroSetup(CardStyle.Power);

        Assert.Equal(40, setup.Hp);
        Assert.Equal(
            ["basic_attack", "basic_attack", "basic_defense", "basic_support", "power_strike"],
            setup.Playables.Cast<CardInstance>().Select(c => c.Definition.Id.Value));
        Assert.Equal([1, 2, 3, 4, 5], setup.Playables.Cast<CardInstance>().Select(c => c.Id.Value));
        Assert.All(setup.Playables.Cast<CardInstance>(), c => Assert.False(c.IsUpgraded));
        Assert.Equal(
            [ManaColor.Red, ManaColor.Red, ManaColor.Red, ManaColor.Blue, ManaColor.Blue, ManaColor.Blue, ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow],
            setup.BagComposition.Order());
        Assert.Equal(3, setup.DrawCount);
        Assert.Equal(2, setup.MaxPoolSize);
    }

    [Theory]
    [InlineData(CardStyle.Power)]
    [InlineData(CardStyle.Guard)]
    [InlineData(CardStyle.Technique)]
    public void 初期構成で戦闘を始められ英雄が先に3個引く(CardStyle style)
    {
        var battle = new Battle(HeroSetup(style), EnemyCatalog.SootBladeSentry.Setup, new DeterministicRandom(1));

        Assert.Equal(Side.Hero, battle.ActiveSide);
        Assert.Equal(3, battle.Hero.AvailableMana.Count);
        Assert.Equal(5, battle.Hero.Playables.Count);
    }

    [Fact]
    public void 二戦目の英雄の条件はランの今のHPから始まる()
    {
        var run = Start();
        MoveNext(run);
        Clear(run, hpLoss: 15);
        while (run.Phase != RunPhase.Battle)
        {
            MoveNext(run);
            if (run.Phase == RunPhase.Event)
            {
                Clear(run);
            }
        }

        var setup = run.CreateHeroSetup(CardCatalog.Get);

        Assert.Equal(27, setup.Hp);
        Assert.Equal(run.Bag.Select(m => m.Color), setup.BagComposition);
    }
}
