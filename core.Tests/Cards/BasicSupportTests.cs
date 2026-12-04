using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;
using static ThroneOfSuccession.Core.Tests.Cards.CardTestSupport;

namespace ThroneOfSuccession.Core.Tests.Cards;

// 基本補助（M4-CARD-001：次カードの正のダメージ／バリア+2→+3。次自ターン開始まで、次のカード1枚で消費）と同名の待機効果（M4-BAT-004）
public class BasicSupportTests
{
    private const int Hp = CombatTestSupport.Hp;

    [Theory]
    [InlineData(false, 2)]
    [InlineData(true, 3)]
    public void 次のカードの正のダメージに加算する(bool upgraded, int bonus)
    {
        var support = Instance(1, CardCatalog.BasicSupport, upgraded);
        var attack = Instance(2, CardCatalog.BasicAttack);
        var battle = HeroTurn([support, attack], [ManaColor.Yellow, ManaColor.Red]);

        Play(battle, support, ManaColor.Yellow);
        Play(battle, attack, ManaColor.Red);

        Assert.Equal(Hp - (4 + bonus), battle.Enemy.Hp);
    }

    [Fact]
    public void 次のカードの正のバリアに加算する()
    {
        var support = Instance(1, CardCatalog.BasicSupport);
        var defense = Instance(2, CardCatalog.BasicDefense);
        var battle = HeroTurn([support, defense], [ManaColor.Yellow, ManaColor.Blue]);

        Play(battle, support, ManaColor.Yellow);
        Play(battle, defense, ManaColor.Blue);

        Assert.Equal(3 + 2, battle.Hero.Barrier);
    }

    [Fact]
    public void 次のカードがダメージとバリアの両方を出せば両方に加算する()
    {
        var support = Instance(1, CardCatalog.BasicSupport);
        var branch = Instance(2, CardCatalog.BranchArt);
        var battle = HeroTurn([support, branch], [ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow]);

        Play(battle, support, ManaColor.Yellow);
        Play(battle, branch, ManaColor.Yellow, ManaColor.Yellow);

        // 分岐術の黄：4ダメージ＋バリア3。
        Assert.Equal(Hp - (4 + 2), battle.Enemy.Hp);
        Assert.Equal(3 + 2, battle.Hero.Barrier);
    }

    [Fact]
    public void 次のカード1枚で消費し2枚目のカードには加算しない()
    {
        var support = Instance(1, CardCatalog.BasicSupport);
        var first = Instance(2, CardCatalog.BasicAttack);
        var second = Instance(3, CardCatalog.BasicAttack);
        var battle = HeroTurn([support, first, second], [ManaColor.Yellow, ManaColor.Red, ManaColor.Red]);

        Play(battle, support, ManaColor.Yellow);
        Assert.Single(battle.Hero.PendingEffects);
        Play(battle, first, ManaColor.Red);
        Assert.Empty(battle.Hero.PendingEffects);
        Play(battle, second, ManaColor.Red);

        Assert.Equal(Hp - 6 - 4, battle.Enemy.Hp);
    }

    [Fact]
    public void 次のカードに正の値がなくてもそのカードで消費する()
    {
        var support = Instance(1, CardCatalog.BasicSupport);
        var noEffect = TestCards.YellowAnyNoEffect;
        var attack = Instance(2, CardCatalog.BasicAttack);
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [support, noEffect, attack], Available = [ManaColor.Yellow, ManaColor.Yellow, ManaColor.Blue], Carried = [ManaColor.Red] },
        }.Build();

        Play(battle, support, ManaColor.Yellow);
        Play(battle, noEffect, ManaColor.Yellow, ManaColor.Blue);
        Assert.Empty(battle.Hero.PendingEffects);
        Play(battle, attack, ManaColor.Red);

        Assert.Equal(Hp - 4, battle.Enemy.Hp);
    }

    [Fact]
    public void 使わなければ持ち主の次の自ターン開始で失効し相手のダメージには加算しない()
    {
        var support = Instance(1, CardCatalog.BasicSupport);
        var strike = new EnemyAction(new EnemyActionId("test_enemy.strike"), CardKind.Attack, [CostSlot.Any], new FixedEffect(damage: (6, 6), barrier: default));
        var battle = HeroTurn([support], [ManaColor.Yellow], enemyActions: [strike]);

        Play(battle, support, ManaColor.Yellow);
        battle.EndTurn([]);

        // 相手ターン：残っているが、相手の出すダメージは修正しない。
        Assert.Single(battle.Hero.PendingEffects);
        battle.Play(new(strike.Id, [battle.Enemy.AvailableMana[0].Id]));
        Assert.Equal(Hp - 6, battle.Hero.Hp);

        battle.EndTurn([]);
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 基本補助が残っている間は2枚目の基本補助を使えず消費された後は使える()
    {
        var first = Instance(1, CardCatalog.BasicSupport);
        var second = Instance(2, CardCatalog.BasicSupport);
        var attack = Instance(3, CardCatalog.BasicAttack);
        var battle = HeroTurn([first, second, attack], [ManaColor.Yellow, ManaColor.Yellow, ManaColor.Red]);

        Play(battle, first, ManaColor.Yellow);
        Assert.False(CanPlay(battle, second, ManaColor.Yellow));
        Assert.Throws<InvalidOperationException>(() => Play(battle, second, ManaColor.Yellow));

        Play(battle, attack, ManaColor.Red);
        Assert.True(CanPlay(battle, second, ManaColor.Yellow));
    }

    [Fact]
    public void 基本補助は即時効果を持たない待機効果だけのカードとして宣言する()
    {
        var effect = Assert.IsAssignableFrom<IPendingEffectSource>(CardCatalog.BasicSupport.Effect);

        Assert.Equal("basic_support", effect.PendingEffectKey.Value);
        Assert.False(effect.HasImmediateEffect);
    }
}
