using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Text;

/// <summary>陣営の特性の表示用の文。数値は特性のパラメータから作る。</summary>
public static class TraitText
{
    /// <summary>特性の名前。</summary>
    /// <exception cref="NotSupportedException">名前を作れない特性の場合。</exception>
    public static string Name(ICombatantTrait trait)
    {
        ArgumentNullException.ThrowIfNull(trait);
        return trait switch
        {
            RoyalCommandTrait => "王の号令",
            _ => throw new NotSupportedException($"{trait.GetType().Name} の名前は作れません。"),
        };
    }

    /// <summary>特性の効果の短い文。</summary>
    /// <exception cref="NotSupportedException">文を作れない特性の場合。</exception>
    public static string Describe(ICombatantTrait trait)
    {
        ArgumentNullException.ThrowIfNull(trait);
        return trait switch
        {
            RoyalCommandTrait t => $"防御カードの後、最初の攻撃カードでバリア{t.Barrier}（1ターン1回）",
            _ => throw new NotSupportedException($"{trait.GetType().Name} の文は作れません。"),
        };
    }

    /// <summary>特性の今の自ターンでの状態の短い文。状態を持たない特性は null。</summary>
    public static string? State(ICombatantTrait trait, Combatant owner)
    {
        ArgumentNullException.ThrowIfNull(trait);
        ArgumentNullException.ThrowIfNull(owner);
        return trait switch
        {
            RoyalCommandTrait t => t.StateOf(owner) switch
            {
                RoyalCommandState.Waiting => "防御カード待ち",
                RoyalCommandState.Ready => "次の攻撃カードで発動",
                RoyalCommandState.Triggered => "このターンは発動済み",
                var state => throw new ArgumentOutOfRangeException(nameof(trait), state, null),
            },
            _ => null,
        };
    }
}
