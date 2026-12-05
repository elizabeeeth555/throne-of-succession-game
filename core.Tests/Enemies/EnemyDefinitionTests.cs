using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Enemies;

// 敵の定義（M4-ENEMY-001）
public class EnemyDefinitionTests
{
    private static readonly EnemyAction Strike =
        new(new EnemyActionId("test_enemy.strike"), CardKind.Attack, [CostSlot.Red], new FixedEffect((6, 6), default));

    private static CombatantSetup Setup(params Playable[] playables) => new(10, playables, [ManaColor.Red], DrawCount: 1, MaxPoolSize: 0);

    [Fact]
    public void 敵のIDを持つ()
    {
        var definition = new EnemyDefinition(new EnemyId("test_enemy"), "テストの敵", Setup(Strike), new SootBladeSentryStrategy());

        Assert.Equal(new EnemyId("test_enemy"), definition.Id);
        Assert.Equal("テストの敵", definition.Name);
    }

    [Fact]
    public void 固有行動のIDの前半が敵のIDでなければ例外()
    {
        Assert.Throws<ArgumentException>(() => new EnemyDefinition(new EnemyId("other_enemy"), "テストの敵", Setup(Strike), new SootBladeSentryStrategy()));
    }

    [Fact]
    public void 敵のIDの指定がなければ例外()
    {
        Assert.Throws<ArgumentException>(() => new EnemyDefinition(default, "テストの敵", Setup(Strike), new SootBladeSentryStrategy()));
    }

    [Fact]
    public void 煤刃の衛兵のIDは固有行動のIDの前半と同じ()
    {
        var sentry = EnemyCatalog.SootBladeSentry;

        Assert.Equal(new EnemyId("soot_blade_sentry"), sentry.Id);
        Assert.All(sentry.Setup.Playables.OfType<EnemyAction>(), a => Assert.True(a.Id.BelongsTo(sentry.Id)));
    }
}
