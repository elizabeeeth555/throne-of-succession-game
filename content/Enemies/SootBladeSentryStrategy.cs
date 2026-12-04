using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Enemies;

/// <summary>
/// 煤刃の衛兵の行動の選び方：合法な行動があれば必ず使う（M4-ENEMY-001）。
/// 合法な行動が複数あれば、固有行動の並び順で先のものを、合法な支払いの列挙（<see cref="PaymentOptions"/>）の先頭の支払いで使う。合法な行動がなければ無理に行動しない。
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

        foreach (var playable in battle.Active.Playables)
        {
            var options = PaymentOptions.For(battle, playable.Key);
            if (options.Count > 0)
            {
                return new PlayRequest(playable.Key, options[0].Payment);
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
}
