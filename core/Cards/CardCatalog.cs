using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Cards;

/// <summary>
/// カードの定義の一覧（M4-CARD-001）。今は直接ダメージ・バリアの数値と任意枠だけで済むカードを持つ。
/// </summary>
public static class CardCatalog
{
    public static CardDefinition BasicAttack { get; } =
        new(new("basic_attack"), "基本攻撃", CardKind.Attack, CardStyle.Common, [CostSlot.Red], directDamage: (4, 6), barrier: (0, 0));

    public static CardDefinition BasicDefense { get; } =
        new(new("basic_defense"), "基本防御", CardKind.Defense, CardStyle.Common, [CostSlot.Blue], directDamage: (0, 0), barrier: (3, 5));

    public static CardDefinition Slash { get; } =
        new(new("slash"), "斬撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red], directDamage: (5, 7), barrier: (0, 0));

    public static CardDefinition HeavyBlow { get; } =
        new(new("heavy_blow"), "重撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Red], directDamage: (11, 14), barrier: (0, 0));

    /// <summary>結界。基本防御とは別のカード。</summary>
    public static CardDefinition Ward { get; } =
        new(new("ward"), "結界", CardKind.Defense, CardStyle.Guard, [CostSlot.Blue], directDamage: (0, 0), barrier: (4, 6));

    public static CardDefinition PowerStrike { get; } =
        new(new("power_strike"), "強撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Any], directDamage: (9, 12), barrier: (0, 0));

    /// <summary>すべての定義。</summary>
    public static IReadOnlyList<CardDefinition> All { get; } =
        Array.AsReadOnly(new[] { BasicAttack, BasicDefense, Slash, HeavyBlow, Ward, PowerStrike });

    private static readonly Dictionary<CardId, CardDefinition> ById = All.ToDictionary(d => d.Id);

    /// <summary>種類IDから定義を引く。</summary>
    /// <exception cref="KeyNotFoundException">カタログにない種類IDの場合。</exception>
    public static CardDefinition Get(CardId id) =>
        ById.TryGetValue(id, out var definition)
            ? definition
            : throw new KeyNotFoundException($"種類ID {id} のカードはありません。");
}
