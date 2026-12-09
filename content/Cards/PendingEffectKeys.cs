using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>カードが付ける待機効果の識別キー（M4-BAT-004「同名の待機効果」）。カードIDとは別に、効果ごとに手で付ける。</summary>
public static class PendingEffectKeys
{
    /// <summary>基本補助：次のカードの正のダメージ・バリアに加算する。</summary>
    public static PendingEffectKey BasicSupport { get; } = new("basic_support");

    /// <summary>増幅：次のカードの正のダメージ・バリアに加算する。基本補助とは別名。</summary>
    public static PendingEffectKey Amplify { get; } = new("amplify");

    /// <summary>受け流し：直後の相手ターンの直接攻撃を監視する。</summary>
    public static PendingEffectKey ParryWatch { get; } = new("parry_watch");

    /// <summary>受け流しの2段目：次の自ターンの追加抽選の権利。監視とは別の効果として、同名の判定に含めない。</summary>
    public static PendingEffectKey ParryExtraDraw { get; } = new("parry_extra_draw");
}
