using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 汎用ボスAI（M4-ENEMY-003）：合法候補の探索・共通状態遷移による仮実行・評価、非公開情報を見ないこと、探索上限
public class BossStrategyTests
{
    private static readonly BossStrategy Strategy = new();

    private static CardInstance Card(int id, string name, CardKind kind, CostSlot[] cost, int damage, int barrier) =>
        new(new(id), new CardDefinition(new($"test_{name}"), name, kind, CardStyle.Common, cost, new DamageAndBarrierEffect(damage, barrier)), isUpgraded: false);

    private static readonly CardInstance AnyAttack6 = Card(21, "any_attack6", CardKind.Attack, [CostSlot.Any], 6, 0);
    private static readonly CardInstance AnyBarrier6 = Card(22, "any_barrier6", CardKind.Defense, [CostSlot.Any], 0, 6);

    /// <summary>敵の自ターンの途中。英雄はテスト用の手札で、敵は <paramref name="hand"/> を持つ（抽選数は当ターン抽選分の個数に合わせる）。</summary>
    private static Battle EnemyTurn(
        IReadOnlyList<Playable> hand,
        ManaColor[] available,
        int heroHp = Hp,
        int heroBarrier = 0,
        ManaColor[]? carried = null,
        IReadOnlyList<Playable>? heroHand = null,
        Random? random = null) =>
        new BattleStateBuilder
        {
            ActiveSide = Side.Enemy,
            Hero = new() { Hp = heroHp, Barrier = heroBarrier, Hand = heroHand ?? TestCards.Hand() },
            Enemy = new() { Hand = hand, Available = available, Carried = carried ?? [], DrawCount = Math.Max(DrawCount, available.Length) },
            Random = random ?? new ScriptedRandom(),
        }.Build();

    /// <summary>選び方に従って敵の自ターンを終えるまで進め、使ったものを順に返す。</summary>
    private static List<PlayableId> RunTurn(Battle battle, IEnemyStrategy strategy)
    {
        var played = new List<PlayableId>();
        while (!battle.IsOver && battle.ActiveSide == Side.Enemy && strategy.ChooseNextPlay(battle) is { } request)
        {
            Assert.True(battle.CanPlay(request));
            battle.Play(request);
            played.Add(request.Playable);
        }

        return played;
    }

    [Fact]
    public void 決着させられる手順があればそれを選ぶ()
    {
        var battle = EnemyTurn(TestCards.Hand(), [ManaColor.Red, ManaColor.Red], heroHp: 14);

        var request = Strategy.ChooseNextPlay(battle);

        Assert.Equal(TestCards.Red2Damage14.Key, request!.Playable);
        battle.Play(request);
        Assert.Equal(Side.Enemy, battle.Winner);
    }

    [Fact]
    public void マナ1個で攻撃と防御のどちらかしか使えなければ攻撃を選ぶ()
    {
        var battle = EnemyTurn([AnyAttack6, AnyBarrier6], [ManaColor.Blue]);

        Assert.Equal([AnyAttack6.Key], RunTurn(battle, Strategy));
    }

    [Fact]
    public void 使えるものを使い切る手順を選び使える色のマナを無駄にしない()
    {
        var battle = EnemyTurn(TestCards.Hand(), [ManaColor.Red, ManaColor.Red, ManaColor.Blue], carried: [ManaColor.Red]);

        var played = RunTurn(battle, Strategy);

        // 赤3で6ダメージと14ダメージの両方、青でバリア6。
        Assert.Equal(Hp - 20, battle.Hero.Hp);
        Assert.Equal(6, battle.Enemy.Barrier);
        Assert.Equal(3, played.Count);
    }

    [Fact]
    public void 効果のない使用で保存できるマナを捨てない()
    {
        var battle = EnemyTurn(TestCards.Hand(), [ManaColor.Yellow, ManaColor.Yellow]);

        Assert.Null(Strategy.ChooseNextPlay(battle));
        Assert.Equal(2, Strategy.ChoosePoolSaves(battle).Count);
    }

    [Fact]
    public void 合法な使用がなければ使わずに自ターンを終える()
    {
        var battle = EnemyTurn(TestCards.Hand(), [ManaColor.Yellow]);

        Assert.Null(Strategy.ChooseNextPlay(battle));
    }

    [Fact]
    public void 選んでも戦闘の状態も乱数も変えない()
    {
        var random = new ScriptedRandom();
        var battle = EnemyTurn(TestCards.Hand(), [ManaColor.Red, ManaColor.Blue, ManaColor.Yellow], random: random);
        var before = Snapshot(battle);

        Strategy.ChooseNextPlay(battle);
        Strategy.ChoosePoolSaves(battle);

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(0, random.Calls);
    }

    [Fact]
    public void 同じ状態からは同じ手順を選ぶ()
    {
        var first = RunTurn(EnemyTurn(TestCards.Hand(), [ManaColor.Red, ManaColor.Blue, ManaColor.Yellow, ManaColor.Red]), Strategy);
        var second = RunTurn(EnemyTurn(TestCards.Hand(), [ManaColor.Red, ManaColor.Blue, ManaColor.Yellow, ManaColor.Red]), new BossStrategy());

        Assert.Equal(first, second);
    }

    [Fact]
    public void 英雄の手札と戦闘の乱数の状態が違っても公開された状態が同じなら同じ手順を選ぶ()
    {
        ManaColor[] mana = [ManaColor.Red, ManaColor.Blue, ManaColor.Red];
        var withTestHand = EnemyTurn(TestCards.Hand(), mana, random: new DeterministicRandom(1));
        var withOtherHand = EnemyTurn(TestCards.Hand(), mana, heroHand: [AnyAttack6, AnyBarrier6], random: new DeterministicRandom(99));

        Assert.Equal(RunTurn(withTestHand, Strategy), RunTurn(withOtherHand, Strategy));
    }

    [Fact]
    public void 保存は未使用の当ターン抽選分から色枠の多い色を優先しプール上限までにする()
    {
        // テスト用の手札の色枠は赤3・青2・黄1。持ち越した赤は再保存できない。
        var battle = EnemyTurn(TestCards.Hand(), [ManaColor.Yellow, ManaColor.Blue, ManaColor.Red], carried: [ManaColor.Red]);
        var byId = battle.Enemy.AvailableMana.ToDictionary(m => m.Id);

        var saves = Strategy.ChoosePoolSaves(battle);

        Assert.Equal([ManaColor.Red, ManaColor.Blue], saves.Select(id => byId[id].Color));
        Assert.All(saves, id => Assert.False(byId[id].IsCarried));
        battle.EndTurn(saves);
    }

    [Fact]
    public void 探索の上限で打ち切っても合法な使用か使わずに終えることを選ぶ()
    {
        ManaColor[] mana = [ManaColor.Red, ManaColor.Red, ManaColor.Blue, ManaColor.Yellow];

        // 仮に使える回数が0なら、使わずに自ターンを終える。
        Assert.Null(new BossStrategy(maxTransitions: 0, maxDepth: BossStrategy.DefaultMaxDepth).ChooseNextPlay(EnemyTurn(TestCards.Hand(), mana)));

        // 回数・深さを絞っても、選んだものは合法。
        foreach (var (transitions, depth) in new[] { (1, 12), (3, 12), (50, 1), (50, 2) })
        {
            var battle = EnemyTurn(TestCards.Hand(), mana);
            var played = RunTurn(battle, new BossStrategy(transitions, depth));
            Assert.NotEmpty(played);
        }
    }

    [Fact]
    public void 決着後は何も選ばない()
    {
        var battle = EnemyTurn(TestCards.Hand(), [ManaColor.Red], heroHp: 6);
        battle.Play(new(TestCards.Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Null(Strategy.ChooseNextPlay(battle));
        Assert.Empty(Strategy.ChoosePoolSaves(battle));
    }
}
