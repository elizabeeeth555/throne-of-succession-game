using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 敵のID（固有行動のIDの前半。表示名とは別の不変の値）
public class EnemyIdTests
{
    [Theory]
    [InlineData("soot_blade_sentry")]
    [InlineData("a1")]
    public void 敵のIDは種類IDと同じ書式(string value)
    {
        Assert.Equal(value, new EnemyId(value).Value);
        Assert.Equal(value, new EnemyId(value).ToString());
    }

    [Theory]
    [InlineData("")]
    [InlineData("Soot")]
    [InlineData("soot-blade")]
    [InlineData("soot_blade_sentry.strike")]
    [InlineData("煤刃の衛兵")]
    [InlineData("soot\n")]
    public void 書式に合わない文字列は例外(string value)
    {
        Assert.Throws<ArgumentException>(() => new EnemyId(value));
    }

    [Theory]
    [InlineData("soot_blade_sentry.strike", "soot_blade_sentry", true)]
    [InlineData("soot_blade_sentry.strike", "soot_blade", false)]
    [InlineData("soot_blade.sentry_strike", "soot_blade_sentry", false)]
    public void 固有行動のIDの前半が敵のIDか(string actionId, string enemyId, bool expected)
    {
        Assert.Equal(expected, new EnemyActionId(actionId).BelongsTo(new EnemyId(enemyId)));
    }
}
