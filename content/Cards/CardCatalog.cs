using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>
/// ゲームで使うカードの定義の一覧と、種類IDからの取得。
/// </summary>
public static class CardCatalog
{
    public static CardDefinition BasicAttack { get; } =
        Fixed("basic_attack", "基本攻撃", CardKind.Attack, CardStyle.Common, [CostSlot.Red], damage: (4, 6));

    public static CardDefinition BasicDefense { get; } =
        Fixed("basic_defense", "基本防御", CardKind.Defense, CardStyle.Common, [CostSlot.Blue], barrier: (3, 5));

    public static CardDefinition Slash { get; } =
        Fixed("slash", "斬撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red], damage: (5, 7));

    public static CardDefinition HeavyBlow { get; } =
        Fixed("heavy_blow", "重撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Red], damage: (11, 14));

    /// <summary>結界。基本防御とは別のカード。</summary>
    public static CardDefinition Ward { get; } =
        Fixed("ward", "結界", CardKind.Defense, CardStyle.Guard, [CostSlot.Blue], barrier: (4, 6));

    public static CardDefinition PowerStrike { get; } =
        Fixed("power_strike", "強撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Any], damage: (9, 12));

    public static CardDefinition BasicSupport { get; } = new(
        new CardId("basic_support"), "基本補助", CardKind.Support, CardStyle.Common, [CostSlot.Yellow],
        new BasicSupportEffect(bonus: (2, 3)));

    /// <summary>
    /// 増幅（M4-CARD-001：次の正の直接ダメージの基礎値を1.5倍→強化後1.8倍〈切り捨て〉、次の自ターン終了まで。バリアは対象外）。
    /// 初代王のデッキ（M4-ENEMY-003）では通常版を使う。王は流派に属さないので、流派は M4-CARD-001 の分類（技）に合わせる。
    /// </summary>
    public static CardDefinition Amplify { get; } = new(
        new CardId("amplify"), "増幅", CardKind.Support, CardStyle.Technique, [CostSlot.Yellow, CostSlot.Any],
        new AmplifyEffect(multiplierPercent: (150, 180)));

    public static CardDefinition Parry { get; } = new(
        new CardId("parry"), "受け流し", CardKind.Defense, CardStyle.Guard, [CostSlot.Blue],
        new ParryEffect(barrier: (3, 5)));

    public static CardDefinition BranchArt { get; } = new(
        new CardId("branch_art"), "分岐術", CardKind.Support, CardStyle.Technique, [CostSlot.Yellow, CostSlot.Any],
        new BranchArtEffect(
            red: new(Damage: (8, 11)),
            blue: new(Barrier: (7, 10)),
            yellow: new(Damage: (4, 6), Barrier: (3, 4), ExtraDraw: 1)));

    /// <summary>すべての定義。</summary>
    public static IReadOnlyList<CardDefinition> All { get; } =
        Array.AsReadOnly(new[] { BasicAttack, BasicDefense, BasicSupport, Slash, HeavyBlow, Ward, PowerStrike, Parry, BranchArt, Amplify });

    private static readonly Dictionary<CardId, CardDefinition> ById = All.ToDictionary(d => d.Id);

    /// <summary>種類IDの定義があるか。</summary>
    public static bool Contains(CardId id) => ById.ContainsKey(id);

    /// <summary>種類IDから定義を引く。</summary>
    /// <exception cref="KeyNotFoundException">カタログにない種類IDの場合。</exception>
    public static CardDefinition Get(CardId id) =>
        ById.TryGetValue(id, out var definition)
            ? definition
            : throw new KeyNotFoundException($"種類ID {id} のカードはありません。");

    // 数値だけのカード（FixedEffect）を1行で書くための補助。指定しない数値は0。
    private static CardDefinition Fixed(
        string id,
        string name,
        CardKind kind,
        CardStyle style,
        CostSlot[] cost,
        Upgradable<int> damage = default,
        Upgradable<int> barrier = default) =>
        new(new CardId(id), name, kind, style, cost, new FixedEffect(damage, barrier));
}
