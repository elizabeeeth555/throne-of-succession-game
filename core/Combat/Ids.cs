using System.Text.RegularExpressions;

namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カードの種類ID。表示名とは別の英小文字のスネークケース（例：<c>heavy_blow</c>）で、表示名を直してもセーブが壊れないよう不変に保つ。
/// 英小文字で始まり、英小文字・数字の語を <c>_</c> 1個でつないだ形だけを受け付ける（連続・末尾の <c>_</c> や改行は不可）。
/// </summary>
public readonly record struct CardId
{
    public CardId(string value)
    {
        ArgumentNullException.ThrowIfNull(value);
        if (!IdFormat.IsSnakeCase(value))
        {
            throw new ArgumentException($"種類IDは英小文字で始まり、英小文字・数字の語を_1個でつないだ形です：{value}", nameof(value));
        }

        Value = value;
    }

    public string Value { get; }

    public override string ToString() => Value;
}

/// <summary>
/// 敵1種類のID。表示名とは別の不変の値で、固有行動のID（<see cref="EnemyActionId"/>）の前半にも使う（例：<c>soot_blade_sentry</c>）。
/// 書式は <see cref="CardId"/> と同じ（英小文字で始まり、英小文字・数字の語を <c>_</c> 1個でつなぐ）。
/// </summary>
public readonly record struct EnemyId
{
    public EnemyId(string value)
    {
        ArgumentNullException.ThrowIfNull(value);
        if (!IdFormat.IsSnakeCase(value))
        {
            throw new ArgumentException($"敵のIDは英小文字で始まり、英小文字・数字の語を_1個でつないだ形です：{value}", nameof(value));
        }

        Value = value;
    }

    public string Value { get; }

    public override string ToString() => Value;
}

/// <summary>
/// 敵の固有行動のID。敵ごとに付けるので、敵のIDと行動の名前を <c>.</c> でつないだ形（例：<c>soot_blade_sentry.strike</c>）にする。
/// 両側とも <see cref="CardId"/> と同じ書式（英小文字で始まり、英小文字・数字の語を <c>_</c> 1個でつなぐ）。
/// </summary>
public readonly partial record struct EnemyActionId
{
    public EnemyActionId(string value)
    {
        ArgumentNullException.ThrowIfNull(value);
        if (!Format().IsMatch(value))
        {
            throw new ArgumentException($"固有行動のIDは「敵のID.行動の名前」の形で、どちらも英小文字で始まり、英小文字・数字の語を_1個でつないだ形です：{value}", nameof(value));
        }

        Value = value;
    }

    public string Value { get; }

    public override string ToString() => Value;

    /// <summary>この固有行動が、その敵のものか（IDの前半が敵のIDと同じか）。</summary>
    public bool BelongsTo(EnemyId enemy) => Value is not null && enemy.Value is not null && Value.StartsWith(enemy.Value + ".", StringComparison.Ordinal);

    [GeneratedRegex(@"\A[a-z][a-z0-9]*(?:_[a-z0-9]+)*\.[a-z][a-z0-9]*(?:_[a-z0-9]+)*\z")]
    private static partial Regex Format();
}

/// <summary>
/// 待機効果の識別キー（M4-BAT-004「同名の待機効果」の「名前」）。カードIDから機械的には作らず、効果ごとに手で付ける（例：<c>basic_support</c>・<c>parry_watch</c>）。
/// 書式は <see cref="CardId"/> と同じ（英小文字で始まり、英小文字・数字の語を <c>_</c> 1個でつなぐ）。
/// </summary>
public readonly record struct PendingEffectKey
{
    public PendingEffectKey(string value)
    {
        ArgumentNullException.ThrowIfNull(value);
        if (!IdFormat.IsSnakeCase(value))
        {
            throw new ArgumentException($"待機効果のキーは英小文字で始まり、英小文字・数字の語を_1個でつないだ形です：{value}", nameof(value));
        }

        Value = value;
    }

    public string Value { get; }

    public override string ToString() => Value;
}

/// <summary>種類ID・キーに共通の書式。</summary>
internal static partial class IdFormat
{
    /// <summary>英小文字で始まり、英小文字・数字の語を <c>_</c> 1個でつないだ形か（連続・末尾の <c>_</c> や改行は不可）。</summary>
    public static bool IsSnakeCase(string value) => SnakeCase().IsMatch(value);

    // $ は末尾の改行の直前にもマッチするので、文字列全体を \A … \z で囲む。
    [GeneratedRegex(@"\A[a-z][a-z0-9]*(?:_[a-z0-9]+)*\z")]
    private static partial Regex SnakeCase();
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
