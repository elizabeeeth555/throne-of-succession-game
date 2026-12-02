using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.M4;

/// <summary>
/// M4の正式なカード定義1種類。通常値と強化後の値を両方持ち、戦闘で使う個体（<see cref="Card"/>）はここから作る。
/// 通常強化ではコスト・種類・流派・効果構造を変えないので、変わるのは数値と名称の＋だけ（M4-CARD-001）。
/// </summary>
public sealed class M4CardDefinition
{
    /// <summary>強化後の個体の名称に付ける記号（M4-CARD-001「名称に＋を付ける」）。</summary>
    public const string UpgradeMark = "＋";

    internal M4CardDefinition(
        string name,
        CardKind kind,
        CardStyle style,
        IEnumerable<CostSlot> cost,
        (int Normal, int Upgraded) directDamage,
        (int Normal, int Upgraded) barrier)
    {
        Name = name;
        Kind = kind;
        Style = style;
        Cost = Array.AsReadOnly(cost.ToArray());
        DirectDamage = directDamage.Normal;
        UpgradedDirectDamage = directDamage.Upgraded;
        Barrier = barrier.Normal;
        UpgradedBarrier = barrier.Upgraded;
    }

    public string Name { get; }

    public CardKind Kind { get; }

    public CardStyle Style { get; }

    /// <summary>印字コスト（左から右の順）。強化しても変わらない。</summary>
    public IReadOnlyList<CostSlot> Cost { get; }

    /// <summary>通常の直接ダメージ。</summary>
    public int DirectDamage { get; }

    /// <summary>強化後の直接ダメージ。</summary>
    public int UpgradedDirectDamage { get; }

    /// <summary>通常のバリア。</summary>
    public int Barrier { get; }

    /// <summary>強化後のバリア。</summary>
    public int UpgradedBarrier { get; }

    /// <summary>戦闘で使う個体を作る。</summary>
    /// <param name="upgraded">強化済みの個体なら true。</param>
    public Card CreateCard(bool upgraded) => upgraded
        ? new Card(Name + UpgradeMark, Kind, Style, Cost, UpgradedDirectDamage, UpgradedBarrier)
        : new Card(Name, Kind, Style, Cost, DirectDamage, Barrier);
}
