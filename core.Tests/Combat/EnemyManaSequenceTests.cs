using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 敵マナ袋の順列の公開（M4-BAT-002：戦闘開始時の全シャッフル済み順列・予約袋・追加抽選）
public class EnemyManaSequenceTests
{
    private static CombatantSetup EnemySetup(IReadOnlyList<ManaColor> bag, int drawCount = DrawCount) =>
        new(Hp, TestCards.Hand(), bag, drawCount, MaxPoolSize, RevealBagSequence: true);

    private static Battle CreateSeeded(ulong seed, IReadOnlyList<ManaColor>? bag = null, int drawCount = DrawCount) =>
        new(Setup(), EnemySetup(bag ?? StandardBag, drawCount), new DeterministicRandom(seed));

    private static ManaColor[] DrawEnemyTurn(Battle battle)
    {
        battle.EndTurn([]);
        var drawn = battle.Enemy.AvailableMana.Where(m => !m.IsCarried).Select(m => m.Color).ToArray();
        battle.EndTurn([]);
        return drawn;
    }

    [Fact]
    public void 戦闘開始時に袋の構成をシャッフルした順列が確定し公開される()
    {
        var battle = CreateSeeded(seed: 1);

        var sequence = battle.Enemy.Bag.UpcomingSequence;

        Assert.True(battle.Enemy.Bag.IsSequenceRevealed);
        Assert.Equal(9, sequence.Count);
        Assert.Equal(StandardBag.OrderBy(c => c), sequence.OrderBy(c => c));
        Assert.Equal(9, battle.Enemy.Bag.RemainingCount);
    }

    [Fact]
    public void 順列は種から決定的に再現できる()
    {
        var a = CreateSeeded(seed: 42).Enemy.Bag.UpcomingSequence;
        var b = CreateSeeded(seed: 42).Enemy.Bag.UpcomingSequence;
        var different = Enumerable.Range(0, 20).Select(s => CreateSeeded((ulong)s).Enemy.Bag.UpcomingSequence).Any(s => !s.SequenceEqual(a));

        Assert.Equal(a, b);
        Assert.True(different);
    }

    [Fact]
    public void 抽選は公開された順列の先頭から消費される()
    {
        var battle = CreateSeeded(seed: 7);
        var expected = battle.Enemy.Bag.UpcomingSequence.ToArray();

        var first = DrawEnemyTurn(battle);

        Assert.Equal(expected[..3], first);
        Assert.Equal(expected[3..], battle.Enemy.Bag.UpcomingSequence.Take(6));
        Assert.Equal(6, battle.Enemy.Bag.RemainingCount);
    }

    [Fact]
    public void 現袋が次回の通常抽選に足りなくなった時点で予約袋が生成され全順公開される()
    {
        var battle = CreateSeeded(seed: 3);
        var initial = battle.Enemy.Bag.UpcomingSequence.ToArray();

        DrawEnemyTurn(battle); // 残り6：まだ足りている
        Assert.Equal(6, battle.Enemy.Bag.UpcomingSequence.Count);
        DrawEnemyTurn(battle); // 残り3：次回の通常抽選にちょうど足りる
        Assert.Equal(3, battle.Enemy.Bag.UpcomingSequence.Count);
        battle.EndTurn([]); // 敵の3回目の抽選で残り0 → 予約袋を生成
        var reserve = battle.Enemy.Bag.UpcomingSequence;

        Assert.Equal(0, battle.Enemy.Bag.RemainingCount);
        Assert.Equal(9, reserve.Count);
        Assert.Equal(StandardBag.OrderBy(c => c), reserve.OrderBy(c => c));

        // 切替後は予約袋の先頭から引く（再シャッフルしない）。
        battle.EndTurn([]);
        battle.EndTurn([]);
        var next = battle.Enemy.AvailableMana.Where(m => !m.IsCarried).Select(m => m.Color).ToArray();
        Assert.Equal(reserve.Take(3), next);
        Assert.Equal(reserve.Skip(3), battle.Enemy.Bag.UpcomingSequence);
        Assert.NotEmpty(initial);
    }

    [Fact]
    public void 現袋の残りを引き切ってから予約袋の先頭から不足数を引く()
    {
        // 構成5個・抽選3：1回目の抽選後に残り2で予約袋を生成し、2回目は残り2＋予約の先頭1個を引く。
        var bag = new[] { ManaColor.Red, ManaColor.Red, ManaColor.Blue, ManaColor.Blue, ManaColor.Yellow };
        var battle = CreateSeeded(seed: 5, bag);
        var current = battle.Enemy.Bag.UpcomingSequence.ToArray();

        var first = DrawEnemyTurn(battle);
        var upcoming = battle.Enemy.Bag.UpcomingSequence.ToArray();
        Assert.Equal(current[..3], first);
        Assert.Equal(7, upcoming.Length); // 現袋の残り2＋予約袋5

        var second = DrawEnemyTurn(battle);

        Assert.Equal(upcoming[..3], second);
        Assert.Equal(upcoming[3..], battle.Enemy.Bag.UpcomingSequence);
    }

    [Fact]
    public void 構成が抽選数より小さくても予約なしで不足なら補充構成から新袋を引く()
    {
        var battle = CreateSeeded(seed: 9, [ManaColor.Blue]);

        var drawn = DrawEnemyTurn(battle);

        Assert.Equal([ManaColor.Blue, ManaColor.Blue, ManaColor.Blue], drawn);
        Assert.NotEmpty(battle.Enemy.Bag.UpcomingSequence);
    }

    [Fact]
    public void 追加抽選も同じ順列を進める()
    {
        var battle = CreateSeeded(seed: 11);
        battle.EndTurn([]);
        var expected = battle.Enemy.Bag.UpcomingSequence.First();

        battle.DrawMana(Side.Enemy);

        Assert.Equal(expected, battle.Enemy.AvailableMana[^1].Color);
        Assert.Equal(5, battle.Enemy.Bag.UpcomingSequence.Count);
    }

    [Fact]
    public void 英雄の袋は順列を公開しない()
    {
        var battle = CreateSeeded(seed: 1);

        Assert.False(battle.Hero.Bag.IsSequenceRevealed);
        Assert.Empty(battle.Hero.Bag.UpcomingSequence);
    }

    [Fact]
    public void 英雄の抽選は順列の公開有無に影響されない従来の乱数選びのまま()
    {
        var random = new ScriptedRandom(8, 3, 0);

        var battle = Create(random: random);

        Assert.Equal([ManaColor.Yellow, ManaColor.Blue, ManaColor.Red], battle.Hero.AvailableMana.Select(m => m.Color));
    }

    [Fact]
    public void 次ターンの追加抽選の権利が確定すると次回抽選の個数が増える()
    {
        var battle = new BattleStateBuilder
        {
            Enemy = new() { PendingEffects = [new ParryExtraDrawPending()] },
        }.Build();

        Assert.Equal(DrawCount + 1, battle.Enemy.NextTurnDrawCount);
        Assert.Equal(DrawCount, battle.Hero.NextTurnDrawCount);
    }

    [Theory]
    [InlineData("soot_blade_sentry", 4)]
    [InlineData("first_king", 9)]
    public void 敵カタログの敵は通常戦闘も王戦も順列を公開する(string id, int count)
    {
        var definition = EnemyCatalog.Find(new EnemyId(id))!;
        var session = new BattleSession(Setup(), definition.Setup, definition.Strategy, seed: 1);

        Assert.True(session.Battle.Enemy.Bag.IsSequenceRevealed);
        Assert.Equal(count, session.Battle.Enemy.Bag.UpcomingSequence.Count);
    }

    [Fact]
    public void 同じ種から作り直した戦闘は同じ順列を同じ順に引く()
    {
        var original = CreateSeeded(seed: 77);
        var rebuilt = CreateSeeded(seed: 77);

        for (var i = 0; i < 4; i++)
        {
            Assert.Equal(DrawEnemyTurn(original), DrawEnemyTurn(rebuilt));
            Assert.Equal(original.Enemy.Bag.UpcomingSequence, rebuilt.Enemy.Bag.UpcomingSequence);
        }
    }

    [Fact]
    public void 状態を写した戦闘は順列も予約袋も別に進められる()
    {
        var battle = CreateSeeded(seed: 21);
        DrawEnemyTurn(battle);
        DrawEnemyTurn(battle);
        var before = battle.Enemy.Bag.UpcomingSequence.ToArray();
        Assert.Equal(3, before.Length);

        var fork = battle.Fork(new DeterministicRandom(1));
        fork.EndTurn([]);

        // 写した側だけが敵の抽選で現袋を引き切り、予約袋を生成する。元の戦闘は変わらない。
        Assert.Equal(before, battle.Enemy.Bag.UpcomingSequence);
        Assert.Equal(9, fork.Enemy.Bag.UpcomingSequence.Count);
    }
}
