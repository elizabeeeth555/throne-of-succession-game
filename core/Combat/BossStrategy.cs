namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 汎用ボスAI（M4-ENEMY-003）。手番の自ターンについて、合法な使用（使うもの×合法な支払い〈<see cref="PaymentOptions"/>〉）を列挙し、
/// 写した戦闘（<see cref="Battle.Fork"/>）へ共通の状態遷移（<see cref="Battle.Play"/>）で仮に使ってみて、
/// 自ターンを終えた時点の状態を評価し、最も評価の高い手順の最初の使用を選ぶ。
/// カード名・効果の種類で手順を決め打ちせず、評価は状態の変化（HP・バリア・保存できるマナ）だけで行う。
/// 王の号令のような特性・増幅のような次のカードへの修正も、仮の実行で状態に表れた分だけ評価に入る。
/// </summary>
/// <remarks>
/// <para>
/// 非公開情報は見ない。評価に使うのは両陣営のHP・バリアと、自分の使えるマナ・印字コストだけで、英雄の手札は見ない。
/// 仮の実行は戦闘の乱数を写さず固定の種の乱数で行うので、本当の次回の抽選結果も覗けない。探索は今の自ターンの中だけで、英雄の次の手番は読まない。
/// </para>
/// <para>
/// 探索は深さ優先で、使うものの並び順→支払いの列挙順に進め、評価が同じなら先に見つけた手順（使う数の少ない手順）を選ぶ。
/// 上限は仕事量（仮に使った回数 <see cref="DefaultMaxTransitions"/>・1手順で使う数 <see cref="DefaultMaxDepth"/>）で打ち切るので、
/// 同じ状態からは環境や処理速度によらず同じ選択になる。打ち切っても、それまでに見た合法な手順か、使わずに自ターンを終えることを選ぶ。
/// 状態を持たず、使うたびに今の状態から探し直す。
/// </para>
/// </remarks>
public sealed class BossStrategy : IEnemyStrategy
{
    /// <summary>1回の選択で仮に使う回数の上限。</summary>
    public const int DefaultMaxTransitions = 2048;

    /// <summary>1つの手順で続けて使う数の上限。</summary>
    public const int DefaultMaxDepth = 12;

    // 評価の係数。攻撃優先の方針（M4-ENEMY-003）として、相手のHPを削る価値を自分のバリアより高くする。
    // 相手のバリアは相手の次の自ターン開始で失効するので、削っても後に残る価値は小さい。
    // 保存できるマナは次の自ターンに使えるが、今使って得られる効果よりは低くする。
    private const int OpponentHpWeight = 10;
    private const int OpponentBarrierWeight = 1;
    private const int OwnHpWeight = 10;
    private const int OwnBarrierWeight = 4;
    private const int SavedManaWeight = 3;

    /// <summary>決着した状態の評価。どの決着しない状態の評価よりも大きい。</summary>
    private const int DecisiveScore = 1_000_000;

    /// <summary>仮の実行に使う乱数の種。戦闘の乱数とは無関係の固定値にする（非公開の未来を覗かず、同じ状態から同じ結果にするため）。</summary>
    private const ulong SimulationSeed = 1;

    private readonly int _maxTransitions;
    private readonly int _maxDepth;

    public BossStrategy()
        : this(DefaultMaxTransitions, DefaultMaxDepth)
    {
    }

    /// <summary>探索の上限を指定する（打ち切りの振る舞いを確かめるため）。</summary>
    internal BossStrategy(int maxTransitions, int maxDepth)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(maxTransitions);
        ArgumentOutOfRangeException.ThrowIfNegative(maxDepth);
        _maxTransitions = maxTransitions;
        _maxDepth = maxDepth;
    }

    public PlayRequest? ChooseNextPlay(Battle battle)
    {
        ArgumentNullException.ThrowIfNull(battle);
        if (battle.IsOver)
        {
            return null;
        }

        var search = new Search(battle, _maxTransitions, _maxDepth);
        search.Run();
        return search.BestFirstPlay;
    }

    /// <summary>
    /// 未使用の当ターン抽選分から、プール上限まで保存する。自分の使えるものの印字コストで、その色だけが満たせる枠（色枠）の多い色から選び、
    /// 同じなら使えるマナの並び順で先のものを選ぶ。
    /// </summary>
    public IReadOnlyList<ManaId> ChoosePoolSaves(Battle battle)
    {
        ArgumentNullException.ThrowIfNull(battle);
        return battle.IsOver ? [] : ChooseSaves(battle.Active);
    }

    private static ManaId[] ChooseSaves(Combatant self)
    {
        int Demand(ManaColor color) =>
            self.Playables.Sum(p => p.Cost.Count(slot => slot != CostSlot.Any && PlayLegality.Satisfies(slot, color)));

        // OrderByDescending は安定なので、同じ需要の色は使えるマナの並び順のまま残る。
        return [.. self.AvailableMana
            .Where(m => !m.IsCarried)
            .OrderByDescending(m => Demand(m.Color))
            .Take(self.MaxPoolSize)
            .Select(m => m.Id)];
    }

    /// <summary>1回の選択の探索。探索を始めたときの状態と、それまでに見つけた最善の手順を持つ。</summary>
    private sealed class Search
    {
        private readonly Battle _root;
        private readonly Side _self;
        private readonly int _maxTransitions;
        private readonly int _maxDepth;
        private int _transitions;
        private int _bestScore;

        public Search(Battle root, int maxTransitions, int maxDepth)
        {
            _root = root;
            _self = root.ActiveSide;
            _maxTransitions = maxTransitions;
            _maxDepth = maxDepth;
        }

        /// <summary>最善の手順の最初の使用。使わずに自ターンを終えるのが最善なら null。</summary>
        public PlayRequest? BestFirstPlay { get; private set; }

        public void Run()
        {
            // 使わずに自ターンを終える手順を最初の候補にし、これより評価が高い手順だけで置き換える。
            _bestScore = Evaluate(_root);
            BestFirstPlay = null;
            Expand(_root, firstPlay: null, depth: 0);
        }

        private void Expand(Battle state, PlayRequest? firstPlay, int depth)
        {
            if (state.IsOver || depth >= _maxDepth)
            {
                return;
            }

            foreach (var playable in state.Active.Playables)
            {
                foreach (var option in PaymentOptions.For(state, playable.Key))
                {
                    if (_transitions >= _maxTransitions)
                    {
                        return;
                    }

                    var request = new PlayRequest(playable.Key, option.Payment);
                    var next = state.Fork(new DeterministicRandom(SimulationSeed));
                    next.Play(request);
                    _transitions++;

                    var first = firstPlay ?? request;
                    var score = Evaluate(next);
                    if (score > _bestScore)
                    {
                        _bestScore = score;
                        BestFirstPlay = first;
                    }

                    Expand(next, first, depth + 1);
                }
            }
        }

        /// <summary>この状態で自ターンを終えるとしたときの評価（探索を始めたときの状態との差）。</summary>
        private int Evaluate(Battle state)
        {
            if (state.Winner is { } winner)
            {
                return winner == _self ? DecisiveScore : -DecisiveScore;
            }

            var opponentSide = Battle.Other(_self);
            var self = state.Get(_self);
            var opponent = state.Get(opponentSide);
            var selfBefore = _root.Get(_self);
            var opponentBefore = _root.Get(opponentSide);
            return OpponentHpWeight * (opponentBefore.Hp - opponent.Hp)
                + OpponentBarrierWeight * (opponentBefore.Barrier - opponent.Barrier)
                - OwnHpWeight * (selfBefore.Hp - self.Hp)
                + OwnBarrierWeight * self.Barrier
                + SavedManaWeight * ChooseSaves(self).Length;
        }
    }
}
