using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Run;

/// <summary>
/// ランの恒久袋のマナ1個（個体）のID。戦闘中の実マナのID（<see cref="ManaId"/>）とは別で、ランの中で一意。
/// </summary>
public readonly record struct PermanentManaId(int Value)
{
    public override string ToString() => Value.ToString();
}

/// <summary>
/// 刻印の条件のID（M4-INS-001。例：同調）。表示名とは別の不変の値で、書式は <see cref="CardId"/> と同じ。
/// </summary>
public readonly record struct InscriptionConditionId
{
    public InscriptionConditionId(string value)
    {
        ArgumentNullException.ThrowIfNull(value);
        if (!IdFormat.IsSnakeCase(value))
        {
            throw new ArgumentException($"刻印の条件のIDは英小文字で始まり、英小文字・数字の語を_1個でつないだ形です：{value}", nameof(value));
        }

        Value = value;
    }

    public string Value { get; }

    public override string ToString() => Value;
}

/// <summary>
/// 刻印の効果のID（M4-INS-001。例：追撃、初期刻印の専用弱効果）。表示名とは別の不変の値で、書式は <see cref="CardId"/> と同じ。
/// </summary>
public readonly record struct InscriptionEffectId
{
    public InscriptionEffectId(string value)
    {
        ArgumentNullException.ThrowIfNull(value);
        if (!IdFormat.IsSnakeCase(value))
        {
            throw new ArgumentException($"刻印の効果のIDは英小文字で始まり、英小文字・数字の語を_1個でつないだ形です：{value}", nameof(value));
        }

        Value = value;
    }

    public string Value { get; }

    public override string ToString() => Value;
}
