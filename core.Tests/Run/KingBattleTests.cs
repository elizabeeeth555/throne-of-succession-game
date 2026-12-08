using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using ThroneOfSuccession.Core.Tests.Enemies;
using static ThroneOfSuccession.Core.Tests.Run.RunTestSupport;

namespace ThroneOfSuccession.Core.Tests.Run;

// 王門の支度場から王戦へ進み、王との戦闘を決着させてランを終える通し（M4-MAP-001・M4-RUN-003）。
public class KingBattleTests
{
    private const int MaxSteps = 1000;

    [Fact]
    public void 支度場を終えると次は王戦のマスだけで入ると王との戦闘になる()
    {
        var run = AtKingsGate();

        run.FinishEvent();

        var king = Assert.Single(run.Choices);
        Assert.Equal(MapNodeKind.KingBattle, king.Kind);

        run.MoveTo(king.Id, Encounters);

        Assert.Equal(RunPhase.Battle, run.Phase);
        Assert.Equal(King, run.CurrentEncounter!.Enemy);
    }

    [Fact]
    public void 王との戦闘を決着まで進めて反映するとランが終わり以後の操作は受け付けない()
    {
        var outcomes = new HashSet<RunOutcome>();
        for (ulong seed = 1; seed <= 20; seed++)
        {
            var run = AtKingsGate(seed);
            run.FinishEvent();
            run.MoveTo(run.Choices.Single().Id, Encounters);
            var defeatedBefore = run.Defeated;
            run.AddPlayTime(TimeSpan.FromSeconds(1));

            var (enemy, _) = EnemyCatalog.ForBattle(run.CurrentEncounter!.Enemy!.Value);
            var battle = new Battle(run.CreateHeroSetup(CardCatalog.Get), enemy.Setup, new DeterministicRandom(run.CurrentEncounter.Seed));
            for (var step = 0; step < MaxSteps && !battle.IsOver; step++)
            {
                if (battle.ActiveSide == Side.Hero)
                {
                    SootBladeSentryBattleTests.HeroStep(battle);
                }
                else if (enemy.Strategy.ChooseNextPlay(battle) is { } request)
                {
                    battle.Play(request);
                }
                else
                {
                    battle.EndTurn(enemy.Strategy.ChoosePoolSaves(battle));
                }
            }

            Assert.True(battle.IsOver, $"seed {seed} で決着しなかった");
            run.FinishBattle(battle);

            Assert.Equal(RunPhase.Ended, run.Phase);
            var outcome = run.Outcome!.Value;
            outcomes.Add(outcome);
            Assert.Equal(battle.Hero.Hp, run.Hp);
            Assert.Equal(outcome == RunOutcome.Victory ? defeatedBefore + 1 : defeatedBefore, run.Defeated);
            Assert.Equal(TimeSpan.FromSeconds(1), run.PlayTime);
            Assert.Empty(run.Choices);
            Assert.Throws<InvalidOperationException>(() => run.AddPlayTime(TimeSpan.FromSeconds(1)));
            Assert.Throws<InvalidOperationException>(() => run.Retire());
        }

        // 勝利で終わる種がある（王戦まで通して勝てる）。
        Assert.Contains(RunOutcome.Victory, outcomes);
    }

    /// <summary>王門の支度場に入った状態のラン（戦闘はHPを減らさずに勝つ）。</summary>
    private static RunState AtKingsGate(ulong seed = 1)
    {
        var run = Start(seed);
        while (run.Current?.Row != RunMap.LastRow)
        {
            if (run.Phase != RunPhase.Map)
            {
                Clear(run);
            }

            MoveNext(run);
        }

        Assert.Equal(MapNodeKind.KingsGate, run.Map.Get(run.Current!.Value).Kind);
        Assert.Equal(RunPhase.Event, run.Phase);
        return run;
    }
}
