namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 通常敵・エリートの固有行動（M4-ENEMY-001）。手札のカードの代わりに陣営が持ち、カードと同じ効果の仕組みで解決する。
/// カードと違い、マナが許す限り同じ自ターンに何度でも使える。強化はしない。
/// 具体的な行動は戦闘の共通土台には持たず、呼び出し側（敵の定義・テスト）が定義して渡す。
/// </summary>
public sealed record EnemyAction : Playable
{
    /// <param name="id">固有行動のID。</param>
    /// <param name="kind">種類（ダメージの文脈・近衛の判定のため、カードと同じ攻撃／防御／補助の分類を持つ）。</param>
    /// <param name="cost">印字コスト（左から右の順）。</param>
    /// <param name="effect">効果。</param>
    public EnemyAction(EnemyActionId id, CardKind kind, IEnumerable<CostSlot> cost, ICardEffect effect)
    {
        if (id == default)
        {
            throw new ArgumentException("固有行動のIDが指定されていません。", nameof(id));
        }

        if (!Enum.IsDefined(kind))
        {
            throw new ArgumentOutOfRangeException(nameof(kind), kind, null);
        }

        ArgumentNullException.ThrowIfNull(cost);
        ArgumentNullException.ThrowIfNull(effect);

        Id = id;
        Kind = kind;
        // 内部の配列をキャストで書き換えられないよう、読み取り専用のビューで公開する。
        Cost = Array.AsReadOnly(cost.ToArray());
        Effect = effect;
    }

    public EnemyActionId Id { get; }

    public override PlayableId Key => Id;

    public override CardKind Kind { get; }

    public override IReadOnlyList<CostSlot> Cost { get; }

    public override ICardEffect Effect { get; }

    /// <summary>固有行動は強化しないので常に false。</summary>
    public override bool IsUpgraded => false;

    public override UsageLimit UsageLimit => UsageLimit.Repeatable;
}
