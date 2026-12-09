using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 戦闘の写し（敵の行動の選び方が共通の状態遷移で仮に使ってみるためのもの。M4-ENEMY-003）
public class BattleForkTests
{
    private static Battle MidTurn(Random? random = null) =>
        new BattleStateBuilder
        {
            Hero = new()
            {
                Barrier = 3,
                Available = [ManaColor.Red, ManaColor.Blue, ManaColor.Yellow],
                Carried = [ManaColor.Red],
                Used = [TestCards.Red2Damage14.Id],
                BagContents = [ManaColor.Blue, ManaColor.Yellow],
                PendingEffects = [new TestPending("watch")],
            },
            Enemy = new() { Hp = 30, Pool = [ManaColor.Blue] },
            Random = random ?? new ScriptedRandom(),
        }.Build();

    [Fact]
    public void 写した戦闘は元と同じ状態になる()
    {
        var battle = MidTurn();
        battle.Play(new(TestCards.Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));

        var fork = battle.Fork(new ScriptedRandom());

        Assert.Equal(Snapshot(battle), Snapshot(fork));
        Assert.Equal(battle.Hero.TurnRecord.BarrierGained, fork.Hero.TurnRecord.BarrierGained);
        Assert.Equal(battle.Hero.PendingEffects, fork.Hero.PendingEffects);
        Assert.Equal(battle.Enemy.Pool, fork.Enemy.Pool);
    }

    [Fact]
    public void 写した戦闘を操作しても元は変わらず元を操作しても写しは変わらない()
    {
        var battle = MidTurn();
        var before = Snapshot(battle);
        var fork = battle.Fork(new ScriptedRandom());

        fork.Play(new(TestCards.Red1Damage6.Id, Ids(fork, ManaColor.Red)));
        fork.EndTurn([]);

        Assert.Equal(before, Snapshot(battle));
        Assert.Single(battle.Hero.PendingEffects);

        var forkAfter = Snapshot(fork);
        battle.Play(new(TestCards.Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));
        Assert.Equal(forkAfter, Snapshot(fork));
    }

    [Fact]
    public void 写した戦闘は渡された乱数で引き元の戦闘の乱数は進めない()
    {
        var original = new ScriptedRandom();
        var battle = MidTurn(original);
        var forkRandom = new ScriptedRandom();
        var fork = battle.Fork(forkRandom);

        fork.EndTurn([]);

        Assert.Equal(0, original.Calls);
        Assert.Equal(DrawCount, forkRandom.Calls);
    }

    [Fact]
    public void 写した戦闘で引いたマナのIDは元の戦闘のIDと重ならない()
    {
        var battle = MidTurn();
        var ids = battle.Hero.AvailableMana.Concat(battle.Enemy.Pool).Select(m => m.Id).ToArray();
        var fork = battle.Fork(new ScriptedRandom());

        fork.EndTurn([]);

        Assert.DoesNotContain(fork.Enemy.AvailableMana.Where(m => !m.IsCarried), m => ids.Contains(m.Id));
    }

    [Fact]
    public void 決着した戦闘を写すと写しも決着している()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Red] },
            Enemy = new() { Hp = 6 },
        }.Build();
        battle.Play(new(TestCards.Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        var fork = battle.Fork(new ScriptedRandom());

        Assert.Equal(Side.Hero, fork.Winner);
    }
}
