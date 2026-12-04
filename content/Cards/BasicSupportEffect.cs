using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>
/// 基本補助（M4-CARD-001）：即時効果を持たず、次のカードの正のダメージ・バリアに加算する待機効果（<see cref="BasicSupportPending"/>）だけを付ける。
/// 同名の待機効果が残っている間は使えない（M4-BAT-004）。
/// </summary>
public sealed class BasicSupportEffect : IPendingEffectSource
{
    /// <param name="bonus">次のカードの正のダメージ・バリアに足す量（通常, 強化後）。</param>
    public BasicSupportEffect(Upgradable<int> bonus)
    {
        if (bonus.Normal < 0 || bonus.Upgraded < 0)
        {
            throw new ArgumentOutOfRangeException(nameof(bonus), bonus, "負の値は指定できません。");
        }

        Bonus = bonus;
    }

    /// <summary>次のカードの正のダメージ・バリアに足す量。</summary>
    public Upgradable<int> Bonus { get; }

    public PendingEffectKey PendingEffectKey => PendingEffectKeys.BasicSupport;

    public bool HasImmediateEffect => false;

    public string? FindError(Usage usage) =>
        usage.Choice is null ? null : "選択を受け付けません。";

    public void Resolve(Usage usage, EffectContext context) =>
        context.AddPendingEffect(new BasicSupportPending(Bonus.Get(usage.Used.IsUpgraded)));
}

/// <summary>
/// 基本補助の待機効果：持ち主の次のカード1枚の本体が出す正のダメージ・バリアに <see cref="Bonus"/> を足す（加算の段）。
/// 値を出したかによらず、次のカード1枚の解決で消費する。使わなければ持ち主の次の自ターン開始で失効する。
/// </summary>
/// <param name="Bonus">足す量（付けたカードが強化済みかで決まった値）。</param>
public sealed record BasicSupportPending(int Bonus) : PendingEffect
{
    public override PendingEffectKey Key => PendingEffectKeys.BasicSupport;

    public override PendingEffectExpiry Expiry => PendingEffectExpiry.OwnerNextTurnStart;

    // 消費は使用の解決後に IsConsumedBy で行うので、ここでは消費しない（同じカードのダメージとバリアの両方に足すため）。
    public override OutgoingModification ModifyOutgoing(OutgoingValue value) =>
        value.Body is not null && value.BaseAmount > 0 ? new(Bonus, Consume: false) : OutgoingModification.None;

    public override bool IsConsumedBy(Usage usage) => true;
}
