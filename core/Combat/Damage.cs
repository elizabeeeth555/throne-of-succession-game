namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// ダメージの発生源の軸。軽減の軸（<see cref="DamageMitigation"/>）とは別に持つ（M4-BAT-003/004）。
/// </summary>
public enum DamageOrigin
{
    /// <summary>直接：カード本体・固有行動の本体によるダメージ。</summary>
    Direct,

    /// <summary>独立：強化マナ・刻印など、カード本体とは独立した発生源のダメージ。カード直接効果とはみなさない。</summary>
    Independent,
}

/// <summary>
/// ダメージの軽減の軸。発生源の軸（<see cref="DamageOrigin"/>）とは別に持つ。直接ダメージも、普通は通常ダメージとしてバリアで軽減される。
/// </summary>
public enum DamageMitigation
{
    /// <summary>通常：バリアが先に吸収し、残りをHPに与える（M4-BAT-001）。</summary>
    Normal,

    /// <summary>バリア無視：バリアを削らず、全量をHPに与える。</summary>
    IgnoreBarrier,
}

/// <summary>
/// ダメージ1件の文脈。量と一緒に渡し、計算と、ダメージに反応する効果（受け手）が参照する。
/// </summary>
public sealed record DamageContext
{
    /// <param name="source">ダメージを与える陣営。</param>
    /// <param name="sourcePlayable">発生源の使ったもの（カードの個体・固有行動）。カード・固有行動の効果によらないダメージでは null。</param>
    /// <param name="origin">直接か独立か。</param>
    /// <param name="mitigation">軽減の種類。</param>
    /// <param name="piercing">
    /// 通常ダメージのうち、バリアに吸収されずにHPへ通す最大量。実際に通るのは、無効化の後の量を超えない分（総量は増やさない）。
    /// バリア無視のダメージは全量が通るので、指定できない（0にする）。
    /// </param>
    /// <exception cref="ArgumentOutOfRangeException">列挙値が範囲外、貫通量が負の場合。</exception>
    /// <exception cref="ArgumentException">バリア無視のダメージに貫通量を指定した場合。</exception>
    public DamageContext(Side source, Playable? sourcePlayable, DamageOrigin origin, DamageMitigation mitigation, int piercing)
    {
        if (!Enum.IsDefined(source))
        {
            throw new ArgumentOutOfRangeException(nameof(source), source, null);
        }

        if (!Enum.IsDefined(origin))
        {
            throw new ArgumentOutOfRangeException(nameof(origin), origin, null);
        }

        if (!Enum.IsDefined(mitigation))
        {
            throw new ArgumentOutOfRangeException(nameof(mitigation), mitigation, null);
        }

        ArgumentOutOfRangeException.ThrowIfNegative(piercing);
        if (mitigation == DamageMitigation.IgnoreBarrier && piercing > 0)
        {
            throw new ArgumentException("バリア無視のダメージには貫通量を指定できません。", nameof(piercing));
        }

        Source = source;
        SourcePlayable = sourcePlayable;
        Origin = origin;
        Mitigation = mitigation;
        Piercing = piercing;
    }

    public Side Source { get; }

    /// <summary>発生源の使ったもの（カードの個体・固有行動）。カード・固有行動の効果によらないダメージでは null。</summary>
    public Playable? SourcePlayable { get; }

    /// <summary>
    /// 発生源の使ったものの種類。カード・固有行動の効果によらないダメージでは null。
    /// 実際に与えた効果ではなく、カード・固有行動ごとに固定の種類（M4-BAT-004）。
    /// </summary>
    public CardKind? CardKind => SourcePlayable?.Kind;

    public DamageOrigin Origin { get; }

    /// <summary>直接ダメージか（<see cref="DamageOrigin.Direct"/>）。</summary>
    public bool IsDirect => Origin == DamageOrigin.Direct;

    /// <summary>
    /// 直接攻撃か：使ったもの（カード本体・固有行動の本体）からの直接ダメージ。直接ダメージ（<see cref="IsDirect"/>）とは別の条件で、
    /// 受け流し（M4-CARD-001「直接攻撃を1以上吸収」）など直接攻撃に反応する効果はこれを見る。爆弾・強化マナ・刻印などは含めない（M4-BAT-003）。
    /// 実際に与えた効果の種類（攻撃／防御／補助）には関わらない。攻撃カードかどうかを見る効果は <see cref="CardKind"/> で別に判定する。
    /// </summary>
    public bool IsDirectAttack => IsDirect && SourcePlayable is not null;

    public DamageMitigation Mitigation { get; }

    public int Piercing { get; }
}

/// <summary>ダメージ1件を適用した結果。</summary>
/// <param name="BarrierDamage">バリアを削った量。</param>
/// <param name="HpDamage">HPを削った量。HPが0未満にならない分だけ数える。</param>
/// <param name="Nullified">無効化された量。</param>
public readonly record struct DamageResult(int BarrierDamage, int HpDamage, int Nullified);
