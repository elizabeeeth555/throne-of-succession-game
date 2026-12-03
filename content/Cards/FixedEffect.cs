using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>
/// 数値だけのカードの共通効果：相手に直接・通常のダメージを与え、自分がバリアを得る（0の値は適用しない）。固有の選択も、固有の合法性の条件も持たない。
/// </summary>
public sealed class FixedEffect : ICardEffect
{
    /// <param name="damage">相手に与える直接ダメージ（通常, 強化後）。</param>
    /// <param name="barrier">自分が得るバリア（通常, 強化後）。</param>
    public FixedEffect(Upgradable<int> damage, Upgradable<int> barrier)
    {
        ThrowIfNegative(damage, nameof(damage));
        ThrowIfNegative(barrier, nameof(barrier));
        Damage = damage;
        Barrier = barrier;
    }

    /// <summary>相手に与える直接・通常のダメージ（<see cref="EffectContext.DealDamage"/>）。</summary>
    public Upgradable<int> Damage { get; }

    /// <summary>自分が得るバリア。</summary>
    public Upgradable<int> Barrier { get; }

    public string? FindError(CardPlay play) =>
        play.Choice is null ? null : "このカードは選択を受け付けません。";

    public void Resolve(CardPlay play, EffectContext context)
    {
        // 0の値は適用しない。バリアだけのカードが0のダメージを与えた扱い（履歴・受けたダメージの通知）にならないようにする。
        var upgraded = play.Card.IsUpgraded;
        var damage = Damage.Get(upgraded);
        if (damage > 0)
        {
            context.DealDamage(damage, DamageOrigin.Direct, DamageMitigation.Normal);
        }

        var barrier = Barrier.Get(upgraded);
        if (barrier > 0)
        {
            context.GainBarrier(barrier);
        }
    }

    private static void ThrowIfNegative(Upgradable<int> value, string paramName)
    {
        if (value.Normal < 0 || value.Upgraded < 0)
        {
            throw new ArgumentOutOfRangeException(paramName, value, "負の値は指定できません。");
        }
    }
}
