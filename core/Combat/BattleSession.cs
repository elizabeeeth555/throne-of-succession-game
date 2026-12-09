namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 英雄と敵の戦闘1回の進め役。乱数の種から戦闘を作り、英雄の操作と敵ターンの進行を受け付けて、ターン数と戦闘ログ（<see cref="Log"/>）を持つ。
/// 英雄の操作は手番・決着・合法性を確かめてから戦闘に渡すので、二重に渡された操作が別の陣営や別の状態で解決されることはない（M4-UI-001）。
/// ログは操作の前後の状態を比べて作り、戦闘（<see cref="Combat.Battle"/>）には手を入れない。
/// 再戦は新しい種で作り直す。
/// </summary>
public sealed class BattleSession
{
    private readonly IEnemyStrategy _strategy;
    private readonly List<BattleLogEntry> _log = [];

    /// <summary>戦闘を開始し、英雄の1ターン目の開始を記録する。</summary>
    /// <param name="hero">英雄の戦闘開始時の条件。</param>
    /// <param name="enemy">敵の戦闘開始時の条件。</param>
    /// <param name="strategy">敵の行動の選び方。</param>
    /// <param name="seed">戦闘の乱数の種。同じ種・同じ操作なら同じ経過になる。</param>
    public BattleSession(CombatantSetup hero, CombatantSetup enemy, IEnemyStrategy strategy, ulong seed)
    {
        ArgumentNullException.ThrowIfNull(strategy);
        _strategy = strategy;
        Seed = seed;
        Battle = new Battle(hero, enemy, new DeterministicRandom(seed));
        Turn = 1;
        Log = _log.AsReadOnly();
        AddTurnStarted();
    }

    /// <summary>戦闘の乱数の種。</summary>
    public ulong Seed { get; }

    /// <summary>戦闘の状態。読み取りに使い、操作はこの進め役を通す。</summary>
    public Battle Battle { get; }

    /// <summary>英雄の自ターンの番号（1から）。敵の自ターンの間は、直前の英雄の自ターンの番号のまま。</summary>
    public int Turn { get; private set; }

    /// <summary>戦闘ログ（起きた順）。</summary>
    public IReadOnlyList<BattleLogEntry> Log { get; }

    /// <summary>英雄がカードを使う。</summary>
    /// <returns>使ったら true。英雄の手番でない・決着後・要求が合法でないなら、何もせず false。</returns>
    public bool TryPlayHero(PlayRequest request)
    {
        ArgumentNullException.ThrowIfNull(request);
        if (!IsHeroTurn || !Battle.CanPlay(request))
        {
            return false;
        }

        Play(request);
        return true;
    }

    /// <summary>英雄が自ターンを終える。</summary>
    /// <param name="poolManaIds">マナプールへ保存するマナのID（<see cref="PoolSaveSelection.Selected"/>）。</param>
    /// <returns>終えたら true。英雄の手番でない・決着後・保存の指定が不正なら、何もせず false。</returns>
    public bool TryEndHeroTurn(IReadOnlyList<ManaId> poolManaIds)
    {
        ArgumentNullException.ThrowIfNull(poolManaIds);
        if (!IsHeroTurn || !Battle.TryValidateEndTurn(poolManaIds, out _, out _))
        {
            return false;
        }

        EndTurn(poolManaIds);
        return true;
    }

    /// <summary>敵ターンを1つ進める（<see cref="EnemyTurn.Step"/>）。</summary>
    /// <exception cref="InvalidOperationException">
    /// 決着後・手番が敵でない場合、敵の使用回数が上限を超えようとした場合（状態とログは変えない）、選び方が不正な要求・保存を返した場合。
    /// </exception>
    public EnemyStepResult StepEnemy()
    {
        var before = Capture();
        var result = EnemyTurn.Step(Battle, _strategy);
        switch (result)
        {
            case EnemyPlayed played:
                AddPlayed(Side.Enemy, played.Record, before);
                break;
            case EnemyTurnEnded:
                AddTurnEnded(Side.Enemy, before);
                break;
        }

        return result;
    }

    private bool IsHeroTurn => !Battle.IsOver && Battle.ActiveSide == Side.Hero;

    private void Play(PlayRequest request)
    {
        var side = Battle.ActiveSide;
        var before = Capture();
        Battle.Play(request);
        AddPlayed(side, Battle.Get(side).TurnRecord.Plays[^1], before);
    }

    private void EndTurn(IReadOnlyList<ManaId> poolManaIds)
    {
        var before = Capture();
        Battle.EndTurn(poolManaIds);
        AddTurnEnded(before.Active, before);
    }

    private void AddPlayed(Side side, PlayRecord record, Snapshot before)
    {
        _log.Add(new PlayedEntry(side, record.Used, record.Paid, record.BodyDamage));
        foreach (var trait in record.Triggered)
        {
            _log.Add(new TraitTriggeredEntry(side, trait));
        }

        AddStateChanges(before);
    }

    private void AddTurnEnded(Side side, Snapshot before)
    {
        // 自ターンを終えた陣営のプールは、自ターン中は空なので、終えた後のプールが今回保存したマナ。
        _log.Add(new ManaSavedEntry(side, Array.AsReadOnly(Battle.Get(side).Pool.ToArray())));
        if (Battle.ActiveSide == Side.Hero)
        {
            Turn++;
        }

        AddTurnStarted();
        AddStateChanges(before);
    }

    private void AddTurnStarted()
    {
        var available = Battle.Active.AvailableMana;
        _log.Add(new TurnStartedEntry(
            Battle.ActiveSide,
            Turn,
            Array.AsReadOnly(available.Where(m => m.IsCarried).ToArray()),
            Array.AsReadOnly(available.Where(m => !m.IsCarried).ToArray())));
    }

    /// <summary>操作の前と今の状態を比べ、HP・バリアの増減、待機効果の付与と消滅、決着を記録する。</summary>
    private void AddStateChanges(Snapshot before)
    {
        foreach (var side in new[] { Side.Hero, Side.Enemy })
        {
            var was = before.Get(side);
            var now = Battle.Get(side);
            if (was.Hp != now.Hp || was.Barrier != now.Barrier)
            {
                _log.Add(new VitalsChangedEntry(side, was.Hp, now.Hp, was.Barrier, now.Barrier));
            }
        }

        // 待機効果は値で比べられる record なので、同じキー・同じ値の別の効果と取り違えないよう参照で比べる。
        foreach (var side in new[] { Side.Hero, Side.Enemy })
        {
            var was = before.Get(side).PendingEffects;
            var now = Battle.Get(side).PendingEffects;
            foreach (var effect in was.Where(e => !now.Any(n => ReferenceEquals(n, e))))
            {
                _log.Add(new PendingEffectRemovedEntry(side, effect));
            }

            foreach (var effect in now.Where(e => !was.Any(w => ReferenceEquals(w, e))))
            {
                _log.Add(new PendingEffectAddedEntry(side, effect));
            }
        }

        if (before.Winner is null && Battle.Winner is { } winner)
        {
            _log.Add(new BattleEndedEntry(winner));
        }
    }

    private Snapshot Capture() => new(Battle.ActiveSide, Battle.Winner, CombatantSnapshot.Of(Battle.Hero), CombatantSnapshot.Of(Battle.Enemy));

    /// <summary>操作の前の状態のうち、ログで比べる部分。</summary>
    private sealed record Snapshot(Side Active, Side? Winner, CombatantSnapshot Hero, CombatantSnapshot Enemy)
    {
        public CombatantSnapshot Get(Side side) => side == Side.Hero ? Hero : Enemy;
    }

    private sealed record CombatantSnapshot(int Hp, int Barrier, PendingEffect[] PendingEffects)
    {
        public static CombatantSnapshot Of(Combatant combatant) => new(combatant.Hp, combatant.Barrier, [.. combatant.PendingEffects]);
    }
}
