namespace ThroneOfSuccession.Core.Combat;

/// <summary>カード・固有行動の種類。使用時の分岐や実際に与えた効果によらず、カード・固有行動ごとに固定（M4-BAT-004）。</summary>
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
/// カード1種類の定義。戦闘で使う1枚（<see cref="CardInstance"/>）はこれを参照する。
/// 具体的なカードは戦闘の共通土台には持たず、呼び出し側（カタログ・テスト）が定義して渡す。
/// 通常強化ではコスト・種類・流派を変えない（M4-CARD-001）。強化で変わる数値は効果のパラメータとして効果が持つ。
/// </summary>
public sealed class CardDefinition
{
    /// <param name="id">表示名とは別の、セーブなどで使う不変の種類ID。</param>
    /// <param name="name">表示・記録用の名前（強化の記号は含めない）。</param>
    /// <param name="kind">種類。</param>
    /// <param name="style">流派。</param>
    /// <param name="cost">印字コスト（左から右の順）。</param>
    /// <param name="effect">カードの効果。</param>
    public CardDefinition(
        CardId id,
        string name,
        CardKind kind,
        CardStyle style,
        IEnumerable<CostSlot> cost,
        ICardEffect effect)
    {
        if (id == default)
        {
            throw new ArgumentException("種類IDが指定されていません。", nameof(id));
        }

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
        ArgumentNullException.ThrowIfNull(effect);

        Id = id;
        Name = name;
        Kind = kind;
        Style = style;
        // 内部の配列をキャストで書き換えられないよう、読み取り専用のビューで公開する。
        Cost = Array.AsReadOnly(cost.ToArray());
        Effect = effect;
    }

    public CardId Id { get; }

    public string Name { get; }

    public CardKind Kind { get; }

    public CardStyle Style { get; }

    /// <summary>印字コスト。支払いはこの順（左から右）に1枠1個の実マナを割り当てる。強化しても変わらない。</summary>
    public IReadOnlyList<CostSlot> Cost { get; }

    /// <summary>カードの効果。強化で変わる数値は効果が持ち、解決時に個体の「強化済みか」で選ぶ。</summary>
    public ICardEffect Effect { get; }
}
