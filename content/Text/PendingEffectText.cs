using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Text;

/// <summary>待機効果の表示用の短い名前。</summary>
public static class PendingEffectText
{
    /// <summary>待機効果欄に出す短い名前。</summary>
    /// <exception cref="NotSupportedException">名前を作れない待機効果の場合。</exception>
    public static string Describe(PendingEffect effect)
    {
        ArgumentNullException.ThrowIfNull(effect);
        return effect switch
        {
            BasicSupportPending => "基本補助",
            AmplifyPending => "増幅",
            ParryWatchPending => "受け流しの監視",
            ParryExtraDrawPending => "受け流しの追加抽選",
            _ => throw new NotSupportedException($"{effect.GetType().Name} の名前は作れません。"),
        };
    }
}
