using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// マナプール（BAT-004、M4-BAT-002）
// 旧：「saves at most two fresh tokens and expires carry, including converted carry」（マナ変換は対象外）
public class ManaPoolTests
{
    // 英雄は 赤・青・黄 → 赤・赤・青 → … の順に引く。
    private static readonly ManaColor[] HeroBag =
    [
        ManaColor.Red, ManaColor.Blue, ManaColor.Yellow,
        ManaColor.Red, ManaColor.Red, ManaColor.Blue,
        ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow,
    ];

    [Theory]
    [InlineData(0)]
    [InlineData(1)]
    [InlineData(2)]
    public void 当ターン抽選分から0から2個を保存し次の自ターンに持ち越す(int count)
    {
        var battle = Create(heroBag: HeroBag);
        var saved = battle.Hero.AvailableMana.Take(count).ToArray();

        battle.EndTurn([.. saved.Select(m => m.Id)]);

        // 相手ターン中はプールで待機し、使えるマナには含まれない。
        Assert.Equal(saved, battle.Hero.Pool);
        Assert.Empty(battle.Hero.AvailableMana);

        battle.EndTurn([]);

        Assert.Empty(battle.Hero.Pool);
        var carried = battle.Hero.AvailableMana.Where(m => m.IsCarried).ToArray();
        Assert.Equal(saved.Select(m => m.Id), carried.Select(m => m.Id));
        Assert.Equal(saved.Select(m => m.Color), carried.Select(m => m.Color));
        Assert.Equal(count + Battle.DrawPerTurn, battle.Hero.AvailableMana.Count);
    }

    [Fact]
    public void 保存は3個以上だと拒否し状態を変えない()
    {
        var battle = Create(heroBag: HeroBag);
        var before = Snapshot(battle);

        Assert.Throws<InvalidOperationException>(() =>
            battle.EndTurn([.. battle.Hero.AvailableMana.Select(m => m.Id)]));

        Assert.Equal(before, Snapshot(battle));
    }

    [Fact]
    public void 重複指定や使えないマナの保存は拒否し状態を変えない()
    {
        var battle = Create(heroBag: HeroBag);
        var red = Ids(battle, ManaColor.Red)[0];
        var blue = Ids(battle, ManaColor.Blue)[0];
        battle.PlayCard(SlashIndex, [red]);
        var before = Snapshot(battle);

        Assert.Throws<InvalidOperationException>(() => battle.EndTurn([blue, blue]));
        // 支払いに使ったマナ、存在しないIDは保存できない。
        Assert.Throws<InvalidOperationException>(() => battle.EndTurn([red]));
        Assert.Throws<InvalidOperationException>(() => battle.EndTurn([999]));
        Assert.Throws<ArgumentNullException>(() => battle.EndTurn(null!));

        Assert.Equal(before, Snapshot(battle));
    }

    [Fact]
    public void 持ち越しマナは抽選分と合算して支払える()
    {
        var battle = Create(heroBag: HeroBag);
        var carriedRed = Ids(battle, ManaColor.Red)[0];
        battle.EndTurn([carriedRed]);
        battle.EndTurn([]);

        // 次の自ターンの抽選分は 赤・赤・青。持ち越しの赤と抽選の赤で重撃を払う。
        var freshRed = battle.Hero.AvailableMana.First(m => m.Color == ManaColor.Red && !m.IsCarried).Id;
        battle.PlayCard(HeavyBlowIndex, [carriedRed, freshRed]);

        Assert.Equal(Hp - 14, battle.Enemy.Hp);
    }

    [Fact]
    public void 持ち越しマナは再保存できず使わなければ自ターン終了で消滅する()
    {
        var battle = Create(heroBag: HeroBag);
        var carried = battle.Hero.AvailableMana.Take(2).Select(m => m.Id).ToArray();
        battle.EndTurn(carried);
        battle.EndTurn([]);
        var before = Snapshot(battle);

        Assert.Throws<InvalidOperationException>(() => battle.EndTurn([carried[0]]));
        Assert.Equal(before, Snapshot(battle));

        battle.EndTurn([]);

        Assert.Empty(battle.Hero.Pool);
        Assert.Empty(battle.Hero.AvailableMana);
        battle.EndTurn([]);
        Assert.DoesNotContain(battle.Hero.AvailableMana, m => carried.Contains(m.Id) || m.IsCarried);
    }

    [Fact]
    public void 持ち越しと当ターン抽選分が混在しても保存できるのは当ターン抽選分だけ()
    {
        var battle = Create(heroBag: HeroBag);
        var carried = Ids(battle, ManaColor.Yellow)[0];
        battle.EndTurn([carried]);
        battle.EndTurn([]);
        var fresh = battle.Hero.AvailableMana.Where(m => !m.IsCarried).Take(2).Select(m => m.Id).ToArray();

        battle.EndTurn(fresh);

        Assert.Equal(fresh, battle.Hero.Pool.Select(m => m.Id));
        Assert.All(battle.Hero.Pool, m => Assert.False(m.IsCarried));
    }

    [Fact]
    public void 保存しなかったマナは自ターン終了で消滅し袋にも戻らない()
    {
        var battle = Create(heroBag: HeroBag);
        var bagBefore = battle.Hero.Bag.RemainingCount;

        battle.EndTurn([battle.Hero.AvailableMana[0].Id]);

        Assert.Empty(battle.Hero.AvailableMana);
        Assert.Single(battle.Hero.Pool);
        Assert.Equal(bagBefore, battle.Hero.Bag.RemainingCount);
    }
}
