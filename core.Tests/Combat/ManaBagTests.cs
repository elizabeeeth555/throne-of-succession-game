using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// マナと袋（BAT-003、M4-BAT-002の英雄側）
public class ManaBagTests
{
    // 旧：「draws without replacement, leaves empty bag, refills before next draw」
    [Fact]
    public void 非復元で引き空になった袋は次の抽選で補充される()
    {
        var battle = Create(random: new Random(42));

        for (var turn = 0; turn < 3; turn++)
        {
            Assert.Equal(6 - turn * 3, battle.Hero.Bag.RemainingCount);
            if (turn < 2)
            {
                PassRound(battle);
            }
        }

        // 3自ターンで9個を引き切っても、空のまま残す（先回りして補充しない）。
        Assert.Equal(0, battle.Hero.Bag.RemainingCount);

        PassRound(battle);

        Assert.Equal(6, battle.Hero.Bag.RemainingCount);
    }

    [Fact]
    public void 引き切るまでに構成と同じ色数を引く()
    {
        var battle = Create(random: new Random(7));
        var drawn = new List<ManaColor>();

        for (var turn = 0; turn < 3; turn++)
        {
            drawn.AddRange(battle.Hero.AvailableMana.Select(m => m.Color));
            PassRound(battle);
        }

        foreach (var color in Enum.GetValues<ManaColor>())
        {
            Assert.Equal(3, drawn.Count(c => c == color));
        }
    }

    // 旧：「残数%d個を使い切り、3個になるまで補充袋から引く」
    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    public void 残りが3個未満なら残りを先に引き切り不足分を補充用構成から引く(int remaining)
    {
        // 末尾 remaining 個だけ黄にした構成。乱数0固定なので、2自ターン後に黄だけが残る。
        var bag = Enumerable.Repeat(ManaColor.Red, 6).Concat(Enumerable.Repeat(ManaColor.Yellow, remaining)).ToArray();
        var battle = Create(heroBag: bag);
        PassRound(battle);
        Assert.Equal(remaining, battle.Hero.Bag.RemainingCount);

        PassRound(battle);

        var drawn = battle.Hero.AvailableMana;
        Assert.Equal(Battle.DrawPerTurn, drawn.Count);
        Assert.All(drawn.Take(remaining), m => Assert.Equal(ManaColor.Yellow, m.Color));
        Assert.All(drawn.Skip(remaining), m => Assert.Equal(ManaColor.Red, m.Color));
        Assert.Equal(bag.Length - (Battle.DrawPerTurn - remaining), battle.Hero.Bag.RemainingCount);
        Assert.Equal(Battle.DrawPerTurn, drawn.Select(m => m.Id).Distinct().Count());
    }

    // 旧：「継承袋の初期構成で通常・追加抽選を補充し…」のうち通常抽選の補充（追加抽選は対象外）
    [Fact]
    public void 補充は陣営ごとの構成で行う()
    {
        var battle = Create(enemyBag: [ManaColor.Blue]);

        battle.EndTurn([]);

        // 1個の構成なので、1個引くたびに空になり、同じ構成で補充される。
        Assert.All(battle.Enemy.AvailableMana, m => Assert.Equal(ManaColor.Blue, m.Color));
        Assert.Equal(Battle.DrawPerTurn, battle.Enemy.AvailableMana.Count);
        Assert.Equal(0, battle.Enemy.Bag.RemainingCount);
        Assert.Equal([ManaColor.Blue], battle.Enemy.Bag.RefillComposition);
        // 英雄の袋は英雄の構成のまま。
        Assert.Equal(StandardBag, battle.Hero.Bag.RefillComposition);
    }

    [Fact]
    public void 引く個体は渡した乱数が残りから選ぶ()
    {
        // 残り9個から8番目（黄）、残り8個から3番目（青）、残り7個から0番目（赤）。
        var random = new ScriptedRandom(8, 3, 0);

        var battle = Create(random: random);

        Assert.Equal(
            [ManaColor.Yellow, ManaColor.Blue, ManaColor.Red],
            battle.Hero.AvailableMana.Select(m => m.Color));
        Assert.Equal(3, random.Calls);
        Assert.Equal(7, random.LastMaxValue);
        Assert.Equal(2, battle.Hero.Bag.CountOf(ManaColor.Red));
        Assert.Equal(2, battle.Hero.Bag.CountOf(ManaColor.Blue));
        Assert.Equal(2, battle.Hero.Bag.CountOf(ManaColor.Yellow));
    }

    [Fact]
    public void マナのIDは陣営をまたいで重複しない()
    {
        var battle = Create();
        var ids = battle.Hero.AvailableMana.Select(m => m.Id).ToList();

        battle.EndTurn([]);
        ids.AddRange(battle.Enemy.AvailableMana.Select(m => m.Id));

        Assert.Equal(6, ids.Distinct().Count());
    }

    [Fact]
    public void 空の構成は拒否する()
    {
        Assert.Throws<ArgumentException>(() => new ManaBag([]));
    }
}
