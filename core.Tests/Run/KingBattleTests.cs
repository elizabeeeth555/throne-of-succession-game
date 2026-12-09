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
        // 王の強さは問わず、英雄と王の両方を汎用ボスAIで動かした対戦が、どの種でも決着してランに反映されることを確かめる。
        for (ulong seed = 1; seed <= 10; seed++)
        {
            var run = AtKingBattle(seed);
            var defeatedBefore = run.Defeated;
            run.AddPlayTime(TimeSpan.FromSeconds(1));

            var (battle, _) = FirstKingTests.RunBattle(run.CreateHeroSetup(CardCatalog.Get), run.CurrentEncounter!.Seed, new BossStrategy());

            Assert.True(battle.IsOver, $"seed {seed} で決着しなかった");
            run.FinishBattle(battle);

            Assert.Equal(RunPhase.Ended, run.Phase);
            var outcome = run.Outcome!.Value;
            Assert.Equal(battle.Winner == Side.Hero ? RunOutcome.Victory : RunOutcome.Defeat, outcome);
            Assert.Equal(battle.Hero.Hp, run.Hp);
            Assert.Equal(outcome == RunOutcome.Victory ? defeatedBefore + 1 : defeatedBefore, run.Defeated);
            Assert.Equal(TimeSpan.FromSeconds(1), run.PlayTime);
            AssertEnded(run);
        }
    }

    [Fact]
    public void 王を倒して反映すると勝利でランが終わる()
    {
        // 勝利で終わる経路を確かめるため、王のHPだけを1に整えた戦闘で、英雄の最初の攻撃で決着させる。
        var run = AtKingBattle();
        var defeatedBefore = run.Defeated;
        var (king, _) = EnemyCatalog.ForBattle(run.CurrentEncounter!.Enemy!.Value);
        var battle = new Battle(run.CreateHeroSetup(CardCatalog.Get), king.Setup with { Hp = 1 }, new DeterministicRandom(run.CurrentEncounter.Seed));
        while (!battle.IsOver)
        {
            Assert.Equal(Side.Hero, battle.ActiveSide);
            SootBladeSentryBattleTests.HeroStep(battle);
        }

        run.FinishBattle(battle);

        Assert.Equal(RunOutcome.Victory, run.Outcome);
        Assert.Equal(defeatedBefore + 1, run.Defeated);
        Assert.Equal(battle.Hero.Hp, run.Hp);
        AssertEnded(run);
    }

    /// <summary>王戦のマスに入り、王との戦闘の開始を待っている状態のラン。</summary>
    private static RunState AtKingBattle(ulong seed = 1)
    {
        var run = AtKingsGate(seed);
        run.FinishEvent();
        run.MoveTo(run.Choices.Single().Id, Encounters);
        Assert.Equal(King, run.CurrentEncounter!.Enemy);
        return run;
    }

    /// <summary>ランが終わり、以後の操作は受け付けない。</summary>
    private static void AssertEnded(RunState run)
    {
        Assert.Empty(run.Choices);
        Assert.Throws<InvalidOperationException>(() => run.AddPlayTime(TimeSpan.FromSeconds(1)));
        Assert.Throws<InvalidOperationException>(() => run.Retire());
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
