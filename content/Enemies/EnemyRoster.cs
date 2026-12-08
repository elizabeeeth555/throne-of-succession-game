using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;

namespace ThroneOfSuccession.Content.Enemies;

/// <summary>
/// マップに出る敵の一覧（M4-ENEMY-001〜003）：ID・表示名と、マップの敵の候補表。
/// 戦闘での定義（<see cref="EnemyDefinition"/>）は <see cref="EnemyCatalog"/> にあり、まだ定義のない敵もここではIDと名前を持つ。
/// </summary>
public static class EnemyRoster
{
    public static EnemyId SootBladeSentry => EnemyCatalog.SootBladeSentry.Id;

    public static EnemyId FadedHexer { get; } = new("faded_hexer");

    public static EnemyId AshWallWarden { get; } = new("ash_wall_warden");

    public static EnemyId RustExecutioner { get; } = new("rust_executioner");

    public static EnemyId BlackGlassGuard { get; } = new("black_glass_guard");

    public static EnemyId AshBellPriest { get; } = new("ash_bell_priest");

    public static EnemyId FirstKing => EnemyCatalog.FirstKing.Id;

    /// <summary>
    /// マップの敵の候補（M4-ENEMY-001〜003）：初戦は衛兵固定、序盤01〜04は衛兵／呪術師、中盤05〜08は通常敵4種、終盤09〜13は呪術師／守衛／処刑人、
    /// エリートは近衛／司祭の2種、王は初代王。
    /// </summary>
    public static EncounterTable Encounters { get; } = new(
        firstEnemy: SootBladeSentry,
        early: [SootBladeSentry, FadedHexer],
        middle: [SootBladeSentry, FadedHexer, AshWallWarden, RustExecutioner],
        late: [FadedHexer, AshWallWarden, RustExecutioner],
        elites: [BlackGlassGuard, AshBellPriest],
        king: FirstKing);

    private static readonly Dictionary<EnemyId, string> Names = new()
    {
        [SootBladeSentry] = EnemyCatalog.SootBladeSentry.Name,
        [FadedHexer] = "褪彩の呪術師",
        [AshWallWarden] = "灰壁の守衛",
        [RustExecutioner] = "赤錆の処刑人",
        [BlackGlassGuard] = "黒玻璃の近衛",
        [AshBellPriest] = "灰鐘の司祭",
        [FirstKing] = EnemyCatalog.FirstKing.Name,
    };

    /// <summary>敵の表示名。</summary>
    /// <exception cref="KeyNotFoundException">一覧にないIDの場合。</exception>
    public static string NameOf(EnemyId id) =>
        Names.TryGetValue(id, out var name) ? name : throw new KeyNotFoundException($"敵 {id} は一覧にありません。");
}
