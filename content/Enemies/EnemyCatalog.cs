using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Enemies;

/// <summary>
/// ゲームで使う敵の定義の一覧（M4-ENEMY-001〜003）。
/// </summary>
public static class EnemyCatalog
{
    // 固有行動は強化しないので、数値だけの効果（FixedEffect）の通常と強化後には同じ値を入れる。
    // 静的プロパティは書いた順に初期化されるので、行動を敵より先に書く。
    private static readonly EnemyAction SootBladeSentryStrike = new(
        new EnemyActionId("soot_blade_sentry.strike"), CardKind.Attack, [CostSlot.Red], new FixedEffect(damage: (6, 6), barrier: default));

    private static readonly EnemyAction SootBladeSentryGuard = new(
        new EnemyActionId("soot_blade_sentry.guard"), CardKind.Defense, [CostSlot.Blue], new FixedEffect(damage: default, barrier: (3, 3)));

    private static readonly EnemyAction FirstKingStrike = new(
        new EnemyActionId("first_king.strike"), CardKind.Attack, [CostSlot.Red], new FixedEffect(damage: (6, 6), barrier: default));

    private static readonly EnemyAction FirstKingGuard = new(
        new EnemyActionId("first_king.guard"), CardKind.Defense, [CostSlot.Blue], new FixedEffect(damage: default, barrier: (3, 3)));

    /// <summary>煤刃の衛兵。HP23・袋は赤2青2・抽選1／プール0・赤1：6ダメージ、青1：バリア3（M4-ENEMY-001）。</summary>
    public static EnemyDefinition SootBladeSentry { get; } = new(
        new EnemyId("soot_blade_sentry"),
        "煤刃の衛兵",
        new CombatantSetup(
            Hp: 23,
            Playables: Array.AsReadOnly<Playable>([SootBladeSentryStrike, SootBladeSentryGuard]),
            BagComposition: Array.AsReadOnly([ManaColor.Red, ManaColor.Red, ManaColor.Blue, ManaColor.Blue]),
            DrawCount: 1,
            MaxPoolSize: 0),
        new SootBladeSentryStrategy());

    /// <summary>
    /// 初代王（王戦の敵）。HPはM4-ENEMY-003の48。行動・袋・抽選数・プール上限・行動の選び方は煤刃の衛兵と同じ値で、
    /// M4-ENEMY-003のデッキ（斬撃・重撃・結界・基本防御・増幅）・袋・王の号令・汎用ボスAIは扱わない。
    /// </summary>
    public static EnemyDefinition FirstKing { get; } = new(
        new EnemyId("first_king"),
        "初代王",
        new CombatantSetup(
            Hp: 48,
            Playables: Array.AsReadOnly<Playable>([FirstKingStrike, FirstKingGuard]),
            BagComposition: Array.AsReadOnly([ManaColor.Red, ManaColor.Red, ManaColor.Blue, ManaColor.Blue]),
            DrawCount: 1,
            MaxPoolSize: 0),
        new SootBladeSentryStrategy());

    /// <summary>戦闘での定義があるすべての敵。</summary>
    public static IReadOnlyList<EnemyDefinition> All { get; } = Array.AsReadOnly(new[] { SootBladeSentry, FirstKing });

    private static readonly Dictionary<EnemyId, EnemyDefinition> ById = All.ToDictionary(d => d.Id);

    /// <summary>IDから戦闘での定義を引く。まだ定義のない敵は null。</summary>
    public static EnemyDefinition? Find(EnemyId id) => ById.GetValueOrDefault(id);

    /// <summary>
    /// マップの戦闘で実際に戦う敵の定義。戦闘での定義がまだない敵（<see cref="EnemyRoster"/> にIDと名前だけある敵）は、
    /// 初戦固定の敵（煤刃の衛兵）の定義で代えて戦う。
    /// </summary>
    /// <returns>戦う敵の定義と、代えたか。</returns>
    public static (EnemyDefinition Definition, bool IsSubstitute) ForBattle(EnemyId id) =>
        Find(id) is { } definition ? (definition, false) : (SootBladeSentry, true);
}
