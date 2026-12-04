using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;
using static ThroneOfSuccession.Core.Tests.Cards.CardTestSupport;

namespace ThroneOfSuccession.Core.Tests.Cards;

// 分岐術（M4-CARD-001：黄＋任意。任意枠赤：8→11ダメージ、青：7→10バリア、黄：4→6ダメージ＋3→4バリア＋即時追加抽選1）
public class BranchArtTests
{
    private const int Hp = CombatTestSupport.Hp;

    // 期待値はSPECの表から独立に書く。
    [Theory]
    [InlineData(ManaColor.Red, false, 8, 0, 0)]
    [InlineData(ManaColor.Red, true, 11, 0, 0)]
    [InlineData(ManaColor.Blue, false, 0, 7, 0)]
    [InlineData(ManaColor.Blue, true, 0, 10, 0)]
    [InlineData(ManaColor.Yellow, false, 4, 3, 1)]
    [InlineData(ManaColor.Yellow, true, 6, 4, 1)]
    public void 任意枠に実際に払った色で分岐する(ManaColor anyColor, bool upgraded, int damage, int barrier, int extraDraw)
    {
        var branch = Instance(1, CardCatalog.BranchArt, upgraded);
        var battle = HeroTurn([branch], [ManaColor.Yellow, anyColor]);

        Play(battle, branch, ManaColor.Yellow, anyColor);

        Assert.Equal(Hp - damage, battle.Enemy.Hp);
        Assert.Equal(barrier, battle.Hero.Barrier);
        Assert.Equal(extraDraw, battle.Hero.AvailableMana.Count);
    }

    [Fact]
    public void 黄の追加抽選は当ターン抽選と同じ扱いで使え保存もできる()
    {
        var branch = Instance(1, CardCatalog.BranchArt);
        var random = new ScriptedRandom();
        var battle = HeroTurn([branch], [ManaColor.Yellow, ManaColor.Yellow], random: random);

        Play(battle, branch, ManaColor.Yellow, ManaColor.Yellow);

        Assert.Equal(1, random.Calls);
        var drawn = Assert.Single(battle.Hero.AvailableMana);
        Assert.False(drawn.IsCarried);
        battle.EndTurn([drawn.Id]);
        Assert.Equal([drawn], battle.Hero.Pool);
    }

    [Theory]
    [InlineData(ManaColor.Red, ManaColor.Red)]
    [InlineData(ManaColor.Blue, ManaColor.Yellow)]
    public void 一枠目は黄でなければ使えない(ManaColor first, ManaColor second)
    {
        var branch = Instance(1, CardCatalog.BranchArt);
        var battle = HeroTurn([branch], [first, second]);

        Assert.False(CanPlay(battle, branch, first, second));
    }

    [Fact]
    public void 分岐術は待機効果を付けない()
    {
        Assert.IsNotAssignableFrom<IPendingEffectSource>(CardCatalog.BranchArt.Effect);
    }
}
