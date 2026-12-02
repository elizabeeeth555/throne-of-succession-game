using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// バリアとHP（BAT-006、M4-BAT-001）
public class BarrierAndHpTests
{
    // 敵は 青・青・赤 を引く（防御を最大2枚使える）。英雄は毎ターン赤だけを引く。
    private static readonly ManaColor[] EnemyBag =
    [
        ManaColor.Blue, ManaColor.Blue, ManaColor.Red,
        ManaColor.Red, ManaColor.Red, ManaColor.Red,
        ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow,
    ];

    /// <summary>英雄の手番から始め、敵に防御を guards 枚使わせて英雄の手番に戻す。</summary>
    private static Battle EnemyWithBarrier(int guards)
    {
        var battle = Create(heroBag: [ManaColor.Red], enemyBag: EnemyBag);
        battle.EndTurn([]);
        int[] guardIndexes = [GuardIndex, SecondGuardIndex];
        for (var i = 0; i < guards; i++)
        {
            battle.PlayCard(guardIndexes[i], Ids(battle, ManaColor.Blue));
        }

        battle.EndTurn([]);
        return battle;
    }

    // 旧：STEP 1「バリア%dに対して斬撃6を解決する」（0／3／6／8）。
    // 検証用カードで作れるバリア（0・6・12）と攻撃（6・14）の組合せで、
    // バリアなし・ちょうど吸収・一部が残る・超過分がHPへ の4通りを確かめる。
    [Theory]
    [InlineData(0, SlashIndex, Hp - 6, 0)]
    [InlineData(1, SlashIndex, Hp, 0)]
    [InlineData(2, SlashIndex, Hp, 6)]
    [InlineData(1, HeavyBlowIndex, Hp - 8, 0)]
    public void バリアが先に吸収し残りをHPに与える(int guards, int attack, int expectedHp, int expectedBarrier)
    {
        var battle = EnemyWithBarrier(guards);
        Assert.Equal(guards * 6, battle.Enemy.Barrier);
        var cost = battle.Hero.Cards[attack].Cost.Select(_ => ManaColor.Red).ToArray();

        battle.PlayCard(attack, Ids(battle, cost));

        Assert.Equal(expectedHp, battle.Enemy.Hp);
        Assert.Equal(expectedBarrier, battle.Enemy.Barrier);
    }

    // 旧：「defenses expire and all barriers trigger a capped nonrecursive counter」のバリア部分（反撃は対象外）
    [Fact]
    public void バリアは加算され相手ターン中は残り持ち主の次の自ターン開始で失効する()
    {
        var battle = Create(heroBag: [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue]);
        var blue = Ids(battle, ManaColor.Blue, ManaColor.Blue);
        battle.PlayCard(GuardIndex, [blue[0]]);
        battle.PlayCard(SecondGuardIndex, [blue[1]]);
        Assert.Equal(12, battle.Hero.Barrier);

        battle.EndTurn([]);
        Assert.Equal(12, battle.Hero.Barrier);
        battle.PlayCard(SlashIndex, Ids(battle, ManaColor.Red));
        Assert.Equal(6, battle.Hero.Barrier);
        Assert.Equal(Hp, battle.Hero.Hp);

        battle.EndTurn([]);

        Assert.Equal(0, battle.Hero.Barrier);
    }

    [Fact]
    public void 相手のバリアは自分の自ターン開始では失効しない()
    {
        var battle = EnemyWithBarrier(1);

        Assert.Equal(Side.Hero, battle.ActiveSide);
        Assert.Equal(6, battle.Enemy.Barrier);
    }

    // 旧：「resolves death after counter and prevents further operations; restart resets」
    //     のうち、HP0での決着と以後の操作停止（反撃・相打ちは対象外）
    [Fact]
    public void HPが0になった時点で勝敗が確定し以後の操作を止める()
    {
        var battle = Create(enemyHp: 20);
        battle.PlayCard(SlashIndex, Ids(battle, ManaColor.Red));
        Assert.False(battle.IsOver);

        battle.PlayCard(HeavyBlowIndex, Ids(battle, ManaColor.Red, ManaColor.Red));

        Assert.Equal(0, battle.Enemy.Hp);
        Assert.Equal(Side.Hero, battle.Winner);
        Assert.True(battle.IsOver);
        var before = Snapshot(battle);
        Assert.False(battle.CanPlayCard(GuardIndex, []));
        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(GuardIndex, []));
        Assert.Throws<InvalidOperationException>(() => battle.EndTurn([]));
        Assert.Equal(before, Snapshot(battle));
    }

    [Fact]
    public void 敵の攻撃で英雄のHPが0になれば敵の勝ち()
    {
        var battle = Create(heroHp: 6);
        battle.EndTurn([]);

        battle.PlayCard(SlashIndex, Ids(battle, ManaColor.Red));

        Assert.Equal(0, battle.Hero.Hp);
        Assert.Equal(Side.Enemy, battle.Winner);
    }

    [Fact]
    public void HPは0未満にならない()
    {
        var battle = Create(enemyHp: 1);

        battle.PlayCard(HeavyBlowIndex, Ids(battle, ManaColor.Red, ManaColor.Red));

        Assert.Equal(0, battle.Enemy.Hp);
    }

    [Fact]
    public void バリアで吸収しきればHP1でも決着しない()
    {
        var battle = Create(heroBag: [ManaColor.Blue, ManaColor.Blue, ManaColor.Red], heroHp: 1);
        battle.PlayCard(GuardIndex, Ids(battle, ManaColor.Blue));
        battle.EndTurn([]);

        battle.PlayCard(SlashIndex, Ids(battle, ManaColor.Red));

        Assert.Equal(1, battle.Hero.Hp);
        Assert.False(battle.IsOver);
    }
}
