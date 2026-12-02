namespace ThroneOfSuccession.Core.Combat;

/// <summary>カードの種類。使用時の分岐や実際に与えた効果によらず、カードごとに固定（M4-BAT-004）。</summary>
public enum CardKind
{
    Attack,
    Defense,
    Support,
}

/// <summary>カードの流派。種類・コストとは独立した分類（M4-CARD-001）。</summary>
public enum CardStyle
{
    /// <summary>力。</summary>
    Power,

    /// <summary>護。</summary>
    Guard,

    /// <summary>技。</summary>
    Technique,

    /// <summary>共通。</summary>
    Common,
}

/// <summary>
/// 戦闘で使うカード1枚（個体）。具体的なカード名・数値は戦闘の共通土台には持たず、
/// 呼び出し側（試遊段階のデータやテスト）が定義して渡す。
/// </summary>
public sealed class Card
{
    /// <param name="name">表示・記録用の名前。</param>
    /// <param name="kind">種類。</param>
    /// <param name="style">流派。</param>
    /// <param name="cost">印字コスト（左から右の順）。</param>
    /// <param name="directDamage">カード本体が相手に与える直接ダメージ。</param>
    /// <param name="barrier">カード本体で自分が得るバリア。</param>
    public Card(string name, CardKind kind, CardStyle style, IEnumerable<CostSlot> cost, int directDamage, int barrier)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        if (!Enum.IsDefined(kind))
        {
            throw new ArgumentOutOfRangeException(nameof(kind), kind, null);
        }

        if (!Enum.IsDefined(style))
        {
            throw new ArgumentOutOfRangeException(nameof(style), style, null);
        }

        ArgumentNullException.ThrowIfNull(cost);
        ArgumentOutOfRangeException.ThrowIfNegative(directDamage);
        ArgumentOutOfRangeException.ThrowIfNegative(barrier);

        Name = name;
        Kind = kind;
        Style = style;
        // 内部の配列をキャストで書き換えられないよう、読み取り専用のビューで公開する。
        Cost = Array.AsReadOnly(cost.ToArray());
        DirectDamage = directDamage;
        Barrier = barrier;
    }

    public string Name { get; }

    public CardKind Kind { get; }

    public CardStyle Style { get; }

    /// <summary>印字コスト。支払いはこの順（左から右）に1枠1個の実マナを割り当てる。</summary>
    public IReadOnlyList<CostSlot> Cost { get; }

    /// <summary>
    /// カード本体の直接ダメージ。強化マナ・刻印など、カードとは独立した発生源の通常ダメージとは別物として扱う（M4-BAT-003/004）。
    /// </summary>
    public int DirectDamage { get; }

    public int Barrier { get; }
}
