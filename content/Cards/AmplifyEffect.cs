using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>
/// 増幅（王のデッキの通常版。M4-ENEMY-003・CARD-005）：黄＋任意1を異なる実マナ2個で支払い、
/// 次のカード1枚の正のダメージ・バリアに加算する待機効果（<see cref="AmplifyPending"/>）だけを付ける。値0への付与はしない。
/// 未使用なら持ち主の次の自ターン開始で失効する（BAT-006）。基本補助とは別名の待機効果なので併用できる（M4-BAT-004）。
/// </summary>
public sealed class AmplifyEffect : NextCardBonusEffect
{
    /// <param name="bonus">次のカードの正のダメージ・バリアに足す量（通常, 強化後）。</param>
    public AmplifyEffect(Upgradable<int> bonus)
        : base(bonus)
    {
    }

    public override PendingEffectKey PendingEffectKey => PendingEffectKeys.Amplify;

    private protected override NextCardBonusPending CreatePending(int bonus) => new AmplifyPending(bonus);
}

/// <summary>増幅の待機効果。</summary>
/// <param name="Bonus">足す量。</param>
public sealed record AmplifyPending(int Bonus) : NextCardBonusPending(Bonus)
{
    public override PendingEffectKey Key => PendingEffectKeys.Amplify;
}
