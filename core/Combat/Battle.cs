namespace ThroneOfSuccession.Core.Combat;

/// <summary>陣営。</summary>
public enum Side
{
    Hero,
    Enemy,
}

/// <summary>
/// 戦闘の共通土台（1対1・交互ターン・マナ袋・支払い・マナプール・バリアとHP）。
/// 具体的なカード・敵は持たず、呼び出し側から渡されたものを解決する。
/// 英雄・敵どちらの操作も、手番の陣営に対する同じ操作として呼び出す。
/// </summary>
public sealed class Battle
{
    /// <summary>常時保持する手札の枚数。</summary>
    public const int HandSize = 5;

    /// <summary>自ターン開始時に袋から引く個数。</summary>
    public const int DrawPerTurn = 3;

    /// <summary>自ターン終了時にマナプールへ保存できる最大個数。</summary>
    public const int MaxPoolSize = 2;

    // 乱数は外から渡し、テストで引く順番を固定できるようにする。
    private readonly Random _random;
    private int _nextManaId = 1;

    /// <summary>戦闘を開始し、先手の英雄の自ターンを始める（マナを引く）。</summary>
    public Battle(CombatantSetup hero, CombatantSetup enemy, Random random)
    {
        ArgumentNullException.ThrowIfNull(random);
        Hero = new Combatant(hero);
        Enemy = new Combatant(enemy);
        _random = random;

        ActiveSide = Side.Hero;
        StartTurn(Hero);
    }

    public Combatant Hero { get; }

    public Combatant Enemy { get; }

    /// <summary>手番の陣営。</summary>
    public Side ActiveSide { get; private set; }

    public Combatant Active => Get(ActiveSide);

    public Combatant Opponent => Get(Other(ActiveSide));

    /// <summary>勝者。決着していなければ null。</summary>
    public Side? Winner { get; private set; }

    public bool IsOver => Winner is not null;

    public Combatant Get(Side side) => side == Side.Hero ? Hero : Enemy;

    /// <summary>
    /// 手番の陣営がこのカードをこの支払いで使えるか。
    /// <paramref name="manaIds"/> は印字コストの左から右の各枠に割り当てる実マナのIDで、枠と同じ順に並べる。
    /// </summary>
    public bool CanPlayCard(int cardIndex, IReadOnlyList<ManaId> manaIds) => FindPlayError(cardIndex, manaIds) is null;

    /// <summary>
    /// 手番の陣営がカードを使う。支払い・効果を確定してから状態を変えるので、不正な指定では何も変わらない。
    /// </summary>
    /// <returns>支払った実マナ（印字コストの左から右の順）。</returns>
    /// <exception cref="InvalidOperationException">決着後、使用済み、支払いが不正など、使えない場合。</exception>
    public IReadOnlyList<Mana> PlayCard(int cardIndex, IReadOnlyList<ManaId> manaIds)
    {
        var error = FindPlayError(cardIndex, manaIds);
        if (error is not null)
        {
            throw new InvalidOperationException(error);
        }

        var active = Active;
        var card = active.Cards[cardIndex];
        var paid = manaIds.Select(id => active.AvailableMana.Single(m => m.Id == id)).ToArray();

        // 解決順：支払い確定 → カード本体 → 勝敗判定（M4-BAT-004のうち、強化マナ・誘発・刻印より前の段）。
        active.Pay(cardIndex, paid);
        if (card.DirectDamage > 0)
        {
            Opponent.TakeDamage(card.DirectDamage);
        }

        if (card.Barrier > 0)
        {
            active.GainBarrier(card.Barrier);
        }

        // カードを使えるのは手番の陣営だけで、自分のHPを減らす効果は持たないため、相手のHPだけを見ればよい。
        if (Opponent.Hp == 0)
        {
            Winner = ActiveSide;
        }

        return paid;
    }

    /// <summary>
    /// 手番の陣営の自ターンを終える。保存しなかったマナと使わなかった持ち越しマナは消滅し、相手の自ターンが始まる。
    /// </summary>
    /// <param name="poolManaIds">マナプールへ保存する、未使用の当ターン抽選分のID（0〜<see cref="MaxPoolSize"/>個）。</param>
    /// <exception cref="InvalidOperationException">決着後、または保存の指定が不正な場合。</exception>
    public void EndTurn(IReadOnlyList<ManaId> poolManaIds)
    {
        ArgumentNullException.ThrowIfNull(poolManaIds);
        if (IsOver)
        {
            throw new InvalidOperationException("戦闘は決着しています。");
        }

        if (poolManaIds.Count > MaxPoolSize)
        {
            throw new InvalidOperationException($"マナプールに保存できるのは{MaxPoolSize}個までです。");
        }

        if (poolManaIds.Distinct().Count() != poolManaIds.Count)
        {
            throw new InvalidOperationException("同じマナを重複して保存できません。");
        }

        var active = Active;
        var saved = new List<Mana>();
        foreach (var id in poolManaIds)
        {
            var mana = active.AvailableMana.SingleOrDefault(m => m.Id == id)
                ?? throw new InvalidOperationException($"使えるマナにID {id} がありません。");
            if (mana.IsCarried)
            {
                throw new InvalidOperationException("持ち越したマナは再保存できません。");
            }

            saved.Add(mana);
        }

        active.EndTurn(saved);
        ActiveSide = Other(ActiveSide);
        StartTurn(Active);
    }

    private void StartTurn(Combatant combatant)
    {
        var drawn = new List<Mana>(DrawPerTurn);
        for (var i = 0; i < DrawPerTurn; i++)
        {
            drawn.Add(new Mana(new ManaId(_nextManaId++), combatant.Bag.Draw(_random), IsCarried: false));
        }

        combatant.StartTurn(drawn);
    }

    private string? FindPlayError(int cardIndex, IReadOnlyList<ManaId> manaIds)
    {
        ArgumentNullException.ThrowIfNull(manaIds);
        if (IsOver)
        {
            return "戦闘は決着しています。";
        }

        var active = Active;
        if (cardIndex < 0 || cardIndex >= active.Cards.Count)
        {
            return $"カード番号 {cardIndex} は手札にありません。";
        }

        if (active.IsCardUsed(cardIndex))
        {
            return "このカードはこの自ターンに使用済みです。";
        }

        var cost = active.Cards[cardIndex].Cost;
        if (manaIds.Count != cost.Count)
        {
            return $"コスト{cost.Count}枠に対して{manaIds.Count}個のマナが指定されています。";
        }

        // 1個の実マナで複数の枠を満たすことはできない。
        if (manaIds.Distinct().Count() != manaIds.Count)
        {
            return "同じマナを複数の枠に使えません。";
        }

        for (var i = 0; i < cost.Count; i++)
        {
            var mana = active.AvailableMana.SingleOrDefault(m => m.Id == manaIds[i]);
            if (mana is null)
            {
                return $"使えるマナにID {manaIds[i]} がありません。";
            }

            if (!Satisfies(cost[i], mana.Color))
            {
                return $"コストの{i + 1}枠目（{cost[i]}）を{mana.Color}のマナでは満たせません。";
            }
        }

        return null;
    }

    private static bool Satisfies(CostSlot slot, ManaColor color) => slot switch
    {
        CostSlot.Any => true,
        CostSlot.Red => color == ManaColor.Red,
        CostSlot.Blue => color == ManaColor.Blue,
        CostSlot.Yellow => color == ManaColor.Yellow,
        _ => throw new ArgumentOutOfRangeException(nameof(slot), slot, null),
    };

    private static Side Other(Side side) => side == Side.Hero ? Side.Enemy : Side.Hero;
}
