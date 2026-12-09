using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>基本補助（M4-CARD-001）：次のカードの正のダメージ・バリアに加算する待機効果（<see cref="BasicSupportPending"/>）だけを付ける。</summary>
public sealed class BasicSupportEffect : NextCardBonusEffect
{
    /// <param name="bonus">次のカードの正のダメージ・バリアに足す量（通常, 強化後）。</param>
    public BasicSupportEffect(Upgradable<int> bonus)
        : base(bonus)
    {
    }

    public override PendingEffectKey PendingEffectKey => PendingEffectKeys.BasicSupport;

    private protected override NextCardBonusPending CreatePending(int bonus) => new BasicSupportPending(bonus);
}

/// <summary>基本補助の待機効果。</summary>
/// <param name="Bonus">足す量（付けたカードが強化済みかで決まった値）。</param>
public sealed record BasicSupportPending(int Bonus) : NextCardBonusPending(Bonus)
{
    public override PendingEffectKey Key => PendingEffectKeys.BasicSupport;
}
