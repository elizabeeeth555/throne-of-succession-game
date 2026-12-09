using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;

namespace ThroneOfSuccession.Content.Text;

/// <summary>刻印の表示用の短い文（M4-INS-001・M4-RUN-001）。「同調（赤）：即時通常ダメージ1」の形。</summary>
public static class InscriptionText
{
    private static readonly Dictionary<InscriptionConditionId, string> Conditions = new()
    {
        [HeroLoadout.Attunement] = "同調",
    };

    private static readonly Dictionary<InscriptionEffectId, string> Effects = new()
    {
        [HeroLoadout.StarterDamage] = "即時通常ダメージ1",
        [HeroLoadout.StarterBarrier] = "バリア1",
        [HeroLoadout.StarterNextCardBonus] = "次カードの正のダメージ／バリア1加算",
    };

    /// <summary>刻印の条件・効果がどちらも文を持つか（<see cref="Describe"/> で出せるか）。</summary>
    public static bool CanDescribe(Inscription inscription)
    {
        ArgumentNullException.ThrowIfNull(inscription);
        return Conditions.ContainsKey(inscription.Condition) && Effects.ContainsKey(inscription.Effect);
    }

    /// <exception cref="NotSupportedException">文を持たない条件・効果の場合。</exception>
    public static string Describe(Inscription inscription)
    {
        ArgumentNullException.ThrowIfNull(inscription);
        var condition = Conditions.TryGetValue(inscription.Condition, out var c)
            ? c
            : throw new NotSupportedException($"刻印の条件 {inscription.Condition} の文はありません。");
        var effect = Effects.TryGetValue(inscription.Effect, out var e)
            ? e
            : throw new NotSupportedException($"刻印の効果 {inscription.Effect} の文はありません。");
        var color = inscription.ConditionColor is { } value ? $"（{ColorName(value)}）" : "";
        return $"{condition}{color}：{effect}";
    }

    private static string ColorName(ManaColor color) => color switch
    {
        ManaColor.Red => "赤",
        ManaColor.Blue => "青",
        ManaColor.Yellow => "黄",
        _ => throw new ArgumentOutOfRangeException(nameof(color), color, null),
    };
}
