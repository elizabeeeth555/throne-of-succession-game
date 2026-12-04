using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 固有行動（M4-BAT-001「通常敵・エリートは固有行動」、M4-ENEMY-001「マナが許す限り同じ行動を反復可能」）
public class EnemyActionTests
{
    private static readonly EnemyAction RedDamage6 =
        new(new EnemyActionId("test_enemy.red_damage6"), CardKind.Attack, [CostSlot.Red], new DamageAndBarrierEffect(6, 0));

    private static readonly EnemyAction BlueBarrier3 =
        new(new EnemyActionId("test_enemy.blue_barrier3"), CardKind.Defense, [CostSlot.Blue], new ActionEffect(context => context.GainBarrier(3)));

    /// <summary>固有行動を持つ敵の自ターンの途中（抽選2・プール上限0）から始める。</summary>
    private static Battle CreateEnemyTurn(params ManaColor[] available) =>
        new BattleStateBuilder
        {
            Enemy = new() { Hand = [RedDamage6, BlueBarrier3], DrawCount = 2, MaxPoolSize = 0, Available = available },
            ActiveSide = Side.Enemy,
        }.Build();

    [Fact]
    public void 固有行動はマナが許す限り同じ自ターンに何度でも使える()
    {
        var battle = CreateEnemyTurn(ManaColor.Red, ManaColor.Red);
        var red = Ids(battle, ManaColor.Red, ManaColor.Red);

        battle.Play(new(RedDamage6.Id, [red[0]]));
        Assert.True(battle.CanPlay(new(RedDamage6.Id, [red[1]])));
        battle.Play(new(RedDamage6.Id, [red[1]]));

        Assert.Equal(Hp - 12, battle.Hero.Hp);
        Assert.Empty(battle.Enemy.AvailableMana);
        // マナがなくなれば使えない。
        Assert.False(battle.CanPlay(new(RedDamage6.Id, [red[0]])));
    }

    [Fact]
    public void カードは固有行動と違い1個体につき自ターン1回だけ使える()
    {
        var battle = new BattleStateBuilder { Hero = new() { Available = [ManaColor.Red, ManaColor.Red] } }.Build();
        var red = Ids(battle, ManaColor.Red, ManaColor.Red);

        battle.Play(new(Red1Damage6.Id, [red[0]]));

        Assert.False(battle.CanPlay(new(Red1Damage6.Id, [red[1]])));
    }

    [Fact]
    public void 固有行動の使用は使ったものと支払いと本体のダメージを履歴に記録する()
    {
        var battle = CreateEnemyTurn(ManaColor.Red, ManaColor.Blue);
        var red = Ids(battle, ManaColor.Red);
        var blue = Ids(battle, ManaColor.Blue);

        battle.Play(new(RedDamage6.Id, red));
        battle.Play(new(BlueBarrier3.Id, blue));

        var plays = battle.Enemy.TurnRecord.Plays;
        Assert.Equal(2, plays.Count);
        Assert.Same(RedDamage6, plays[0].Used);
        Assert.Equal(CardKind.Attack, plays[0].Kind);
        Assert.Equal(red, plays[0].Paid.Select(m => m.Id));
        Assert.Equal([new DamageResult(0, 6, 0)], plays[0].BodyDamage);
        Assert.Same(BlueBarrier3, plays[1].Used);
        Assert.Equal(CardKind.Defense, plays[1].Kind);
        Assert.Empty(plays[1].BodyDamage);
        Assert.Equal(3, battle.Enemy.TurnRecord.BarrierGained);
        Assert.Equal(3, battle.Enemy.Barrier);
        Assert.Empty(battle.Hero.TurnRecord.Plays);
    }

    [Fact]
    public void 固有行動のダメージの文脈は発生源の陣営と固有行動とその種類を持つ()
    {
        var battle = CreateEnemyTurn(ManaColor.Red);
        var notified = new List<DamageContext>();
        battle.DamageTaken += (context, _, _) => notified.Add(context);

        battle.Play(new(RedDamage6.Id, Ids(battle, ManaColor.Red)));

        var context = Assert.Single(notified);
        Assert.Equal(Side.Enemy, context.Source);
        Assert.Same(RedDamage6, context.SourcePlayable);
        Assert.Equal(CardKind.Attack, context.CardKind);
        Assert.True(context.IsDirect);
    }

    [Fact]
    public void 固有行動の効果には使う陣営が敵として渡る()
    {
        Usage? checkedUsage = null;
        var action = new EnemyAction(new EnemyActionId("test_enemy.record"), CardKind.Support, [CostSlot.Yellow], new UsageRecordingEffect(u => checkedUsage = u));
        var battle = new BattleStateBuilder
        {
            Enemy = new() { Hand = [action], Available = [ManaColor.Yellow] },
            ActiveSide = Side.Enemy,
        }.Build();

        Assert.True(battle.CanPlay(new(action.Id, Ids(battle, ManaColor.Yellow))));

        Assert.NotNull(checkedUsage);
        Assert.Equal(Side.Enemy, checkedUsage.UserSide);
        Assert.Same(battle.Enemy, checkedUsage.User);
        Assert.Same(battle.Hero, checkedUsage.Opponent);
        Assert.Same(action, checkedUsage.Used);
        Assert.False(checkedUsage.Used.IsUpgraded);
    }

    [Fact]
    public void 支払いが合わない固有行動や持っていない固有行動は使えず状態を変えない()
    {
        var battle = CreateEnemyTurn(ManaColor.Blue);
        var blue = Ids(battle, ManaColor.Blue);
        var before = Snapshot(battle);

        Assert.False(battle.CanPlay(new(RedDamage6.Id, blue)));
        Assert.Throws<InvalidOperationException>(() => battle.Play(new(RedDamage6.Id, blue)));
        Assert.False(battle.CanPlay(new(new EnemyActionId("test_enemy.unknown"), blue)));
        // 固有行動を持つ陣営のカードの個体IDや、何も指さない値では使えない。
        Assert.False(battle.CanPlay(new(Red1Damage6.Id, blue)));
        Assert.False(battle.CanPlay(new(default(PlayableId), blue)));

        Assert.Equal(before, Snapshot(battle));
    }

    [Fact]
    public void 手札を持つ陣営は固有行動のIDでは使えない()
    {
        var battle = new BattleStateBuilder { Hero = new() { Available = [ManaColor.Red] } }.Build();

        Assert.False(battle.CanPlay(new(RedDamage6.Id, Ids(battle, ManaColor.Red))));
    }

    [Fact]
    public void 使えるものに同じIDの固有行動があれば戦闘を始められない()
    {
        var duplicated = new EnemyAction(RedDamage6.Id, CardKind.Defense, [CostSlot.Blue], new DamageAndBarrierEffect(0, 3));

        Assert.Throws<ArgumentException>(() =>
            new Battle(Setup(), new CombatantSetup(Hp, [RedDamage6, duplicated], StandardBag, 1, 0), new ScriptedRandom()));
    }

    [Theory]
    [InlineData("soot_blade_sentry.strike")]
    [InlineData("a.b")]
    [InlineData("enemy2.action_3")]
    public void 固有行動のIDは敵のIDと行動の名前をドットでつないだ形を受け付ける(string value)
    {
        Assert.Equal(value, new EnemyActionId(value).Value);
    }

    [Theory]
    [InlineData("strike")]
    [InlineData("soot_blade_sentry.")]
    [InlineData(".strike")]
    [InlineData("a.b.c")]
    [InlineData("Soot.strike")]
    [InlineData("soot__blade.strike")]
    [InlineData("soot.strike_")]
    [InlineData("soot.strike\n")]
    [InlineData("")]
    public void 固有行動のIDは書式に合わない値を拒否する(string value)
    {
        Assert.Throws<ArgumentException>(() => new EnemyActionId(value));
    }

    [Fact]
    public void 固有行動はIDと種類と効果が必要()
    {
        var effect = new DamageAndBarrierEffect(1, 0);

        Assert.Throws<ArgumentException>(() => new EnemyAction(default, CardKind.Attack, [CostSlot.Red], effect));
        Assert.Throws<ArgumentOutOfRangeException>(() => new EnemyAction(RedDamage6.Id, (CardKind)99, [CostSlot.Red], effect));
        Assert.Throws<ArgumentNullException>(() => new EnemyAction(RedDamage6.Id, CardKind.Attack, null!, effect));
        Assert.Throws<ArgumentNullException>(() => new EnemyAction(RedDamage6.Id, CardKind.Attack, [CostSlot.Red], null!));
        Assert.Throws<ArgumentException>(() => new PlayableId(default(EnemyActionId)));
    }

    [Fact]
    public void 固有行動のコストはキャストしても書き換えられない()
    {
        Assert.Throws<NotSupportedException>(() => ((IList<CostSlot>)RedDamage6.Cost).Clear());
    }

    /// <summary>合法性の判定で受け取った使用の内容を渡す効果。</summary>
    private sealed class UsageRecordingEffect(Action<Usage> onCheck) : ICardEffect
    {
        public string? FindError(Usage usage)
        {
            onCheck(usage);
            return null;
        }

        public void Resolve(Usage usage, EffectContext context)
        {
        }
    }
}
