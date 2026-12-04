using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Enemies;

/// <summary>
/// 煤刃の衛兵の行動の選び方：合法な行動があれば必ず使う（M4-ENEMY-001）。
/// 合法な行動が複数あれば、固有行動の並び順で先のものを使う。合法な行動がなければ無理に行動しない。
/// </summary>
public sealed class SootBladeSentryStrategy : IEnemyStrategy
{
    public PlayRequest? ChooseNextPlay(Battle battle)
    {
        ArgumentNullException.ThrowIfNull(battle);
        if (battle.IsOver)
        {
            return null;
        }

        var active = battle.Active;
        foreach (var playable in active.Playables)
        {
            foreach (var payment in Payments(active.AvailableMana, playable.Cost.Count))
            {
                var request = new PlayRequest(playable.Key, payment);
                if (battle.CanPlay(request))
                {
                    return request;
                }
            }
        }

        return null;
    }

    /// <summary>
    /// 衛兵のプール上限は0（M4-ENEMY-001）なので、何も保存しない。
    /// </summary>
    public IReadOnlyList<ManaId> ChoosePoolSaves(Battle battle)
    {
        ArgumentNullException.ThrowIfNull(battle);
        return [];
    }

    /// <summary>
    /// 枠の数だけ、使えるマナから異なる個体を割り当てた並びを、使えるマナの並び順にすべて挙げる。色が合うかは合法性の判定に任せる。
    /// </summary>
    private static IEnumerable<ManaId[]> Payments(IReadOnlyList<Mana> available, int slots)
    {
        if (slots == 0)
        {
            yield return [];
            yield break;
        }

        for (var i = 0; i < available.Count; i++)
        {
            var rest = available.Where((_, j) => j != i).ToArray();
            foreach (var tail in Payments(rest, slots - 1))
            {
                yield return [available[i].Id, .. tail];
            }
        }
    }
}
