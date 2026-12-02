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
    private readonly bool[] _usedCards;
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
        _usedCards = new bool[Cards.Count];
        AvailableMana = _availableMana.AsReadOnly();
        Pool = _pool.AsReadOnly();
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

    /// <summary>このカードを今の自ターンで既に使ったか。</summary>
    public bool IsCardUsed(int cardIndex) => _usedCards[cardIndex];

    /// <summary>
    /// 自ターン開始の処理。旧バリアと使用済み状態を戻し、保存マナを持ち越し分として加えてから新たに引く。
    /// </summary>
    internal void StartTurn(IEnumerable<Mana> drawn)
    {
        Barrier = 0;
        Array.Clear(_usedCards);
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

    internal void Pay(int cardIndex, IEnumerable<Mana> paid)
    {
        foreach (var mana in paid)
        {
            _availableMana.Remove(mana);
        }

        _usedCards[cardIndex] = true;
    }

    /// <summary>バリアで先に吸収し、残りをHPから引く。</summary>
    internal void TakeDamage(int amount)
    {
        var absorbed = Math.Min(Barrier, amount);
        Barrier -= absorbed;
        Hp = Math.Max(0, Hp - (amount - absorbed));
    }

    internal void GainBarrier(int amount) => Barrier += amount;
}
