using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Run;

/// <summary>ランの今の段階。画面はこの段階を見て遷移先を決める。</summary>
public enum RunPhase
{
    /// <summary>マップで次のマスを選ぶ。</summary>
    Map,

    /// <summary>戦闘のマスに入り、戦闘の開始を待つ（敵と戦闘の種は確定済み）。結果は <see cref="RunState.FinishBattle"/> で反映する。</summary>
    Battle,

    /// <summary>戦闘以外のマス（イベント・施設）に入っている。終えたら <see cref="RunState.FinishEvent"/> でマップへ戻る。</summary>
    Event,

    /// <summary>ランが終わった（<see cref="RunState.Outcome"/>）。以後の操作は受け付けない。</summary>
    Ended,
}

/// <summary>ランの終わり方（M4-RUN-003）。</summary>
public enum RunOutcome
{
    /// <summary>王を撃破し、英雄が生存した。</summary>
    Victory,

    /// <summary>英雄のHPが0になった。</summary>
    Defeat,

    /// <summary>英雄と敵のHPがどちらも0になった（相打ち）。敗北として扱う。</summary>
    MutualDefeat,

    /// <summary>自発的に終えた。</summary>
    Retired,
}

/// <summary>
/// 入ったマスで確定した内容。中断から再開しても引き直さないよう、入った時点で記録する。
/// </summary>
/// <param name="Node">入ったマス。</param>
/// <param name="Enemy">戦闘のマスの敵。戦闘以外のマスでは null。</param>
/// <param name="Seed">そのマスの戦闘・イベントの抽選に使う乱数の種。</param>
public sealed record Encounter(MapNodeId Node, EnemyId? Enemy, ulong Seed);

/// <summary>
/// 1回のランの状態（M4-RUN-001〜003・M4-MAP-001）。画面や定義オブジェクトへの参照は持たず、IDと値だけで表す（保存できる形）。
/// 乱数の状態もここに持ち、抽選のたびに進めた状態を書き戻す。
/// </summary>
public sealed class RunState
{
    /// <summary>英雄の最大HP・初期HP（M4-RUN-001）。</summary>
    public const int MaxHp = 40;

    /// <summary>初期所持金（M4-RUN-001）。</summary>
    public const int StartingGold = 0;

    /// <summary>通常戦・エリート戦の勝利後に回復するHP（M4-RUN-002）。</summary>
    public const int VictoryHeal = 2;

    // 英雄の戦闘での値（M4-BAT-002「英雄の通常抽選3個、プール最大2」）。
    private const int HeroDrawCount = 3;
    private const int HeroMaxPoolSize = 2;

    /// <summary>初期袋の色ごとの個数（M4-RUN-001「赤3青3黄3」）。</summary>
    private const int StartingManaPerColor = 3;

    private readonly List<RunCard> _deck;
    private readonly List<RunCard> _reserve = [];
    private readonly List<PermanentMana> _bag;
    private readonly List<MapNodeId> _route = [];
    private RandomState _randomState;

    private RunState(Hero hero, StarterKit kit, RunMap map, RandomState randomState)
    {
        Hero = hero;
        Hp = MaxHp;
        Gold = StartingGold;
        _deck = [.. kit.Deck.Select((card, i) => new RunCard(new CardInstanceId(i + 1), card, IsUpgraded: false))];
        _bag = [.. new[] { ManaColor.Red, ManaColor.Blue, ManaColor.Yellow }
            .SelectMany(color => Enumerable.Repeat(color, StartingManaPerColor))
            .Select((color, i) => new PermanentMana(new PermanentManaId(i + 1), color))];
        Inscription = kit.Inscription;
        Map = map;
        _randomState = randomState;
        Phase = RunPhase.Map;

        // 内部のリストをキャストで書き換えられないよう、読み取り専用のビューで公開する。
        Deck = _deck.AsReadOnly();
        Reserve = _reserve.AsReadOnly();
        Bag = _bag.AsReadOnly();
        Route = _route.AsReadOnly();
    }

    public Hero Hero { get; }

    public int Hp { get; private set; }

    public int Gold { get; private set; }

    /// <summary>戦闘デッキ（編成順。戦闘の表示順になる）。</summary>
    public IReadOnlyList<RunCard> Deck { get; }

    /// <summary>控え。</summary>
    public IReadOnlyList<RunCard> Reserve { get; }

    /// <summary>恒久袋。戦闘中の袋の変化はここへ書き戻さない（M4-RUN-002）。</summary>
    public IReadOnlyList<PermanentMana> Bag { get; }

    public Inscription Inscription { get; }

    public RunMap Map { get; }

    /// <summary>入ったマス（入った順）。</summary>
    public IReadOnlyList<MapNodeId> Route { get; }

    /// <summary>現在地。ランの開始直後（まだどのマスにも入っていない）は null。</summary>
    public MapNodeId? Current => _route.Count == 0 ? null : _route[^1];

    /// <summary>今選べる次のマス（現在地から接続された次のマス）。マップを選ぶ段階でなければ空。</summary>
    public IReadOnlyList<MapNode> Choices => Phase == RunPhase.Map ? Map.NextOf(Current) : [];

    /// <summary>今いるマスで確定した内容。ランの開始直後は null。</summary>
    public Encounter? CurrentEncounter { get; private set; }

    /// <summary>直前の通常戦の敵。同じ通常敵の連戦を避けるために使う（M4-ENEMY-001）。</summary>
    public EnemyId? LastNormalEnemy { get; private set; }

    /// <summary>撃破数（通常敵・エリート・王の合計。M4-RUN-003）。</summary>
    public int Defeated { get; private set; }

    /// <summary>ラン中のプレイ時間の累積。</summary>
    public TimeSpan PlayTime { get; private set; }

    public RunPhase Phase { get; private set; }

    /// <summary>ランの終わり方。終わっていなければ null。</summary>
    public RunOutcome? Outcome { get; private set; }

    /// <summary>乱数の状態（次の抽選に使う）。</summary>
    public RandomState RandomState => _randomState;

    /// <summary>
    /// ランを始める（M4-RUN-001）：HP40・所持金0・恒久袋は赤3青3黄3・控えは空で、初期デッキと初期刻印は <paramref name="kit"/> から。
    /// マップはここで一度だけ生成して固定する（M4-MAP-001）。
    /// </summary>
    /// <param name="hero">英雄。</param>
    /// <param name="kit">英雄の流派の初期デッキと初期刻印。</param>
    /// <param name="encounters">敵の候補。マップのエリート戦・王戦の敵を決めるのに使う。</param>
    /// <param name="seed">ランの乱数の種。同じ種・同じ操作なら同じ経過になる。</param>
    public static RunState Start(Hero hero, StarterKit kit, EncounterTable encounters, ulong seed)
    {
        ArgumentNullException.ThrowIfNull(hero);
        ArgumentNullException.ThrowIfNull(kit);
        ArgumentNullException.ThrowIfNull(encounters);

        var random = new DeterministicRandom(seed);
        var map = RunMap.Generate(encounters, random);
        return new RunState(hero, kit, map, random.GetState());
    }

    /// <summary>
    /// そのマスが閉じているか：まだ入っておらず、現在地からもう入れない（選ばなかった枝のマスなど。M4-MAP-001）。入ったマスは閉じていない。
    /// </summary>
    /// <exception cref="KeyNotFoundException">マップにない位置の場合。</exception>
    public bool IsClosed(MapNodeId id) => !_route.Contains(id) && !Map.CanReach(Current, id);

    /// <summary>
    /// 現在地から接続された次のマスへ入る。入った時点で、戦闘のマスは敵と戦闘の種を、それ以外のマスはイベントの種を確定して記録する。
    /// 通常戦の敵は、その区間の候補から直前の通常戦の敵を除いて等確率に選ぶ（01は初戦固定の敵）。
    /// </summary>
    /// <param name="next">入るマス。</param>
    /// <param name="encounters">敵の候補。</param>
    /// <exception cref="InvalidOperationException">マップを選ぶ段階でない場合。</exception>
    /// <exception cref="ArgumentException">現在地から進めないマスの場合。</exception>
    public void MoveTo(MapNodeId next, EncounterTable encounters)
    {
        ArgumentNullException.ThrowIfNull(encounters);
        RequirePhase(RunPhase.Map);
        var node = Map.NextOf(Current).FirstOrDefault(n => n.Id == next)
            ?? throw new ArgumentException($"現在地から {next} へは進めません。", nameof(next));

        var random = new DeterministicRandom(_randomState);
        var enemy = node.Kind == MapNodeKind.NormalBattle ? ChooseNormalEnemy(node.Id.Row, encounters, random) : node.Enemy;
        var seed = (ulong)random.NextInt64();
        _randomState = random.GetState();

        _route.Add(node.Id);
        CurrentEncounter = new Encounter(node.Id, enemy, seed);
        if (node.Kind == MapNodeKind.NormalBattle)
        {
            LastNormalEnemy = enemy;
        }

        Phase = node.IsBattle ? RunPhase.Battle : RunPhase.Event;
    }

    /// <summary>
    /// 今の戦闘で使う英雄の条件を作る。HPは今のHP、手札はデッキの編成順、袋は恒久袋の色（戦闘はここから新しい袋を作る。M4-RUN-002）。
    /// </summary>
    /// <param name="resolveCard">種類IDからカードの定義を引く（ゲームの中身のカタログ）。</param>
    /// <exception cref="InvalidOperationException">戦闘の段階でない場合。</exception>
    public CombatantSetup CreateHeroSetup(Func<CardId, CardDefinition> resolveCard)
    {
        ArgumentNullException.ThrowIfNull(resolveCard);
        RequirePhase(RunPhase.Battle);
        var hand = _deck.Select(card => (Playable)new CardInstance(card.Id, resolveCard(card.Card), card.IsUpgraded)).ToArray();
        return new CombatantSetup(Hp, Array.AsReadOnly(hand), Array.AsReadOnly(_bag.Select(m => m.Color).ToArray()), HeroDrawCount, HeroMaxPoolSize);
    }

    /// <summary>
    /// 決着した戦闘の結果を反映する（M4-RUN-002・M4-RUN-003）。英雄の勝利なら撃破数を数え、通常戦・エリート戦ならHPを2回復（最大40）してマップへ、
    /// 王戦ならランを勝利で終える。英雄のHPが0ならランを敗北（敵のHPも0なら相打ち）で終える。
    /// デッキ・控え・恒久袋・刻印は戦闘で変えないので、反映するのはHPだけ（戦闘中の袋の改変などは持ち越さない）。
    /// </summary>
    /// <exception cref="InvalidOperationException">戦闘の段階でない、または戦闘が決着していない場合。</exception>
    public void FinishBattle(Battle battle)
    {
        ArgumentNullException.ThrowIfNull(battle);
        if (!battle.IsOver)
        {
            throw new InvalidOperationException("戦闘が決着していません。");
        }

        FinishBattle(battle.Hero.Hp, battle.Enemy.Hp);
    }

    /// <summary>戦闘後の両陣営のHPから結果を反映する（<see cref="FinishBattle(Battle)"/> の本体）。</summary>
    internal void FinishBattle(int heroHp, int enemyHp)
    {
        RequirePhase(RunPhase.Battle);
        ArgumentOutOfRangeException.ThrowIfNegative(heroHp);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(heroHp, MaxHp);
        ArgumentOutOfRangeException.ThrowIfNegative(enemyHp);
        var winner = Battle.DecideWinner(heroHp, enemyHp)
            ?? throw new ArgumentException("どちらのHPも残っており、戦闘が決着していません。");

        Hp = heroHp;
        if (winner == Side.Enemy)
        {
            End(enemyHp == 0 ? RunOutcome.MutualDefeat : RunOutcome.Defeat);
            return;
        }

        Defeated++;
        if (Map.Get(Current!.Value).Kind == MapNodeKind.KingBattle)
        {
            End(RunOutcome.Victory);
            return;
        }

        Hp = Math.Min(MaxHp, Hp + VictoryHeal);
        Phase = RunPhase.Map;
    }

    /// <summary>戦闘以外のマス（イベント・施設）を終えてマップへ戻る。</summary>
    /// <exception cref="InvalidOperationException">イベントの段階でない場合。</exception>
    public void FinishEvent()
    {
        RequirePhase(RunPhase.Event);
        Phase = RunPhase.Map;
    }

    /// <summary>ランを自発的に終える（リタイア）。</summary>
    /// <exception cref="InvalidOperationException">ランが終わっている場合。</exception>
    public void Retire()
    {
        RequireNotEnded();
        End(RunOutcome.Retired);
    }

    /// <summary>プレイ時間を加える。数え方（開始・停止の時点）は呼び出し側が決める。</summary>
    /// <exception cref="ArgumentOutOfRangeException">負の時間の場合。</exception>
    /// <exception cref="InvalidOperationException">ランが終わっている場合。</exception>
    public void AddPlayTime(TimeSpan elapsed)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(elapsed, TimeSpan.Zero);
        RequireNotEnded();
        PlayTime += elapsed;
    }

    private EnemyId ChooseNormalEnemy(int row, EncounterTable encounters, Random random)
    {
        if (row == 1)
        {
            return encounters.FirstEnemy;
        }

        var candidates = encounters.NormalCandidates(row).Where(id => id != LastNormalEnemy).ToArray();
        return candidates[random.Next(candidates.Length)];
    }

    private void End(RunOutcome outcome)
    {
        Outcome = outcome;
        Phase = RunPhase.Ended;
    }

    private void RequirePhase(RunPhase phase)
    {
        if (Phase != phase)
        {
            throw new InvalidOperationException($"今の段階（{Phase}）ではこの操作はできません。");
        }
    }

    private void RequireNotEnded()
    {
        if (Phase == RunPhase.Ended)
        {
            throw new InvalidOperationException("ランは終わっています。");
        }
    }
}
