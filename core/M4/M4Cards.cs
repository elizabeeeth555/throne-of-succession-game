using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.M4;

/// <summary>
/// M4第1段階の通常カード（M4-CARD-001、SPEC 7f4c2184b9cea97086447cf072f3804fd2cc1172）のうち、
/// 直接ダメージ・バリアの数値と任意枠だけで済む6種。ほかのカードは後続のIssueで足す。
/// </summary>
public static class M4Cards
{
    public static M4CardDefinition BasicAttack { get; } =
        new("基本攻撃", CardKind.Attack, CardStyle.Common, [CostSlot.Red], directDamage: (4, 6), barrier: (0, 0));

    public static M4CardDefinition BasicDefense { get; } =
        new("基本防御", CardKind.Defense, CardStyle.Common, [CostSlot.Blue], directDamage: (0, 0), barrier: (3, 5));

    public static M4CardDefinition Slash { get; } =
        new("斬撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red], directDamage: (5, 7), barrier: (0, 0));

    public static M4CardDefinition HeavyBlow { get; } =
        new("重撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Red], directDamage: (11, 14), barrier: (0, 0));

    /// <summary>結界。旧「防御」と同一系統で、基本防御とは別のカード。</summary>
    public static M4CardDefinition Ward { get; } =
        new("結界", CardKind.Defense, CardStyle.Guard, [CostSlot.Blue], directDamage: (0, 0), barrier: (4, 6));

    public static M4CardDefinition PowerStrike { get; } =
        new("強撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Any], directDamage: (9, 12), barrier: (0, 0));
}
