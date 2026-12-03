namespace ThroneOfSuccession.Core.Combat;

/// <summary>戦闘開始時の陣営の条件。HP・カード・袋の構成は呼び出し側（カタログ・敵の定義・テスト）が決める。</summary>
/// <param name="Hp">初期HP。</param>
/// <param name="Cards">常時保持する手札（<see cref="Battle.HandSize"/> 枚）。</param>
/// <param name="BagComposition">マナ袋の初期構成兼補充用構成。</param>
public sealed record CombatantSetup(int Hp, IReadOnlyList<CardInstance> Cards, IReadOnlyList<ManaColor> BagComposition);

/// <summary>
/// 戦闘中の陣営1つの状態。外部からは読み取りだけで、更新は <see cref="Battle"/> の操作を通して行う。
/// </summary>
public sealed class Combatant
{
    private readonly HashSet<CardInstanceId> _usedCards = [];
    private readonly List<Mana> _availableMana = [];
    private readonly List<Mana> _pool = [];

    internal Combatant(CombatantSetup setup)
    {
        ArgumentNullException.ThrowIfNull(setup);
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(setup.Hp);
        ArgumentNullException.ThrowIfNull(setup.Cards);
        if (setup.Cards.Count != Battle.HandSize || setup.Cards.Any(c => c is null))
        {
            throw new ArgumentException($"手札はちょうど{Battle.HandSize}枚必要です。", nameof(setup));
        }

        if (setup.Cards.Select(c => c.Id).Distinct().Count() != setup.Cards.Count)
        {
            throw new ArgumentException("手札に同じ個体IDのカードがあります。", nameof(setup));
        }

        Hp = setup.Hp;
        // 公開コレクションはキャストで書き換えられないよう、読み取り専用のビューで公開する。
        Cards = Array.AsReadOnly(setup.Cards.ToArray());
        Bag = new ManaBag(setup.BagComposition);
        AvailableMana = _availableMana.AsReadOnly();
        Pool = _pool.AsReadOnly();
    }

    /// <summary>
    /// 途中の状態の陣営を作る（<see cref="Battle"/> を途中の状態から組み立てるときに使う）。
    /// 手札・袋の補充用構成は <paramref name="setup"/> から、HPはその場の値を使う。
    /// </summary>
    /// <param name="setup">手札と袋の補充用構成。HPは <paramref name="hp"/> で上書きする。</param>
    /// <param name="hp">今のHP。</param>
    /// <param name="barrier">今のバリア。</param>
    /// <param name="availableMana">今の自ターンに使えるマナ。</param>
    /// <param name="pool">次の自ターン開始を待っている保存マナ。</param>
    /// <param name="usedCards">この自ターンに使用済みの個体。</param>
    /// <param name="bagContents">袋に残っている中身。</param>
    internal Combatant(
        CombatantSetup setup,
        int hp,
        int barrier,
        IEnumerable<Mana> availableMana,
        IEnumerable<Mana> pool,
        IEnumerable<CardInstanceId> usedCards,
        IEnumerable<ManaColor> bagContents)
        : this(setup)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(hp);
        ArgumentOutOfRangeException.ThrowIfNegative(barrier);
        ArgumentNullException.ThrowIfNull(availableMana);
        ArgumentNullException.ThrowIfNull(pool);
        ArgumentNullException.ThrowIfNull(usedCards);
        ArgumentNullException.ThrowIfNull(bagContents);

        Hp = hp;
        Barrier = barrier;
        _availableMana.AddRange(availableMana);
        _pool.AddRange(pool);
        if (_pool.Any(m => m.IsCarried))
        {
            throw new ArgumentException("持ち越したマナはプールに入れられません。", nameof(pool));
        }

        foreach (var id in usedCards)
        {
            if (FindCard(id) is null)
            {
                throw new ArgumentException($"使用済みに指定した個体ID {id} は手札にありません。", nameof(usedCards));
            }

            _usedCards.Add(id);
        }

        Bag = new ManaBag(setup.BagComposition, bagContents);
    }

    /// <summary>残りHP。0未満にはならない。</summary>
    public int Hp { get; private set; }

    public int Barrier { get; private set; }

    /// <summary>常時保持する手札。ドローはなく、戦闘中は変わらない。</summary>
    public IReadOnlyList<CardInstance> Cards { get; }

    public ManaBag Bag { get; }

    /// <summary>今の自ターンに支払いへ使えるマナ（持ち越し分＋当ターン抽選分）。相手ターン中は空。</summary>
    public IReadOnlyList<Mana> AvailableMana { get; }

    /// <summary>自ターン終了時に保存し、次の自ターン開始を待っているマナ。</summary>
    public IReadOnlyList<Mana> Pool { get; }

    /// <summary>直近の自ターンの履歴。次の自ターン開始で消す。</summary>
    public TurnRecord TurnRecord { get; } = new();

    /// <summary>手札にあるこの個体IDのカード。なければ null。</summary>
    public CardInstance? FindCard(CardInstanceId id) => Cards.FirstOrDefault(c => c.Id == id);

    /// <summary>この個体を今の自ターンで既に使ったか。</summary>
    public bool IsCardUsed(CardInstanceId id) => _usedCards.Contains(id);

    /// <summary>
    /// 自ターン開始の処理。旧バリア・使用済み状態・前の自ターンの履歴を戻し、保存マナを持ち越し分として加えてから新たに引く。
    /// </summary>
    internal void StartTurn(IEnumerable<Mana> drawn)
    {
        Barrier = 0;
        _usedCards.Clear();
        TurnRecord.Clear();
        _availableMana.AddRange(_pool.Select(m => m with { IsCarried = true }));
        _pool.Clear();
        _availableMana.AddRange(drawn);
    }

    /// <summary>自ターン終了の処理。選んだ当ターン抽選分だけをプールに残し、ほかは消滅させる。</summary>
    internal void EndTurn(IEnumerable<Mana> saved)
    {
        _pool.AddRange(saved);
        _availableMana.Clear();
    }

    /// <summary>支払いを確定する。マナを使えるマナから除き、カードを使用済みにして履歴に記録する。</summary>
    internal void Pay(CardInstance card, IReadOnlyList<Mana> paid)
    {
        foreach (var mana in paid)
        {
            _availableMana.Remove(mana);
        }

        _usedCards.Add(card.Id);
        TurnRecord.AddPlay(card, paid);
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
