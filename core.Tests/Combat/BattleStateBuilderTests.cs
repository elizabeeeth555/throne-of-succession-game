using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 途中の状態から戦闘を組み立てるテスト用のビルダーと、それが使う内部の組み立て
public class BattleStateBuilderTests
{
    [Fact]
    public void 指定した状態の自ターンの途中から始まり抽選しない()
    {
        var random = new ScriptedRandom();
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hp = 12, Barrier = 3, Carried = [ManaColor.Blue], Available = [ManaColor.Red, ManaColor.Yellow], Used = [Red2Damage14.Id], BagContents = [ManaColor.Yellow] },
            Enemy = new() { Hp = 7, Barrier = 5, Pool = [ManaColor.Red] },
            Random = random,
        }.Build();

        Assert.Equal(Side.Hero, battle.ActiveSide);
        Assert.Equal((12, 3), (battle.Hero.Hp, battle.Hero.Barrier));
        Assert.Equal((7, 5), (battle.Enemy.Hp, battle.Enemy.Barrier));
        Assert.Equal([ManaColor.Blue, ManaColor.Red, ManaColor.Yellow], battle.Hero.AvailableMana.Select(m => m.Color));
        Assert.Equal([true, false, false], battle.Hero.AvailableMana.Select(m => m.IsCarried));
        Assert.True(battle.Hero.IsCardUsed(Red2Damage14.Id));
        Assert.False(battle.Hero.IsCardUsed(Red1Damage6.Id));
        Assert.Equal(1, battle.Hero.Bag.RemainingCount);
        Assert.Equal(StandardBag, battle.Hero.Bag.RefillComposition);
        Assert.Equal([ManaColor.Red], battle.Enemy.Pool.Select(m => m.Color));
        Assert.Equal(0, random.Calls);
    }

    [Fact]
    public void 組み立てた後の抽選は既存のマナと重ならないIDを振り袋の残りから引く()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Red] },
            Enemy = new() { Pool = [ManaColor.Blue], BagContents = [ManaColor.Yellow] },
        }.Build();
        var existing = battle.Hero.AvailableMana.Concat(battle.Enemy.Pool).Select(m => m.Id).ToArray();

        battle.EndTurn([]);

        var available = battle.Enemy.AvailableMana;
        Assert.Equal(1 + Battle.DrawPerTurn, available.Count);
        Assert.True(available[0].IsCarried);
        // 残り1個の黄を先に引き切り、不足分を補充用構成（先頭は赤）から引く。
        Assert.Equal([ManaColor.Blue, ManaColor.Yellow, ManaColor.Red, ManaColor.Red], available.Select(m => m.Color));
        Assert.Equal(available.Count, available.Select(m => m.Id).Distinct().Count());
        Assert.Empty(available.Skip(1).Select(m => m.Id).Intersect(existing));
    }

    [Fact]
    public void 敵の手番からも始められる()
    {
        var battle = new BattleStateBuilder
        {
            ActiveSide = Side.Enemy,
            Hero = new() { Pool = [ManaColor.Red] },
            Enemy = new() { Available = [ManaColor.Red] },
        }.Build();

        battle.PlayCard(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Equal(Hp - 6, battle.Hero.Hp);
    }

    public static TheoryData<string> InvalidStates { get; } = new()
    {
        "手番でない陣営の使えるマナ",
        "手番の陣営のプール",
        "当ターン抽選分が抽選数を超える",
        "持ち越し分がプールの上限を超える",
        "プールが上限を超える",
        "手札にない使用済み",
        "HP0",
        "負のバリア",
    };

    [Theory]
    [MemberData(nameof(InvalidStates))]
    public void ターンの途中としてありえない状態は組み立てられない(string state)
    {
        var builder = state switch
        {
            "手番でない陣営の使えるマナ" => new BattleStateBuilder { Enemy = new() { Available = [ManaColor.Red] } },
            "手番の陣営のプール" => new BattleStateBuilder { Hero = new() { Pool = [ManaColor.Red] } },
            "当ターン抽選分が抽選数を超える" => new BattleStateBuilder { Hero = new() { Available = [ManaColor.Red, ManaColor.Red, ManaColor.Red, ManaColor.Red] } },
            "持ち越し分がプールの上限を超える" => new BattleStateBuilder { Hero = new() { Carried = [ManaColor.Red, ManaColor.Red, ManaColor.Red] } },
            "プールが上限を超える" => new BattleStateBuilder { Enemy = new() { Pool = [ManaColor.Red, ManaColor.Red, ManaColor.Red] } },
            "手札にない使用済み" => new BattleStateBuilder { Hero = new() { Used = [new CardInstanceId(999)] } },
            "HP0" => new BattleStateBuilder { Enemy = new() { Hp = 0 } },
            "負のバリア" => new BattleStateBuilder { Hero = new() { Barrier = -1 } },
            _ => null,
        };

        Assert.NotNull(builder);
        Assert.ThrowsAny<ArgumentException>(() => builder.Build());
    }

    [Fact]
    public void 持ち越したマナはプールに入れられない()
    {
        // ビルダーはプールに当ターン抽選分しか作らないので、内部の組み立てを直接呼ぶ。
        var carried = new Mana(new ManaId(1), ManaColor.Red, IsCarried: true);

        Assert.Throws<ArgumentException>(() => new Combatant(Setup(), Hp, 0, [], [carried], [], StandardBag));
    }

    [Fact]
    public void マナIDが重複する状態は組み立てられない()
    {
        var red = new Mana(new ManaId(1), ManaColor.Red, IsCarried: false);
        var hero = new Combatant(Setup(), Hp, 0, [red], [], [], StandardBag);
        var enemy = new Combatant(Setup(), Hp, 0, [], [red], [], StandardBag);

        Assert.Throws<ArgumentException>(() => new Battle(hero, enemy, Side.Hero, new ScriptedRandom()));
    }
}
