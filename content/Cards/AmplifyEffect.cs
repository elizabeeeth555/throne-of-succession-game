using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>
/// 増幅（M4-CARD-001。初代王のデッキはその通常版。M4-ENEMY-003）：黄＋任意1を異なる実マナ2個で支払い、
/// 次の正の直接ダメージの基礎値に倍率をかける待機効果（<see cref="AmplifyPending"/>）だけを付ける。即時効果は持たない。
/// 未消費の増幅が残っている間は使えない（二重付与しない。M4-BAT-004）。基本補助とは別名の待機効果なので併用できる。
/// </summary>
public sealed class AmplifyEffect : IPendingEffectSource
{
    /// <param name="multiplierPercent">次の正の直接ダメージの基礎値にかける倍率（百分率。通常, 強化後）。</param>
    public AmplifyEffect(Upgradable<int> multiplierPercent)
    {
        if (multiplierPercent.Normal < 0 || multiplierPercent.Upgraded < 0)
        {
            throw new ArgumentOutOfRangeException(nameof(multiplierPercent), multiplierPercent, "負の値は指定できません。");
        }

        MultiplierPercent = multiplierPercent;
    }

    /// <summary>次の正の直接ダメージの基礎値にかける倍率（百分率。150 なら1.5倍）。</summary>
    public Upgradable<int> MultiplierPercent { get; }

    public PendingEffectKey PendingEffectKey => PendingEffectKeys.Amplify;

    public bool HasImmediateEffect => false;

    public string? FindError(Usage usage) =>
        usage.Choice is null ? null : "選択を受け付けません。";

    public void Resolve(Usage usage, EffectContext context) =>
        context.AddPendingEffect(new AmplifyPending(MultiplierPercent.Get(usage.Used.IsUpgraded)));
}

/// <summary>
/// 増幅の待機効果（M4-CARD-001・M2-014）：持ち主の次のカード・固有行動の本体が出す、基礎値が正の直接ダメージ1件の基礎値に
/// <see cref="MultiplierPercent"/> をかける（倍率の段。端数は切り捨て。加算型の強化はその後に足す。M4-BAT-004）。
/// バリアは対象外で、ダメージのないカードでは消費しない。かけた直後に消費する。
/// 付けた自ターンから持ち主の次の自ターン終了まで有効で、使い切らなければそこで失効する。
/// </summary>
/// <param name="MultiplierPercent">かける倍率（百分率）。</param>
public sealed record AmplifyPending(int MultiplierPercent) : PendingEffect
{
    public override PendingEffectKey Key => PendingEffectKeys.Amplify;

    public override PendingEffectExpiry Expiry => PendingEffectExpiry.OwnerNextTurnEnd;

    public override OutgoingModification ModifyOutgoing(OutgoingValue value) =>
        value is { Kind: OutgoingValueKind.Damage, Body: not null, BaseAmount: > 0, Damage.IsDirect: true }
            ? new(Addition: 0, Consume: true, MultiplierPercent)
            : OutgoingModification.None;
}
