namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 所持するカード1枚（個体）。数値は持たず、効果が定義のパラメータと「強化済みか」から解決時に引く。強化は個体ごとに1回（M4-CARD-001・M4-SHOP-001）。
/// 戦闘では、1個体につき自ターン1回だけ使える（M4-BAT-001）。
/// </summary>
public sealed record CardInstance : Playable
{
    /// <summary>強化済みの個体の名前に付ける記号（M4-CARD-001「名称に＋を付ける」）。</summary>
    public const string UpgradeMark = "＋";

    public CardInstance(CardInstanceId id, CardDefinition definition, bool isUpgraded)
    {
        ArgumentNullException.ThrowIfNull(definition);
        Id = id;
        Definition = definition;
        IsUpgraded = isUpgraded;
    }

    public CardInstanceId Id { get; }

    public CardDefinition Definition { get; }

    public override PlayableId Key => Id;

    public override bool IsUpgraded { get; }

    /// <summary>表示名。強化済みなら記号を付ける。</summary>
    public string Name => IsUpgraded ? Definition.Name + UpgradeMark : Definition.Name;

    public override CardKind Kind => Definition.Kind;

    public CardStyle Style => Definition.Style;

    public override IReadOnlyList<CostSlot> Cost => Definition.Cost;

    public override ICardEffect Effect => Definition.Effect;

    public override UsageLimit UsageLimit => UsageLimit.OncePerTurn;
}
