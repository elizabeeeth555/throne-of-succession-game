namespace ThroneOfSuccession.Core.Combat;

/// <summary>使えるものの使用制限（M4-BAT-001・M4-ENEMY-001）。</summary>
public enum UsageLimit
{
    /// <summary>1個体につき自ターン1回（カード）。</summary>
    OncePerTurn,

    /// <summary>マナが許す限り、同じ自ターンに何度でも使える（固有行動）。</summary>
    Repeatable,
}

/// <summary>
/// 陣営が使えるもの（カードの個体・固有行動）の共通の型。要求（<see cref="PlayRequest"/>）で <see cref="Key"/> を指して使い、
/// 解決（<see cref="Usage"/>）・ダメージの文脈・ターン内の履歴には「使ったもの」として渡す。
/// どちらも同じ効果の仕組み（<see cref="ICardEffect"/>）・合法性の判定・解決順の段で扱い、違いは使用制限だけにする。
/// </summary>
public abstract record Playable
{
    /// <summary>陣営の中でこれを指す値。要求で指定し、陣営の中で一意。</summary>
    public abstract PlayableId Key { get; }

    /// <summary>種類。実際に与えた効果によらず固定（M4-BAT-004）。ダメージの文脈が参照する。</summary>
    public abstract CardKind Kind { get; }

    /// <summary>印字コスト。支払いはこの順（左から右）に1枠1個の実マナを割り当てる。</summary>
    public abstract IReadOnlyList<CostSlot> Cost { get; }

    /// <summary>効果。</summary>
    public abstract ICardEffect Effect { get; }

    /// <summary>強化済みか。効果が強化で変わる数値を選ぶのに使う。</summary>
    public abstract bool IsUpgraded { get; }

    public abstract UsageLimit UsageLimit { get; }
}

/// <summary>
/// 要求で使えるもの（<see cref="Playable"/>）を指す値。カードの個体ID（<see cref="CardInstanceId"/>）か固有行動のID（<see cref="EnemyActionId"/>）のどちらか一方を持つ。
/// どちらのIDからも暗黙に変換できる。既定値はどちらも持たず、何も指さない。
/// </summary>
public readonly record struct PlayableId
{
    public PlayableId(CardInstanceId card)
    {
        Card = card;
    }

    /// <exception cref="ArgumentException">IDが指定されていない（既定値の）場合。</exception>
    public PlayableId(EnemyActionId action)
    {
        if (action == default)
        {
            throw new ArgumentException("固有行動のIDが指定されていません。", nameof(action));
        }

        Action = action;
    }

    /// <summary>カードの個体ID。固有行動を指す場合は null。</summary>
    public CardInstanceId? Card { get; }

    /// <summary>固有行動のID。カードを指す場合は null。</summary>
    public EnemyActionId? Action { get; }

    public static implicit operator PlayableId(CardInstanceId card) => new(card);

    public static implicit operator PlayableId(EnemyActionId action) => new(action);

    public override string ToString() => Card?.ToString() ?? Action?.ToString() ?? "(なし)";
}
