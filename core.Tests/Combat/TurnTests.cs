using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// ターン進行（BAT-001、M4-BAT-001）
public class TurnTests
{
    private static readonly ManaColor[] MixedBag =
    [
        ManaColor.Red, ManaColor.Blue, ManaColor.Red,
        ManaColor.Red, ManaColor.Blue, ManaColor.Red,
        ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow,
    ];

    [Fact]
    public void 英雄が先手で開始時は英雄だけが3個引いている()
    {
        var battle = Create();

        Assert.Equal(Side.Hero, battle.ActiveSide);
        Assert.Same(battle.Hero, battle.Active);
        Assert.Same(battle.Enemy, battle.Opponent);
        Assert.Equal(CombatTestSupport.DrawCount, battle.Hero.AvailableMana.Count);
        Assert.Empty(battle.Enemy.AvailableMana);
        Assert.Equal(9, battle.Enemy.Bag.RemainingCount);
        Assert.Null(battle.Winner);
        Assert.False(battle.IsOver);
    }

    [Fact]
    public void 自ターン終了で交互に手番が移り移った側が3個引く()
    {
        var battle = Create();

        battle.EndTurn([]);

        Assert.Equal(Side.Enemy, battle.ActiveSide);
        Assert.Equal(CombatTestSupport.DrawCount, battle.Enemy.AvailableMana.Count);
        Assert.Empty(battle.Hero.AvailableMana);

        battle.EndTurn([]);

        Assert.Equal(Side.Hero, battle.ActiveSide);
    }

    [Theory]
    [InlineData(Side.Hero)]
    [InlineData(Side.Enemy)]
    public void 斬撃は赤1を消費し同じ自ターンには再使用できない(Side side)
    {
        var battle = Create();
        if (side == Side.Enemy)
        {
            battle.EndTurn([]);
        }

        var attacker = battle.Active;
        var target = battle.Opponent;
        var red = Ids(battle, ManaColor.Red, ManaColor.Red);

        battle.Play(new(Red1Damage6.Id, [red[0]]));

        Assert.Equal(Hp - 6, target.Hp);
        Assert.Equal(2, attacker.AvailableMana.Count);
        Assert.True(attacker.IsUsed(Red1Damage6.Id));
        Assert.False(battle.CanPlay(new(Red1Damage6.Id, [red[1]])));
        Assert.Throws<InvalidOperationException>(() => battle.Play(new(Red1Damage6.Id, [red[1]])));
        Assert.Equal(Hp - 6, target.Hp);
    }

    [Fact]
    public void マナが許す限り1自ターンに複数のカードを使える()
    {
        // 英雄の初手は 赤・青・赤。
        var battle = Create(heroBag: MixedBag);

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));
        battle.Play(new(Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));

        Assert.Equal(Hp - 6, battle.Enemy.Hp);
        Assert.Equal(6, battle.Hero.Barrier);
        Assert.Single(battle.Hero.AvailableMana);
        // 同じカード名でも別の個体（2枚目の防御）は使える。ただし青が尽きたので今は使えない。
        Assert.False(battle.Hero.IsUsed(SecondBlue1Barrier6.Id));
        Assert.False(battle.CanPlay(new(SecondBlue1Barrier6.Id, Ids(battle, ManaColor.Red))));
    }

    [Fact]
    public void 同じカード名の別個体はそれぞれ1回ずつ使える()
    {
        var battle = Create(heroBag: [ManaColor.Blue, ManaColor.Blue, ManaColor.Red]);
        var blue = Ids(battle, ManaColor.Blue, ManaColor.Blue);

        battle.Play(new(Blue1Barrier6.Id, [blue[0]]));
        battle.Play(new(SecondBlue1Barrier6.Id, [blue[1]]));

        Assert.Equal(12, battle.Hero.Barrier);
    }

    [Fact]
    public void 使用済みは次の自ターン開始でリセットされる()
    {
        var battle = Create();
        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        battle.EndTurn([]);
        // 相手ターン中は英雄の使用済み状態が残っている。
        Assert.True(battle.Hero.IsUsed(Red1Damage6.Id));

        battle.EndTurn([]);

        Assert.False(battle.Hero.IsUsed(Red1Damage6.Id));
    }

    // 手札の枚数・抽選数・プール上限は陣営ごとの値（英雄は5枚・3・2、敵は M4-ENEMY-001〜003）で、戦闘の共通土台は決まった値を持たない。
    [Fact]
    public void 使えるものがなければ戦闘を始められない()
    {
        Assert.Throws<ArgumentException>(() =>
            new Battle(new CombatantSetup(Hp, [], StandardBag, DrawCount, MaxPoolSize), Setup(), new ScriptedRandom()));
        Assert.Throws<ArgumentException>(() =>
            new Battle(new CombatantSetup(Hp, [Red1Damage6, null!], StandardBag, DrawCount, MaxPoolSize), Setup(), new ScriptedRandom()));
    }

    [Fact]
    public void 抽選数が1未満またはプール上限が負なら戦闘を始められない()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() =>
            new Battle(new CombatantSetup(Hp, TestCards.Hand(), StandardBag, DrawCount: 0, MaxPoolSize), Setup(), new ScriptedRandom()));
        Assert.Throws<ArgumentOutOfRangeException>(() =>
            new Battle(new CombatantSetup(Hp, TestCards.Hand(), StandardBag, DrawCount, MaxPoolSize: -1), Setup(), new ScriptedRandom()));
    }

    [Fact]
    public void 手札に同じ個体IDのカードがあれば戦闘を始められない()
    {
        // 定義が違っても、個体IDが同じなら同じ1枚とみなす。
        var duplicated = new CardInstance(Red1Damage6.Id, Blue1Barrier6Definition, isUpgraded: false);
        CardInstance[] cards = [Red1Damage6, Red2Damage14, Blue1Barrier6, YellowAnyNoEffect, duplicated];

        Assert.Throws<ArgumentException>(() =>
            new Battle(new CombatantSetup(Hp, cards, StandardBag, DrawCount, MaxPoolSize), Setup(), new ScriptedRandom()));
    }

    [Fact]
    public void 初期HPが0以下なら戦闘を始められない()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() =>
            new Battle(Setup(hp: 0), Setup(), new ScriptedRandom()));
    }

    [Fact]
    public void 乱数がnullなら例外()
    {
        Assert.Throws<ArgumentNullException>(() => new Battle(Setup(), Setup(), null!));
    }
}
