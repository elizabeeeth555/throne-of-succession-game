using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 敵ターンの進め役（M4-BAT-001「英雄と敵が交互に行動」、M4-ENEMY-001「固有行動はマナが許す限り反復可能」）
public class EnemyTurnTests
{
    private static readonly EnemyAction RedDamage6 =
        new(new EnemyActionId("test_enemy.red_damage6"), CardKind.Attack, [CostSlot.Red], new DamageAndBarrierEffect(6, 0));

    /// <summary>コストのない固有行動。マナが尽きないので、選び方が止まらなければ同じ自ターンに際限なく使える。</summary>
    private static readonly EnemyAction FreeBarrier1 =
        new(new EnemyActionId("test_enemy.free_barrier1"), CardKind.Defense, [], new DamageAndBarrierEffect(0, 1));

    private static Battle CreateEnemyTurn(params ManaColor[] available) =>
        new BattleStateBuilder
        {
            Enemy = new() { Hand = [RedDamage6, FreeBarrier1], DrawCount = 2, MaxPoolSize = 1, Available = available },
            ActiveSide = Side.Enemy,
        }.Build();

    [Fact]
    public void 選び方が使うものを返せば1回使う()
    {
        var battle = CreateEnemyTurn(ManaColor.Red, ManaColor.Blue);
        var red = Ids(battle, ManaColor.Red);
        var strategy = new ScriptedStrategy(new PlayRequest(RedDamage6.Id, red));

        var result = EnemyTurn.Step(battle, strategy);

        var played = Assert.IsType<EnemyPlayed>(result);
        Assert.Same(RedDamage6, played.Record.Used);
        Assert.Equal(red, played.Record.Paid.Select(m => m.Id));
        Assert.Equal(Hp - 6, battle.Hero.Hp);
        Assert.Equal(Side.Enemy, battle.ActiveSide);
    }

    [Fact]
    public void 選び方が使わなければ選んだ保存で自ターンを終える()
    {
        var battle = CreateEnemyTurn(ManaColor.Red, ManaColor.Blue);
        var blue = Ids(battle, ManaColor.Blue);
        var strategy = new ScriptedStrategy { Saves = blue };

        var result = EnemyTurn.Step(battle, strategy);

        Assert.IsType<EnemyTurnEnded>(result);
        Assert.Equal(Side.Hero, battle.ActiveSide);
        Assert.Equal(blue, battle.Enemy.Pool.Select(m => m.Id));
    }

    [Fact]
    public void 使って決着したら決着した状態で使った記録を返す()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hp = 6 },
            Enemy = new() { Hand = [RedDamage6], DrawCount = 1, MaxPoolSize = 0, Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();
        var strategy = new ScriptedStrategy(new PlayRequest(RedDamage6.Id, Ids(battle, ManaColor.Red)));

        var result = EnemyTurn.Step(battle, strategy);

        Assert.IsType<EnemyPlayed>(result);
        Assert.Equal(Side.Enemy, battle.Winner);
    }

    [Fact]
    public void 同じ自ターンの使用が上限に達したらそれ以上は使わず例外にし状態を変えない()
    {
        var battle = CreateEnemyTurn(ManaColor.Red);
        var strategy = new ScriptedStrategy(Enumerable.Repeat(new PlayRequest(FreeBarrier1.Id, []), EnemyTurn.MaxPlaysPerTurn + 1).ToArray());
        for (var i = 0; i < EnemyTurn.MaxPlaysPerTurn; i++)
        {
            Assert.IsType<EnemyPlayed>(EnemyTurn.Step(battle, strategy));
        }

        var before = Snapshot(battle);

        Assert.Throws<InvalidOperationException>(() => EnemyTurn.Step(battle, strategy));
        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(EnemyTurn.MaxPlaysPerTurn, battle.Enemy.TurnRecord.Plays.Count);
    }

    [Fact]
    public void 上限まで使っていても自ターンは終えられる()
    {
        var battle = CreateEnemyTurn(ManaColor.Red);
        var strategy = new ScriptedStrategy(Enumerable.Repeat(new PlayRequest(FreeBarrier1.Id, []), EnemyTurn.MaxPlaysPerTurn).ToArray());
        for (var i = 0; i < EnemyTurn.MaxPlaysPerTurn; i++)
        {
            EnemyTurn.Step(battle, strategy);
        }

        Assert.IsType<EnemyTurnEnded>(EnemyTurn.Step(battle, strategy));
        Assert.Equal(Side.Hero, battle.ActiveSide);
    }

    [Fact]
    public void 上限の値は32()
    {
        // 衛兵は1自ターンに1回、今後の敵もマナの個数で1桁に収まる。上限は止まらない選び方の止め役なので余裕を持たせる（Issue #32 の構造の方針 7-6）。
        Assert.Equal(32, EnemyTurn.MaxPlaysPerTurn);
    }

    [Fact]
    public void 英雄の手番では進めない()
    {
        var battle = new BattleStateBuilder { Hero = new() { Available = [ManaColor.Red] } }.Build();

        Assert.Throws<InvalidOperationException>(() => EnemyTurn.Step(battle, new ScriptedStrategy()));
    }

    [Fact]
    public void 決着後は進めない()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hp = 6 },
            Enemy = new() { Hand = [RedDamage6], DrawCount = 1, MaxPoolSize = 0, Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();
        battle.Play(new(RedDamage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Throws<InvalidOperationException>(() => EnemyTurn.Step(battle, new ScriptedStrategy()));
    }

    /// <summary>決めた順に使うものを返し、使い切ったら使わない（自ターンを終える）選び方。</summary>
    private sealed class ScriptedStrategy(params PlayRequest[] plays) : IEnemyStrategy
    {
        private int _next;

        public IReadOnlyList<ManaId> Saves { get; init; } = [];

        public PlayRequest? ChooseNextPlay(Battle battle) => _next < plays.Length ? plays[_next++] : null;

        public IReadOnlyList<ManaId> ChoosePoolSaves(Battle battle) => Saves;
    }
}
