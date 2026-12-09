using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Combat;

/// <summary>
/// 途中の状態から戦闘を組み立てるテスト用のビルダー。袋の並びと手番の回し方で状態を作らずに、HP・バリア・手札・使えるマナなどを直接指定する。
/// 手番の陣営の自ターンの途中から始まり、自ターン開始の処理（抽選など）はしない。
/// マナIDは、英雄の使えるマナ（持ち越し分→当ターン抽選分）→英雄のプール→敵の使えるマナ→敵のプールの順に1から振る。
/// </summary>
internal sealed class BattleStateBuilder
{
    public CombatantState Hero { get; init; } = new();

    public CombatantState Enemy { get; init; } = new();

    public Side ActiveSide { get; init; } = Side.Hero;

    public Random Random { get; init; } = new ScriptedRandom();

    public Battle Build()
    {
        var nextId = 1;
        var hero = Hero.Build(ref nextId);
        var enemy = Enemy.Build(ref nextId);
        return new Battle(hero, enemy, ActiveSide, Random);
    }
}

/// <summary>陣営1つの途中の状態。指定しない項目は、戦闘開始直後の相当の値（HP40・バリア0・テスト用の手札・標準の袋・抽選3・プール上限2）。</summary>
internal sealed record CombatantState
{
    public int Hp { get; init; } = CombatTestSupport.Hp;

    public int Barrier { get; init; }

    /// <summary>使えるもの（手札のカード、または固有行動）。</summary>
    public IReadOnlyList<Playable> Hand { get; init; } = TestCards.Hand();

    public int DrawCount { get; init; } = CombatTestSupport.DrawCount;

    public int MaxPoolSize { get; init; } = CombatTestSupport.MaxPoolSize;

    /// <summary>使えるマナのうち、当ターン抽選分の色。</summary>
    public IReadOnlyList<ManaColor> Available { get; init; } = [];

    /// <summary>使えるマナのうち、前の自ターンから持ち越した分の色。</summary>
    public IReadOnlyList<ManaColor> Carried { get; init; } = [];

    /// <summary>次の自ターン開始を待っている保存マナの色。</summary>
    public IReadOnlyList<ManaColor> Pool { get; init; } = [];

    /// <summary>この自ターンに使ったもの。</summary>
    public IReadOnlyList<PlayableId> Used { get; init; } = [];

    public IReadOnlyList<ManaColor> BagComposition { get; init; } = CombatTestSupport.StandardBag;

    /// <summary>袋に残っている中身。null なら補充用構成と同じ（詰め直した直後）。</summary>
    public IReadOnlyList<ManaColor>? BagContents { get; init; }

    /// <summary>付いている待機効果。</summary>
    public IReadOnlyList<PendingEffect> PendingEffects { get; init; } = [];

    /// <summary>陣営の特性。</summary>
    public IReadOnlyList<ICombatantTrait> Traits { get; init; } = [];

    internal Combatant Build(ref int nextId)
    {
        var available = new List<Mana>();
        foreach (var color in Carried)
        {
            available.Add(new Mana(new ManaId(nextId++), color, IsCarried: true));
        }

        foreach (var color in Available)
        {
            available.Add(new Mana(new ManaId(nextId++), color, IsCarried: false));
        }

        var pool = new List<Mana>();
        foreach (var color in Pool)
        {
            pool.Add(new Mana(new ManaId(nextId++), color, IsCarried: false));
        }

        return new Combatant(
            new CombatantSetup(Hp, Hand, BagComposition, DrawCount, MaxPoolSize, Traits),
            Hp,
            Barrier,
            available,
            pool,
            Used,
            BagContents ?? BagComposition,
            PendingEffects);
    }
}
