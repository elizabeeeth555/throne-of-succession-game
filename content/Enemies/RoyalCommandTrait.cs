using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Enemies;

/// <summary>王の号令の、持ち主の今の自ターンでの状態（表示用）。</summary>
public enum RoyalCommandState
{
    /// <summary>この自ターンにまだ防御カードを使っていない。</summary>
    Waiting,

    /// <summary>防御カードを使った後で、次の攻撃カードで発動する。</summary>
    Ready,

    /// <summary>この自ターンに発動した（1自ターン1回）。</summary>
    Triggered,
}

/// <summary>
/// 初代王の特性「王の号令」（M4-ENEMY-003）：同じ自ターン内で防御カードを使った後、最初の攻撃カードを使うとバリア <see cref="Barrier"/> を得る。
/// 1自ターン1回。間に補助を挟んでも発動し、攻撃→防御だけでは発動しない。
/// 判定は持ち主のターン内の履歴だけから行い、特性は状態を持たない。
/// </summary>
/// <remarks>
/// 「最初の攻撃カード」は、その自ターンで最初に使った防御カードより後の、最初の攻撃カードとする。
/// 攻撃→防御→攻撃なら2枚目の攻撃で発動し、防御→攻撃→防御→攻撃なら1枚目の攻撃で発動して2枚目では発動しない。
/// 得るバリアはカード本体の値ではないので、基本補助の加算は乗らない（増幅はもともとバリアを対象にしない）。
/// </remarks>
public sealed class RoyalCommandTrait : ICombatantTrait
{
    /// <param name="barrier">発動で得るバリア。</param>
    public RoyalCommandTrait(int barrier)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(barrier);
        Barrier = barrier;
    }

    /// <summary>発動で得るバリア。</summary>
    public int Barrier { get; }

    public void OnAfterPlay(Usage usage, TraitContext context)
    {
        ArgumentNullException.ThrowIfNull(usage);
        ArgumentNullException.ThrowIfNull(context);
        var plays = usage.User.TurnRecord.Plays;
        if (IsFirstAttackAfterDefense(plays, plays.Count - 1))
        {
            context.GainBarrier(Barrier);
        }
    }

    /// <summary>陣営の今の自ターンでの号令の状態。</summary>
    public RoyalCommandState StateOf(Combatant owner)
    {
        ArgumentNullException.ThrowIfNull(owner);
        var plays = owner.TurnRecord.Plays;
        if (plays.Any(p => p.Triggered.Contains(this)))
        {
            return RoyalCommandState.Triggered;
        }

        return plays.Any(p => p.Kind == CardKind.Defense) ? RoyalCommandState.Ready : RoyalCommandState.Waiting;
    }

    /// <summary>履歴の <paramref name="index"/> 番目の使用が、最初の防御カードより後の最初の攻撃カードか。</summary>
    private static bool IsFirstAttackAfterDefense(IReadOnlyList<PlayRecord> plays, int index)
    {
        if (index < 0 || plays[index].Kind != CardKind.Attack)
        {
            return false;
        }

        var firstDefense = -1;
        for (var i = 0; i < index; i++)
        {
            if (plays[i].Kind == CardKind.Defense)
            {
                firstDefense = i;
                break;
            }
        }

        if (firstDefense < 0)
        {
            return false;
        }

        for (var i = firstDefense + 1; i < index; i++)
        {
            if (plays[i].Kind == CardKind.Attack)
            {
                return false;
            }
        }

        return true;
    }
}
