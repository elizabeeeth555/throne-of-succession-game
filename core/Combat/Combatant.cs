namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 戦闘開始時の陣営の条件。値は陣営ごとに呼び出し側（英雄の構成・敵の定義・テスト）が決める
/// （英雄は手札5枚・抽選3・プール2〈M4-BAT-001/002〉、敵は M4-ENEMY-001〜003）。
/// </summary>
/// <param name="Hp">初期HP。</param>
/// <param name="Playables">使えるもの。英雄・王は常時保持する手札のカード、通常敵・エリートは固有行動（M4-BAT-001）。</param>
/// <param name="BagComposition">マナ袋の初期構成兼補充用構成。</param>
/// <param name="DrawCount">自ターン開始時に袋から引く個数（抽選数）。</param>
/// <param name="MaxPoolSize">自ターン終了時にマナプールへ保存できる最大個数（プール上限）。</param>
/// <param name="RevealBagSequence">マナ袋の抽選順（順列）を公開するか。敵はtrue（M4-BAT-002）。英雄は残数だけの公開なのでfalse。</param>
/// <param name="Traits">陣営の特性（王の号令など。M4-ENEMY-003）。null なら持たない。</param>
public sealed record CombatantSetup(
    int Hp,
    IReadOnlyList<Playable> Playables,
    IReadOnlyList<ManaColor> BagComposition,
    int DrawCount,
    int MaxPoolSize,
    IReadOnlyList<ICombatantTrait>? Traits = null,
    bool RevealBagSequence = false);

/// <summary>
/// 戦闘中の陣営1つの状態。外部からは読み取りだけで、更新は <see cref="Battle"/> の操作を通して行う。
/// </summary>
public sealed class Combatant
{
    private readonly HashSet<PlayableId> _used = [];
    private readonly List<Mana> _availableMana = [];
    private readonly List<Mana> _pool = [];
    private readonly List<PendingEffect> _pendingEffects = [];

    /// <param name="setup">戦闘開始時の条件。</param>
    /// <param name="random">順列を公開する袋の順列を確定させる乱数。null なら構成の並びのまま（途中の状態から組み立てるとき。上書きされる）。</param>
    internal Combatant(CombatantSetup setup, Random? random)
    {
        ArgumentNullException.ThrowIfNull(setup);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(setup.Hp);
        ArgumentNullException.ThrowIfNull(setup.Playables);
        // 抽選数が0では、自ターンに使えるマナが持ち越し分しかなくなる。SPECの陣営の値（M4-BAT-002・M4-ENEMY-001〜003）はどれも1以上。
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(setup.DrawCount);
        ArgumentOutOfRangeException.ThrowIfNegative(setup.MaxPoolSize);
        if (setup.Playables.Count == 0 || setup.Playables.Any(p => p is null))
        {
            throw new ArgumentException("使えるもの（カード・固有行動）が必要です。", nameof(setup));
        }

        if (setup.Playables.Select(p => p.Key).Distinct().Count() != setup.Playables.Count)
        {
            throw new ArgumentException("使えるものに同じIDのものがあります。", nameof(setup));
        }

        if (setup.Traits?.Any(t => t is null) == true)
        {
            throw new ArgumentException("特性に null があります。", nameof(setup));
        }

        Hp = setup.Hp;
        DrawCount = setup.DrawCount;
        MaxPoolSize = setup.MaxPoolSize;
        // 公開コレクションはキャストで書き換えられないよう、読み取り専用のビューで公開する。
        Playables = Array.AsReadOnly(setup.Playables.ToArray());
        Traits = Array.AsReadOnly((setup.Traits ?? []).ToArray());
        Bag = !setup.RevealBagSequence ? new ManaBag(setup.BagComposition)
            : random is null ? ManaBag.CreateOrdered(setup.BagComposition, setup.DrawCount, setup.BagComposition)
            : ManaBag.CreateShuffled(setup.BagComposition, setup.DrawCount, random);
        AvailableMana = _availableMana.AsReadOnly();
        Pool = _pool.AsReadOnly();
        PendingEffects = _pendingEffects.AsReadOnly();
        TurnRecord = new TurnRecord();
    }

    /// <summary>
    /// 途中の状態の陣営を作る（<see cref="Battle"/> を途中の状態から組み立てるときに使う）。
    /// 使えるもの・袋の補充用構成・抽選数・プール上限は <paramref name="setup"/> から、HPはその場の値を使う。
    /// </summary>
    /// <param name="setup">使えるもの・袋の補充用構成・抽選数・プール上限。HPは <paramref name="hp"/> で上書きする。</param>
    /// <param name="hp">今のHP。</param>
    /// <param name="barrier">今のバリア。</param>
    /// <param name="availableMana">今の自ターンに使えるマナ。</param>
    /// <param name="pool">次の自ターン開始を待っている保存マナ。</param>
    /// <param name="used">この自ターンに使ったもの。</param>
    /// <param name="bagContents">袋に残っている中身（順列を公開する袋では、先頭が次に引く個体の順列）。</param>
    /// <param name="pendingEffects">付いている待機効果。null なら付いていない。</param>
    internal Combatant(
        CombatantSetup setup,
        int hp,
        int barrier,
        IEnumerable<Mana> availableMana,
        IEnumerable<Mana> pool,
        IEnumerable<PlayableId> used,
        IEnumerable<ManaColor> bagContents,
        IEnumerable<PendingEffect>? pendingEffects = null)
        : this(setup, random: null)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(hp);
        ArgumentOutOfRangeException.ThrowIfNegative(barrier);
        ArgumentNullException.ThrowIfNull(availableMana);
        ArgumentNullException.ThrowIfNull(pool);
        ArgumentNullException.ThrowIfNull(used);
        ArgumentNullException.ThrowIfNull(bagContents);

        Hp = hp;
        Barrier = barrier;
        _availableMana.AddRange(availableMana);
        _pool.AddRange(pool);
        if (_pool.Any(m => m.IsCarried))
        {
            throw new ArgumentException("持ち越したマナはプールに入れられません。", nameof(pool));
        }

        foreach (var id in used)
        {
            if (FindPlayable(id) is null)
            {
                throw new ArgumentException($"使用済みに指定した {id} は使えるものにありません。", nameof(used));
            }

            _used.Add(id);
        }

        // 順列を公開する袋では、袋の中身は先頭が次に引く個体の順列として扱う。
        // 注意：この復元経路では、保存時点で予約袋が未生成だった場合、順列が通常の袋より短いことがある。
        Bag = setup.RevealBagSequence
            ? ManaBag.CreateOrdered(setup.BagComposition, setup.DrawCount, bagContents)
            : new ManaBag(setup.BagComposition, bagContents);
        foreach (var effect in pendingEffects ?? [])
        {
            ArgumentNullException.ThrowIfNull(effect, nameof(pendingEffects));
            if (!TryAddPendingEffect(effect))
            {
                throw new ArgumentException($"同じキーの待機効果 {effect.Key} が複数あります。", nameof(pendingEffects));
            }
        }
    }

    /// <summary>
    /// 陣営の状態をそのまま写した別の陣営を作る（<see cref="Battle.Fork"/>）。写した後は、どちらを変えてももう一方は変わらない。
    /// 待機効果・使えるもの・特性は不変の値なので、同じものを共有する。
    /// </summary>
    private Combatant(Combatant source)
    {
        Hp = source.Hp;
        Barrier = source.Barrier;
        DrawCount = source.DrawCount;
        MaxPoolSize = source.MaxPoolSize;
        Playables = source.Playables;
        Traits = source.Traits;
        Bag = source.Bag.Copy();
        _used.UnionWith(source._used);
        _availableMana.AddRange(source._availableMana);
        _pool.AddRange(source._pool);
        _pendingEffects.AddRange(source._pendingEffects);
        AvailableMana = _availableMana.AsReadOnly();
        Pool = _pool.AsReadOnly();
        PendingEffects = _pendingEffects.AsReadOnly();
        TurnRecord = source.TurnRecord.Copy();
    }

    /// <summary>残りHP。0未満にはならない。</summary>
    public int Hp { get; private set; }

    public int Barrier { get; private set; }

    /// <summary>使えるもの（手札のカード、または固有行動）。ドローはなく、戦闘中は変わらない。</summary>
    public IReadOnlyList<Playable> Playables { get; }

    /// <summary>陣営の特性（持つ順に誘発させる）。戦闘中は変わらない。</summary>
    public IReadOnlyList<ICombatantTrait> Traits { get; }

    /// <summary>自ターン開始時に袋から引く個数（抽選数）。</summary>
    public int DrawCount { get; }

    /// <summary>自ターン終了時にマナプールへ保存できる最大個数（プール上限）。</summary>
    public int MaxPoolSize { get; }

    public ManaBag Bag { get; }

    /// <summary>
    /// 次の自ターン開始で引く個数：通常の抽選数に、確定している追加抽選の権利（<see cref="PendingEffect.ScheduledExtraDraws"/>）を足した値。
    /// 順列表示で、次回抽選個体として強調する数に使う。
    /// </summary>
    public int NextTurnDrawCount => DrawCount + _pendingEffects.Where(e => e.Expiry == PendingEffectExpiry.OwnerNextTurnStart).Sum(e => e.ScheduledExtraDraws);

    /// <summary>今の自ターンに支払いへ使えるマナ（持ち越し分＋当ターン抽選分）。相手ターン中は空。</summary>
    public IReadOnlyList<Mana> AvailableMana { get; }

    /// <summary>自ターン終了時に保存し、次の自ターン開始を待っているマナ。</summary>
    public IReadOnlyList<Mana> Pool { get; }

    /// <summary>付いている待機効果（付けた順）。同じキーのものは1つだけ。</summary>
    public IReadOnlyList<PendingEffect> PendingEffects { get; }

    /// <summary>直近の自ターンの履歴。次の自ターン開始で消す。</summary>
    public TurnRecord TurnRecord { get; }

    /// <summary>状態をそのまま写した別の陣営を作る。</summary>
    internal Combatant Copy() => new(this);

    /// <summary>このキーの待機効果が付いているか。</summary>
    public bool HasPendingEffect(PendingEffectKey key) => _pendingEffects.Exists(e => e.Key == key);

    /// <summary>使えるもののうち、この値が指すもの。なければ null。</summary>
    public Playable? FindPlayable(PlayableId id) => Playables.FirstOrDefault(p => p.Key == id);

    /// <summary>
    /// これを今の自ターンで既に使ったか。使用制限が「自ターン1回」のもの（カード）は、使ったらその自ターンはもう使えない。
    /// </summary>
    public bool IsUsed(PlayableId id) => _used.Contains(id);

    /// <summary>
    /// 自ターン開始の処理。旧バリア・使用済みの状態・前の自ターンの履歴を戻し、保存マナを持ち越し分として加えてから新たに引く。
    /// </summary>
    internal void StartTurn(IEnumerable<Mana> drawn)
    {
        Barrier = 0;
        _used.Clear();
        TurnRecord.Clear();
        _availableMana.AddRange(_pool.Select(m => m with { IsCarried = true }));
        _pool.Clear();
        _availableMana.AddRange(drawn);
    }

    /// <summary>自ターン中に効果で追加で引いたマナを、当ターン抽選分として使えるマナに加える。</summary>
    internal void AddDrawnMana(Mana mana) => _availableMana.Add(mana);

    /// <summary>待機効果を付ける。同じキーの待機効果が付いていれば付けずに false を返す。</summary>
    internal bool TryAddPendingEffect(PendingEffect effect)
    {
        if (HasPendingEffect(effect.Key))
        {
            return false;
        }

        _pendingEffects.Add(effect);
        return true;
    }

    /// <summary>この待機効果（同じ参照）が付いているか。</summary>
    /// <remarks>
    /// 待機効果は値で比べられる record なので、値の等価で探すと、消費して付け直した同じキー・同じ値の別の効果と取り違える。
    /// 1つ1つの効果は参照で区別する。
    /// </remarks>
    internal bool ContainsPendingEffect(PendingEffect effect) => _pendingEffects.Exists(e => ReferenceEquals(e, effect));

    /// <summary>この待機効果（同じ参照）を取り除く。付いていなければ何もしない。値が等しい別の効果は取り除かない。</summary>
    internal void RemovePendingEffect(PendingEffect effect)
    {
        var index = _pendingEffects.FindIndex(e => ReferenceEquals(e, effect));
        if (index >= 0)
        {
            _pendingEffects.RemoveAt(index);
        }
    }

    /// <summary>条件に合う待機効果をすべて取り除く。</summary>
    internal void RemovePendingEffects(Predicate<PendingEffect> match) => _pendingEffects.RemoveAll(match);

    /// <summary>自ターン終了の処理。選んだ当ターン抽選分だけをプールに残し、ほかは消滅させる。</summary>
    internal void EndTurn(IEnumerable<Mana> saved)
    {
        _pool.AddRange(saved);
        _availableMana.Clear();
    }

    /// <summary>支払いを確定する。マナを使えるマナから除き、使ったものを使用済みにして履歴に記録する。</summary>
    internal void Pay(Playable used, IReadOnlyList<Mana> paid)
    {
        foreach (var mana in paid)
        {
            _availableMana.Remove(mana);
        }

        _used.Add(used.Key);
        TurnRecord.AddPlay(used, paid);
    }

    /// <summary>計算済みのダメージの結果（<see cref="DamageResolver"/>）を反映する。</summary>
    internal void ApplyDamage(DamageResult result)
    {
        if (result.BarrierDamage < 0 || result.BarrierDamage > Barrier || result.HpDamage < 0 || result.HpDamage > Hp)
        {
            throw new ArgumentOutOfRangeException(nameof(result), result, "今のバリア・HPを超えて削ることはできません。");
        }

        Barrier -= result.BarrierDamage;
        Hp -= result.HpDamage;
    }

    internal void GainBarrier(int amount) => Barrier += amount;
}
