using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Run;

/// <summary>
/// マップの戦闘で出る敵の候補（M4-ENEMY-001〜003）。具体的な敵はゲームの中身から渡す。
/// 通常敵の候補は区間ごとに持つ：序盤＝01〜04、中盤＝05〜08、終盤＝09〜13（01は <see cref="FirstEnemy"/> で固定）。
/// </summary>
public sealed class EncounterTable
{
    /// <param name="firstEnemy">01の通常戦の敵（初戦固定）。</param>
    /// <param name="early">序盤の通常敵の候補。</param>
    /// <param name="middle">中盤の通常敵の候補。</param>
    /// <param name="late">終盤の通常敵の候補。</param>
    /// <param name="elites">エリートの候補。</param>
    /// <param name="king">王。</param>
    /// <exception cref="ArgumentException">
    /// IDの指定がない、候補に同じ敵がある、エリートの候補が空、または通常敵の候補が2種類未満の場合
    /// （直前の通常戦と同じ敵を除いても候補が残るよう、通常敵は区間ごとに2種類以上が必要）。
    /// </exception>
    public EncounterTable(
        EnemyId firstEnemy,
        IReadOnlyList<EnemyId> early,
        IReadOnlyList<EnemyId> middle,
        IReadOnlyList<EnemyId> late,
        IReadOnlyList<EnemyId> elites,
        EnemyId king)
    {
        if (firstEnemy == default || king == default)
        {
            throw new ArgumentException("敵のIDが指定されていません。");
        }

        FirstEnemy = firstEnemy;
        Early = Candidates(early, nameof(early), minCount: 2);
        Middle = Candidates(middle, nameof(middle), minCount: 2);
        Late = Candidates(late, nameof(late), minCount: 2);
        Elites = Candidates(elites, nameof(elites), minCount: 1);
        King = king;
    }

    public EnemyId FirstEnemy { get; }

    public IReadOnlyList<EnemyId> Early { get; }

    public IReadOnlyList<EnemyId> Middle { get; }

    public IReadOnlyList<EnemyId> Late { get; }

    public IReadOnlyList<EnemyId> Elites { get; }

    public EnemyId King { get; }

    /// <summary>その行（01〜13）の通常戦の候補。</summary>
    internal IReadOnlyList<EnemyId> NormalCandidates(int row) => row switch
    {
        >= 1 and <= 4 => Early,
        >= 5 and <= 8 => Middle,
        >= 9 and <= RunMap.LastRow => Late,
        _ => throw new ArgumentOutOfRangeException(nameof(row), row, null),
    };

    private static IReadOnlyList<EnemyId> Candidates(IReadOnlyList<EnemyId> candidates, string paramName, int minCount)
    {
        ArgumentNullException.ThrowIfNull(candidates, paramName);
        if (candidates.Any(id => id == default))
        {
            throw new ArgumentException("敵のIDが指定されていない候補があります。", paramName);
        }

        if (candidates.Distinct().Count() != candidates.Count)
        {
            throw new ArgumentException("候補に同じ敵があります。", paramName);
        }

        if (candidates.Count < minCount)
        {
            throw new ArgumentException($"候補は{minCount}種類以上が必要です（{candidates.Count}種類が指定されました）。", paramName);
        }

        return Array.AsReadOnly(candidates.ToArray());
    }
}
