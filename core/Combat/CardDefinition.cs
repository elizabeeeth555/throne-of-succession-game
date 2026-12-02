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
/// カード1種類の定義。通常値と強化後の値を両方持ち、戦闘で使う1枚（<see cref="CardInstance"/>）はこれを参照する。
/// 具体的なカードは戦闘の共通土台には持たず、呼び出し側（カタログ・テスト）が定義して渡す。
/// 通常強化ではコスト・種類・流派を変えないので、強化で変わるのは数値だけ（M4-CARD-001）。
/// </summary>
public sealed class CardDefinition
{
    /// <param name="id">表示名とは別の、セーブなどで使う不変の種類ID。</param>
    /// <param name="name">表示・記録用の名前（強化の記号は含めない）。</param>
    /// <param name="kind">種類。</param>
    /// <param name="style">流派。</param>
    /// <param name="cost">印字コスト（左から右の順）。</param>
    /// <param name="directDamage">カード本体が相手に与える直接ダメージ（通常, 強化後）。</param>
    /// <param name="barrier">カード本体で自分が得るバリア（通常, 強化後）。</param>
    public CardDefinition(
        CardId id,
        string name,
        CardKind kind,
        CardStyle style,
        IEnumerable<CostSlot> cost,
        Upgradable<int> directDamage,
        Upgradable<int> barrier)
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
        ThrowIfNegative(directDamage, nameof(directDamage));
        ThrowIfNegative(barrier, nameof(barrier));

        Id = id;
        Name = name;
        Kind = kind;
        Style = style;
        // 内部の配列をキャストで書き換えられないよう、読み取り専用のビューで公開する。
        Cost = Array.AsReadOnly(cost.ToArray());
        DirectDamage = directDamage;
        Barrier = barrier;
    }

    public CardId Id { get; }

    public string Name { get; }

    public CardKind Kind { get; }

    public CardStyle Style { get; }

    /// <summary>印字コスト。支払いはこの順（左から右）に1枠1個の実マナを割り当てる。強化しても変わらない。</summary>
    public IReadOnlyList<CostSlot> Cost { get; }

    /// <summary>
    /// カード本体から相手に与えるダメージ（直接ダメージ）。強化マナ・刻印など、カードとは独立した発生源のダメージは直接ダメージではない。
    /// 直接か独立かと、バリアで軽減される通常ダメージかバリアを無視するかは別の軸で、カードのこのダメージは通常ダメージとしてバリアで軽減される（M4-BAT-001/003/004）。
    /// </summary>
    public Upgradable<int> DirectDamage { get; }

    /// <summary>カード本体で自分が得るバリア。</summary>
    public Upgradable<int> Barrier { get; }

    private static void ThrowIfNegative(Upgradable<int> value, string paramName)
    {
        if (value.Normal < 0 || value.Upgraded < 0)
        {
            throw new ArgumentOutOfRangeException(paramName, value, "負の値は指定できません。");
        }
    }
}
