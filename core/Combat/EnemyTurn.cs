namespace ThroneOfSuccession.Core.Combat;

/// <summary>敵ターンを1つ進めた結果。</summary>
public abstract record EnemyStepResult;

/// <summary>敵がカード・固有行動を1回使った。使って決着した場合も含む。</summary>
/// <param name="Record">使った記録（敵のターン内の履歴の最後の記録）。</param>
public sealed record EnemyPlayed(PlayRecord Record) : EnemyStepResult;

/// <summary>敵が自ターンを終え、英雄の自ターンが始まった。</summary>
public sealed record EnemyTurnEnded : EnemyStepResult;

/// <summary>
/// 敵ターンの進め役。敵の行動の選び方（<see cref="IEnemyStrategy"/>）に次の行動を聞き、戦闘に渡す。
/// 画面で敵の行動を1つずつ見せられるよう、1回の呼び出しで1つだけ進める。状態は持たない。
/// </summary>
public static class EnemyTurn
{
    /// <summary>
    /// 敵が同じ自ターンに使える回数の上限。選び方が止まらない（コストのない行動を選び続けるなど）ときの止め役で、ゲームの規則ではない。
    /// 今の敵は1自ターンにマナの個数（1桁）までしか使わないので、余裕を持たせる。
    /// </summary>
    public const int MaxPlaysPerTurn = 32;

    /// <summary>
    /// 敵ターンを1つ進める。選び方が使うものを返せば1回使い、返さなければ選び方の選んだ保存で自ターンを終える。
    /// </summary>
    /// <exception cref="InvalidOperationException">
    /// 決着後、手番が敵でない、または同じ自ターンに上限（<see cref="MaxPlaysPerTurn"/>）まで使った後にさらに使おうとした場合（状態は変えない）。
    /// 選び方が不正な要求・保存を返した場合（戦闘の操作の例外）。
    /// </exception>
    public static EnemyStepResult Step(Battle battle, IEnemyStrategy strategy)
    {
        ArgumentNullException.ThrowIfNull(battle);
        ArgumentNullException.ThrowIfNull(strategy);
        if (battle.IsOver)
        {
            throw new InvalidOperationException("戦闘は決着しています。");
        }

        if (battle.ActiveSide != Side.Enemy)
        {
            throw new InvalidOperationException("敵の手番ではありません。");
        }

        var request = strategy.ChooseNextPlay(battle);
        if (request is null)
        {
            battle.EndTurn(strategy.ChoosePoolSaves(battle));
            return new EnemyTurnEnded();
        }

        // 上限に達したら、黙って自ターンを終えずに例外にする（選び方の誤りを握りつぶさない）。
        var plays = battle.Enemy.TurnRecord.Plays;
        if (plays.Count >= MaxPlaysPerTurn)
        {
            throw new InvalidOperationException($"敵が同じ自ターンに{MaxPlaysPerTurn}回を超えて使おうとしました。");
        }

        battle.Play(request);
        return new EnemyPlayed(plays[^1]);
    }
}
