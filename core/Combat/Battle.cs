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

    /// <summary>
    /// 途中の状態から戦闘を組み立てる（手番の陣営の自ターンの途中から始める）。自ターン開始の処理はしない。
    /// </summary>
    /// <remarks>HPが0の陣営（決着済み）は <see cref="Combatant"/> の組み立てで拒否される。</remarks>
    /// <exception cref="ArgumentException">手番でない陣営に使えるマナがある、手番の陣営にプールがある、マナIDが重複しているなど、ターンの途中としてありえない状態の場合。</exception>
    internal Battle(Combatant hero, Combatant enemy, Side activeSide, Random random)
    {
        ArgumentNullException.ThrowIfNull(hero);
        ArgumentNullException.ThrowIfNull(enemy);
        ArgumentNullException.ThrowIfNull(random);
        if (!Enum.IsDefined(activeSide))
        {
            throw new ArgumentOutOfRangeException(nameof(activeSide), activeSide, null);
        }

        Hero = hero;
        Enemy = enemy;
        _random = random;
        ActiveSide = activeSide;

        // 使えるマナは自ターン中だけ、プールは自ターン開始で使えるマナに移るので、それぞれ片方の陣営にしかない。
        if (Opponent.AvailableMana.Count > 0)
        {
            throw new ArgumentException("手番でない陣営は使えるマナを持てません。");
        }

        if (Active.Pool.Count > 0)
        {
            throw new ArgumentException("手番の陣営はプールを持てません。");
        }

        if (Active.AvailableMana.Count(m => !m.IsCarried) > DrawPerTurn
            || Active.AvailableMana.Count(m => m.IsCarried) > MaxPoolSize
            || Opponent.Pool.Count > MaxPoolSize)
        {
            throw new ArgumentException("使えるマナまたはプールの個数が上限を超えています。");
        }

        var ids = Hero.AvailableMana.Concat(Hero.Pool).Concat(Enemy.AvailableMana).Concat(Enemy.Pool).Select(m => m.Id.Value).ToArray();
        if (ids.Distinct().Count() != ids.Length)
        {
            throw new ArgumentException("マナIDが重複しています。");
        }

        _nextManaId = ids.Length == 0 ? 1 : ids.Max() + 1;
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

    /// <summary>手番の陣営がこの要求でカードを使えるか。判定だけで、状態も乱数も変えない。</summary>
    public bool CanPlayCard(PlayRequest request) => PlayLegality.TryValidate(this, request, out _, out _);

    /// <summary>
    /// 手番の陣営がカードを使う。支払い・対象・選択がすべて合法と確定してから状態を変えるので、不正な要求では何も変わらない（M4-BAT-001）。
    /// </summary>
    /// <returns>支払った実マナ（印字コストの左から右の順）。</returns>
    /// <exception cref="InvalidOperationException">決着後、使用済み、支払いや選択が不正など、使えない場合。</exception>
    public IReadOnlyList<Mana> PlayCard(PlayRequest request)
    {
        if (!PlayLegality.TryValidate(this, request, out var play, out var error))
        {
            throw new InvalidOperationException(error);
        }

        // 解決順：支払い確定 → カード本体 → 勝敗判定（M4-BAT-004のうち、強化マナ・誘発・刻印より前の段）。
        play.User.Pay(play.Card.Id, play.Paid);
        var context = new EffectContext(play.User, play.Opponent);
        try
        {
            play.Card.Definition.Effect.Resolve(play, context);
        }
        finally
        {
            // 例外で抜けた場合も含め、解決の後に効果がこのコンテキストで状態を変えられないようにする。
            context.Close();
        }

        // 効果が状態を変えられるのは EffectContext の操作（相手へのダメージ・自分のバリア）だけで、
        // 自分のHPは減らないため、相手のHPだけを見ればよい。
        if (Opponent.Hp == 0)
        {
            Winner = ActiveSide;
        }

        return play.Paid;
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

    private static Side Other(Side side) => side == Side.Hero ? Side.Enemy : Side.Hero;
}
