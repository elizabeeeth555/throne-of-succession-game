using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using ThroneOfSuccession.Core.Tests.Combat;
using static ThroneOfSuccession.Core.Tests.Run.RunTestSupport;

namespace ThroneOfSuccession.Core.Tests.Run;

// マップの進行・戦闘結果の反映・ランの終了（M4-MAP-001・M4-RUN-002・M4-RUN-003）。
public class RunProgressTests
{
    private const int Seeds = 100;

    [Fact]
    public void ランを開始してマップを進み戦闘結果を反映し王戦に勝つと勝利で終わる()
    {
        var run = Start(seed: 3);
        var battles = 0;

        while (run.Phase != RunPhase.Ended)
        {
            var node = MoveNext(run);
            if (node.IsBattle)
            {
                Assert.Equal(RunPhase.Battle, run.Phase);
                battles++;
            }
            else
            {
                Assert.Equal(RunPhase.Event, run.Phase);
            }

            Clear(run, hpLoss: 5);
        }

        Assert.Equal(RunOutcome.Victory, run.Outcome);
        Assert.Equal(battles, run.Defeated);
        Assert.Equal(Enumerable.Range(1, RunMap.KingRow), run.Route.Select(id => id.Row));
        Assert.Equal(new MapNodeId(RunMap.KingRow, 0), run.Current);
    }

    [Fact]
    public void 入ったマスで敵と種が確定し記録される()
    {
        var run = Start();

        MoveNext(run);

        Assert.Equal(new MapNodeId(1, 0), run.Current);
        Assert.Equal(new MapNodeId(1, 0), run.CurrentEncounter!.Node);
        Assert.Equal(Sentry, run.CurrentEncounter.Enemy);
        Assert.Equal(Sentry, run.LastNormalEnemy);

        Clear(run);
        MoveNext(run);

        Assert.Equal(RunPhase.Event, run.Phase);
        Assert.Null(run.CurrentEncounter!.Enemy);
    }

    [Fact]
    public void 同じ種で同じ経路を進むと同じ敵と種になる()
    {
        var a = Start(seed: 11);
        var b = Start(seed: 11);
        for (var i = 0; i < 8; i++)
        {
            MoveNext(a, lane: 1);
            MoveNext(b, lane: 1);
            Assert.Equal(a.CurrentEncounter, b.CurrentEncounter);
            Clear(a);
            Clear(b);
        }
    }

    [Fact]
    public void 入るたびに乱数が進みマスごとに別の種になる()
    {
        var run = Start();
        var seeds = new HashSet<ulong>();
        var states = new HashSet<RandomState> { run.RandomState };

        for (var i = 0; i < 5; i++)
        {
            MoveNext(run);
            seeds.Add(run.CurrentEncounter!.Seed);
            states.Add(run.RandomState);
            Clear(run);
        }

        Assert.Equal(5, seeds.Count);
        Assert.Equal(6, states.Count);
    }

    [Fact]
    public void 通常戦の敵は区間の候補から選ばれ直前の通常戦と同じ敵にならない()
    {
        var seen = new Dictionary<int, HashSet<EnemyId>>();
        for (ulong seed = 1; seed <= Seeds; seed++)
        {
            var run = Start(seed);
            EnemyId? previous = null;
            while (run.Phase != RunPhase.Ended)
            {
                var node = MoveNext(run, lane: (int)(seed % 3));
                if (node.Kind == MapNodeKind.NormalBattle)
                {
                    var enemy = run.CurrentEncounter!.Enemy!.Value;
                    Assert.Contains(enemy, node.Id.Row == 1 ? [Sentry] : Encounters.NormalCandidates(node.Id.Row));
                    Assert.NotEqual(previous, enemy);
                    previous = enemy;
                    (seen.TryGetValue(node.Id.Row, out var set) ? set : seen[node.Id.Row] = []).Add(enemy);
                }

                Clear(run);
            }
        }

        // 01は衛兵固定、04は直前の衛兵を除くので呪術師、08・12は候補の中から複数の敵が出る。
        Assert.Equal([Sentry], seen[1]);
        Assert.Equal([Caster], seen[4]);
        Assert.True(seen[8].Count > 1);
        Assert.True(seen[12].Count > 1);
    }

    [Fact]
    public void エリート戦に入るとマップ生成時に決まった敵で戦う()
    {
        var run = Start(seed: 5);
        while (run.Current?.Row != 9)
        {
            MoveNext(run);
            Clear(run);
        }

        var elite = run.Map.Get(new MapNodeId(10, 0));
        run.MoveTo(elite.Id, Encounters);

        Assert.Equal(RunPhase.Battle, run.Phase);
        Assert.Equal(elite.Enemy, run.CurrentEncounter!.Enemy);
    }

    [Fact]
    public void 現在地から接続されていないマスへは進めず選ばなかった枝と通過したマスへは戻れない()
    {
        var run = Start();
        MoveNext(run);
        Clear(run);
        run.MoveTo(new MapNodeId(2, 1), Encounters);
        Clear(run);

        Assert.Throws<ArgumentException>(() => run.MoveTo(new MapNodeId(3, 0), Encounters));
        Assert.Throws<ArgumentException>(() => run.MoveTo(new MapNodeId(2, 2), Encounters));
        Assert.Throws<ArgumentException>(() => run.MoveTo(new MapNodeId(1, 0), Encounters));
        Assert.Throws<ArgumentException>(() => run.MoveTo(new MapNodeId(4, 1), Encounters));
        Assert.Equal(new MapNodeId(2, 1), run.Current);

        run.MoveTo(new MapNodeId(3, 1), Encounters);
        Assert.Equal(new MapNodeId(3, 1), run.Current);
    }

    [Fact]
    public void マスに入った後は終えるまで次のマスへ進めず段階に合わない操作は拒否する()
    {
        var run = Start();

        Assert.Throws<InvalidOperationException>(() => run.FinishEvent());
        Assert.Throws<InvalidOperationException>(() => run.FinishBattle(40, 0));
        Assert.Throws<InvalidOperationException>(() => run.CreateHeroSetup(CardCatalog.Get));

        MoveNext(run);
        Assert.Throws<InvalidOperationException>(() => MoveNext(run));
        Assert.Throws<InvalidOperationException>(() => run.FinishEvent());

        Clear(run);
        MoveNext(run);
        Assert.Throws<InvalidOperationException>(() => MoveNext(run));
        Assert.Throws<InvalidOperationException>(() => run.FinishBattle(40, 0));
        Assert.Throws<InvalidOperationException>(() => run.CreateHeroSetup(CardCatalog.Get));
    }

    [Fact]
    public void 通常戦に勝つとHPが2回復し最大40を超えない()
    {
        var run = Start();
        MoveNext(run);
        run.FinishBattle(heroHp: 30, enemyHp: 0);

        Assert.Equal(32, run.Hp);
        Assert.Equal(1, run.Defeated);
        Assert.Equal(RunPhase.Map, run.Phase);

        var full = Start();
        MoveNext(full);
        full.FinishBattle(heroHp: 39, enemyHp: 0);
        Assert.Equal(40, full.Hp);
    }

    [Fact]
    public void エリート戦に勝つとHPが2回復する()
    {
        var run = Start();
        while (run.Current?.Row != 9)
        {
            MoveNext(run);
            Clear(run);
        }

        run.MoveTo(new MapNodeId(10, 0), Encounters);
        run.FinishBattle(heroHp: 20, enemyHp: 0);

        Assert.Equal(22, run.Hp);
        Assert.Equal(RunPhase.Map, run.Phase);
    }

    [Fact]
    public void 王戦に勝つと回復せずに勝利で終わる()
    {
        var run = AtKingBattle();
        var defeated = run.Defeated;

        run.FinishBattle(heroHp: 10, enemyHp: 0);

        Assert.Equal(RunOutcome.Victory, run.Outcome);
        Assert.Equal(RunPhase.Ended, run.Phase);
        Assert.Equal(10, run.Hp);
        Assert.Equal(defeated + 1, run.Defeated);
    }

    [Fact]
    public void 英雄のHPが0なら敗北で終わり回復も撃破数の加算もしない()
    {
        var run = Start();
        MoveNext(run);

        run.FinishBattle(heroHp: 0, enemyHp: 5);

        Assert.Equal(RunOutcome.Defeat, run.Outcome);
        Assert.Equal(RunPhase.Ended, run.Phase);
        Assert.Equal(0, run.Hp);
        Assert.Equal(0, run.Defeated);
    }

    [Fact]
    public void 王戦で相打ちなら相打ち敗北で終わる()
    {
        var run = AtKingBattle();
        var defeated = run.Defeated;

        run.FinishBattle(heroHp: 0, enemyHp: 0);

        Assert.Equal(RunOutcome.MutualDefeat, run.Outcome);
        Assert.Equal(0, run.Hp);
        Assert.Equal(defeated, run.Defeated);
    }

    [Fact]
    public void 決着していない結果や範囲外のHPは反映しない()
    {
        var run = Start();
        MoveNext(run);

        Assert.Throws<ArgumentException>(() => run.FinishBattle(heroHp: 10, enemyHp: 3));
        Assert.Throws<ArgumentOutOfRangeException>(() => run.FinishBattle(heroHp: -1, enemyHp: 0));
        Assert.Throws<ArgumentOutOfRangeException>(() => run.FinishBattle(heroHp: 41, enemyHp: 0));
        Assert.Throws<ArgumentOutOfRangeException>(() => run.FinishBattle(heroHp: 10, enemyHp: -1));
        Assert.Equal(RunPhase.Battle, run.Phase);
        Assert.Equal(40, run.Hp);
    }

    [Fact]
    public void リタイアはどの段階でもでき以後の操作は受け付けない()
    {
        foreach (var steps in new[] { 0, 1, 2 })
        {
            var run = Start();
            for (var i = 0; i < steps; i++)
            {
                if (i > 0)
                {
                    Clear(run);
                }

                MoveNext(run);
            }

            run.Retire();

            Assert.Equal(RunOutcome.Retired, run.Outcome);
            Assert.Equal(RunPhase.Ended, run.Phase);
            Assert.Throws<InvalidOperationException>(() => run.Retire());
            Assert.Throws<InvalidOperationException>(() => run.AddPlayTime(TimeSpan.FromSeconds(1)));
            Assert.Throws<InvalidOperationException>(() => run.MoveTo(new MapNodeId(1, 0), Encounters));
            Assert.Throws<InvalidOperationException>(() => run.FinishBattle(40, 0));
            Assert.Throws<InvalidOperationException>(() => run.FinishEvent());
        }
    }

    [Fact]
    public void 戦闘へ渡す英雄の条件は今のHPとデッキの編成順と恒久袋の色で抽選3プール2()
    {
        var run = Start(style: CardStyle.Guard);
        MoveNext(run);
        run.FinishBattle(heroHp: 25, enemyHp: 0);
        MoveNext(run);
        Clear(run);
        while (run.Phase != RunPhase.Battle)
        {
            MoveNext(run);
            if (run.Phase == RunPhase.Event)
            {
                Clear(run);
            }
        }

        var setup = run.CreateHeroSetup(CardCatalog.Get);

        Assert.Equal(27, setup.Hp);
        var hand = setup.Playables.Cast<CardInstance>().ToList();
        Assert.Equal(run.Deck.Select(c => c.Id), hand.Select(c => c.Id));
        Assert.Equal(run.Deck.Select(c => c.Card), hand.Select(c => c.Definition.Id));
        Assert.Equal(run.Bag.Select(m => m.Color), setup.BagComposition);
        Assert.Equal(3, setup.DrawCount);
        Assert.Equal(2, setup.MaxPoolSize);
    }

    [Fact]
    public void 決着した戦闘から結果を反映し戦闘中の状態は恒久袋とデッキへ持ち越さない()
    {
        var run = Start();
        MoveNext(run);
        var bag = run.Bag.ToArray();
        var deck = run.Deck.ToArray();

        // 実際の英雄の条件で戦闘を始め、袋を引いて進めてから、とどめの場面を組み立てて決着させる。
        var started = new Battle(run.CreateHeroSetup(CardCatalog.Get), EnemyCatalog.SootBladeSentry.Setup, new DeterministicRandom(run.CurrentEncounter!.Seed));
        Assert.Equal(3, started.Hero.AvailableMana.Count);
        var battle = new BattleStateBuilder
        {
            Hero = new CombatantState { Hp = 18, Available = [ManaColor.Red] },
            Enemy = new CombatantState { Hp = 6 },
        }.Build();
        battle.Play(new PlayRequest(TestCards.Red1Damage6.Key, [battle.Hero.AvailableMana[0].Id]));
        Assert.True(battle.IsOver);

        run.FinishBattle(battle);

        Assert.Equal(20, run.Hp);
        Assert.Equal(bag, run.Bag);
        Assert.Equal(deck, run.Deck);
        Assert.Equal(RunPhase.Map, run.Phase);
    }

    [Fact]
    public void 決着していない戦闘は反映しない()
    {
        var run = Start();
        MoveNext(run);
        var battle = new Battle(run.CreateHeroSetup(CardCatalog.Get), EnemyCatalog.SootBladeSentry.Setup, new DeterministicRandom(1));

        Assert.Throws<InvalidOperationException>(() => run.FinishBattle(battle));
        Assert.Equal(RunPhase.Battle, run.Phase);
    }

    [Fact]
    public void プレイ時間は加えた分だけ累積し負の時間は受け付けない()
    {
        var run = Start();

        run.AddPlayTime(TimeSpan.FromSeconds(90));
        run.AddPlayTime(TimeSpan.FromSeconds(30));

        Assert.Equal(TimeSpan.FromMinutes(2), run.PlayTime);
        Assert.Throws<ArgumentOutOfRangeException>(() => run.AddPlayTime(TimeSpan.FromSeconds(-1)));
    }

    /// <summary>王戦のマスに入った状態のラン。</summary>
    private static RunState AtKingBattle()
    {
        var run = Start();
        while (run.Current?.Row != RunMap.KingRow)
        {
            if (run.Phase != RunPhase.Map)
            {
                Clear(run);
            }

            MoveNext(run);
        }

        return run;
    }
}
