using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;

namespace ThroneOfSuccession.Core.Tests.Text;

// 刻印の表示用の短い文（M4-INS-001・M4-RUN-001の初期刻印）。
public class InscriptionTextTests
{
    // 期待値はSPECの初期刻印の文から独立に書く。
    [Theory]
    [InlineData(CardStyle.Power, "同調（赤）：即時通常ダメージ1")]
    [InlineData(CardStyle.Guard, "同調（青）：バリア1")]
    [InlineData(CardStyle.Technique, "同調（黄）：次カードの正のダメージ／バリア1加算")]
    public void 流派の初期刻印は条件の色と効果の文になる(CardStyle style, string expected)
    {
        Assert.Equal(expected, InscriptionText.Describe(HeroLoadout.Kit(style).Inscription));
    }

    [Fact]
    public void 色を持たない条件は色を添えない()
    {
        var inscription = new Inscription(HeroLoadout.Attunement, null, HeroLoadout.StarterBarrier);

        Assert.Equal("同調：バリア1", InscriptionText.Describe(inscription));
    }

    [Fact]
    public void 文を持たない条件や効果は例外()
    {
        Assert.Throws<NotSupportedException>(() =>
            InscriptionText.Describe(new Inscription(new InscriptionConditionId("unknown_condition"), null, HeroLoadout.StarterBarrier)));
        Assert.Throws<NotSupportedException>(() =>
            InscriptionText.Describe(new Inscription(HeroLoadout.Attunement, ManaColor.Red, new InscriptionEffectId("unknown_effect"))));
    }
}
