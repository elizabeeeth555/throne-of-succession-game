using System.Text.RegularExpressions;

namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カードの種類ID。表示名とは別の英小文字のスネークケース（例：<c>heavy_blow</c>）で、表示名を直してもセーブが壊れないよう不変に保つ。
/// </summary>
public readonly partial record struct CardId
{
    public CardId(string value)
    {
        ArgumentNullException.ThrowIfNull(value);
        if (!Format().IsMatch(value))
        {
            throw new ArgumentException($"種類IDは英小文字で始まる英小文字・数字・_の並びです：{value}", nameof(value));
        }

        Value = value;
    }

    public string Value { get; }

    public override string ToString() => Value;

    [GeneratedRegex("^[a-z][a-z0-9_]*$")]
    private static partial Regex Format();
}

/// <summary>所持するカード1枚（個体）のID。マナなどほかのIDと取り違えないよう専用の型で包む。</summary>
public readonly record struct CardInstanceId(int Value)
{
    public override string ToString() => Value.ToString();
}

/// <summary>戦闘中の実マナ1個のID。戦闘内で一意で、同じ色でも個体を区別する。</summary>
public readonly record struct ManaId(int Value)
{
    public override string ToString() => Value.ToString();
}
