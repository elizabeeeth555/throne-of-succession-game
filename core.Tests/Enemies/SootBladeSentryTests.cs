using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;

namespace ThroneOfSuccession.Core.Tests.Enemies;

// 煤刃の衛兵（M4-ENEMY-001）
public class SootBladeSentryTests
{
    private static readonly EnemyDefinition Sentry = EnemyCatalog.SootBladeSentry;

    private static EnemyAction Action(string id) =>
        Sentry.Setup.Playables.OfType<EnemyAction>().Single(a => a.Id == new EnemyActionId(id));

    /// <summary>衛兵の自ターンの途中（使えるマナを指定）から始める。英雄はテスト用の手札で、HPは40。</summary>
    private static Battle CreateSentryTurn(params ManaColor[] available)
    {
        var setup = Sentry.Setup;
        return new BattleStateBuilder
        {
            Enemy = new()
            {
                Hp = setup.Hp,
                Hand = setup.Playables,
                BagComposition = setup.BagComposition,
                DrawCount = setup.DrawCount,
                MaxPoolSize = setup.MaxPoolSize,
                Available = available,
            },
            ActiveSide = Side.Enemy,
        }.Build();
    }

    // 期待値はSPECの表（M4-ENEMY-001）から独立に書く。
    [Fact]
    public void 衛兵の値はSPECどおり()
    {
        var setup = Sentry.Setup;

        Assert.Equal("煤刃の衛兵", Sentry.Name);
        Assert.Equal(23, setup.Hp);
        Assert.Equal(
            [ManaColor.Red, ManaColor.Red, ManaColor.Blue, ManaColor.Blue],
            setup.BagComposition.Order());
        Assert.Equal(1, setup.DrawCount);
        Assert.Equal(0, setup.MaxPoolSize);
        Assert.Equal(2, setup.Playables.Count);
        Assert.All(setup.Playables, p => Assert.IsType<EnemyAction>(p));
    }

    [Theory]
    [InlineData("soot_blade_sentry.strike", CardKind.Attack, CostSlot.Red, ManaColor.Red, 6, 0)]
    [InlineData("soot_blade_sentry.guard", CardKind.Defense, CostSlot.Blue, ManaColor.Blue, 0, 3)]
    public void 衛兵の固有行動はSPECどおりのコストと種類と効果を持つ(
        string id, CardKind kind, CostSlot cost, ManaColor pay, int damage, int barrier)
    {
        var action = Action(id);
        Assert.Equal(kind, action.Kind);
        Assert.Equal([cost], action.Cost);
        Assert.Equal(UsageLimit.Repeatable, action.UsageLimit);

        // 固有行動の数値は効果が持つので、実際に使って英雄のHPと衛兵のバリアの増減で確かめる。
        var battle = CreateSentryTurn(pay);
        battle.Play(new(action.Id, [battle.Enemy.AvailableMana.Single().Id]));

        Assert.Equal(CombatTestSupport.Hp - damage, battle.Hero.Hp);
        Assert.Equal(barrier, battle.Enemy.Barrier);
    }

    [Fact]
    public void 衛兵の固有行動は本体の直接ダメージとして通常どおりバリアに吸収される()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Barrier = 4 },
            Enemy = new() { Hand = Sentry.Setup.Playables, DrawCount = 1, MaxPoolSize = 0, Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();

        battle.Play(new(Action("soot_blade_sentry.strike").Id, [battle.Enemy.AvailableMana.Single().Id]));

        Assert.Equal(0, battle.Hero.Barrier);
        Assert.Equal(CombatTestSupport.Hp - 2, battle.Hero.Hp);
        Assert.Equal([new DamageResult(4, 2, 0)], Assert.Single(battle.Enemy.TurnRecord.Plays).BodyDamage);
    }

    // 煤刃の衛兵は合法な行動があれば必ず使う（M4-ENEMY-001）。
    [Theory]
    [InlineData(ManaColor.Red, "soot_blade_sentry.strike")]
    [InlineData(ManaColor.Blue, "soot_blade_sentry.guard")]
    public void 合法な行動があれば必ずそれを選ぶ(ManaColor drawn, string expected)
    {
        var battle = CreateSentryTurn(drawn);
        var before = CombatTestSupport.Snapshot(battle);

        var request = Sentry.Strategy.ChooseNextPlay(battle);

        Assert.NotNull(request);
        Assert.Equal(new PlayableId(new EnemyActionId(expected)), request.Playable);
        Assert.Equal([battle.Enemy.AvailableMana.Single().Id], request.Payment);
        Assert.Null(request.Choice);
        Assert.True(battle.CanPlay(request));
        // 選ぶだけでは状態を変えない。
        Assert.Equal(before, CombatTestSupport.Snapshot(battle));
    }

    [Fact]
    public void 合法な行動がなければ無理に行動しない()
    {
        // 衛兵の袋に黄はないが、どの色でも合う行動がなければ選ばないことを確かめる。
        var battle = CreateSentryTurn(ManaColor.Yellow);

        Assert.Null(Sentry.Strategy.ChooseNextPlay(battle));
    }

    [Fact]
    public void 行動してマナがなくなれば次は選ばず何も保存しない()
    {
        var battle = CreateSentryTurn(ManaColor.Red);

        battle.Play(Sentry.Strategy.ChooseNextPlay(battle)!);

        Assert.Null(Sentry.Strategy.ChooseNextPlay(battle));
        Assert.Empty(Sentry.Strategy.ChoosePoolSaves(battle));
    }

    [Fact]
    public void 決着した戦闘では行動を選ばない()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hp = 6 },
            Enemy = new() { Hand = Sentry.Setup.Playables, DrawCount = 1, MaxPoolSize = 0, Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();
        battle.Play(Sentry.Strategy.ChooseNextPlay(battle)!);

        Assert.Equal(Side.Enemy, battle.Winner);
        Assert.Null(Sentry.Strategy.ChooseNextPlay(battle));
    }
}
