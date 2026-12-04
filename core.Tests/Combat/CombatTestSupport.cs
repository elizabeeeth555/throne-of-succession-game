using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Combat;

/// <summary>
/// 戦闘の共通土台（支払い・合法性・ターン・バリアとHP・プール）を確かめるための最小限のテスト用カード。
/// カタログの数値の調整に引きずられないよう、名前は性質（コストと効果）で付け、値はテストの中だけで決める。
/// 種類・流派は共通土台の結果に影響しない。
/// </summary>
internal static class TestCards
{
    public static CardDefinition Red1Damage6Definition { get; } =
        Define("test_red1_damage6", "赤1・6ダメージ", CardKind.Attack, [CostSlot.Red], damage: 6, barrier: 0);

    public static CardDefinition Red2Damage14Definition { get; } =
        Define("test_red2_damage14", "赤2・14ダメージ", CardKind.Attack, [CostSlot.Red, CostSlot.Red], damage: 14, barrier: 0);

    public static CardDefinition Blue1Barrier6Definition { get; } =
        Define("test_blue1_barrier6", "青1・バリア6", CardKind.Defense, [CostSlot.Blue], damage: 0, barrier: 6);

    /// <summary>黄枠と任意枠の支払いを確かめるための効果なしカード。</summary>
    public static CardDefinition YellowAnyNoEffectDefinition { get; } =
        Define("test_yellow_any_no_effect", "黄＋任意・効果なし", CardKind.Support, [CostSlot.Yellow, CostSlot.Any], damage: 0, barrier: 0);

    public static CardInstance Red1Damage6 { get; } = new(new(1), Red1Damage6Definition, isUpgraded: false);

    public static CardInstance Red2Damage14 { get; } = new(new(2), Red2Damage14Definition, isUpgraded: false);

    public static CardInstance Blue1Barrier6 { get; } = new(new(3), Blue1Barrier6Definition, isUpgraded: false);

    public static CardInstance YellowAnyNoEffect { get; } = new(new(4), YellowAnyNoEffectDefinition, isUpgraded: false);

    /// <summary>同じ定義の2枚目（別の個体）。</summary>
    public static CardInstance SecondBlue1Barrier6 { get; } = new(new(5), Blue1Barrier6Definition, isUpgraded: false);

    public static IReadOnlyList<CardInstance> Hand() => [Red1Damage6, Red2Damage14, Blue1Barrier6, YellowAnyNoEffect, SecondBlue1Barrier6];

    private static CardDefinition Define(string id, string name, CardKind kind, CostSlot[] cost, int damage, int barrier) =>
        new(new CardId(id), name, kind, CardStyle.Common, cost, new DamageAndBarrierEffect(damage, barrier));
}

/// <summary>
/// テスト用カードの効果：決めた値の直接・通常のダメージを与え、バリアを得る。固有の選択も、固有の合法性の条件も持たない。
/// カタログの効果（content）から切り離し、共通土台のテストが効果の実装の変更に引きずられないようにする。
/// </summary>
internal sealed class DamageAndBarrierEffect(int damage, int barrier) : ICardEffect
{
    public string? FindError(Usage usage) => usage.Choice is null ? null : "選択を受け付けません。";

    public void Resolve(Usage usage, EffectContext context)
    {
        context.DealDamage(damage, DamageOrigin.Direct, DamageMitigation.Normal);
        context.GainBarrier(barrier);
    }
}

/// <summary>解決の中身をテストごとに決める効果。固有の選択も、固有の合法性の条件も持たない。</summary>
internal sealed class ActionEffect(Action<EffectContext> resolve) : ICardEffect
{
    public string? FindError(Usage usage) => null;

    public void Resolve(Usage usage, EffectContext context) => resolve(context);
}

/// <summary>決めた順に値を返す乱数。用意した値を使い切った後は常に0（袋の残りの先頭）を返す。</summary>
internal sealed class ScriptedRandom(params int[] values) : Random
{
    private int _next;

    /// <summary>Next が呼ばれた回数。</summary>
    public int Calls { get; private set; }

    /// <summary>直前の呼び出しで渡された上限（袋の残数）。</summary>
    public int LastMaxValue { get; private set; }

    public override int Next(int maxValue)
    {
        Calls++;
        LastMaxValue = maxValue;
        return _next < values.Length ? values[_next++] : 0;
    }
}

internal static class CombatTestSupport
{
    public const int Hp = 40;

    /// <summary>テスト用の陣営の手札の枚数（英雄と同じ値。M4-BAT-001）。</summary>
    public const int HandSize = 5;

    /// <summary>テスト用の陣営の抽選数（英雄と同じ値。M4-BAT-002）。</summary>
    public const int DrawCount = 3;

    /// <summary>テスト用の陣営のプール上限（英雄と同じ値。M4-BAT-002）。</summary>
    public const int MaxPoolSize = 2;

    public static readonly ManaColor[] StandardBag =
    [
        ManaColor.Red, ManaColor.Red, ManaColor.Red,
        ManaColor.Blue, ManaColor.Blue, ManaColor.Blue,
        ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow,
    ];

    public static CombatantSetup Setup(IReadOnlyList<ManaColor>? bag = null, int hp = Hp) =>
        new(hp, TestCards.Hand(), bag ?? StandardBag, DrawCount, MaxPoolSize);

    /// <summary>
    /// 乱数が常に0を返すとき、袋は構成の先頭から順に引かれる。各陣営の袋の並びで引くマナを固定する。
    /// </summary>
    public static Battle Create(
        IReadOnlyList<ManaColor>? heroBag = null,
        IReadOnlyList<ManaColor>? enemyBag = null,
        int heroHp = Hp,
        int enemyHp = Hp,
        Random? random = null) =>
        new(Setup(heroBag, heroHp), Setup(enemyBag, enemyHp), random ?? new ScriptedRandom());

    /// <summary>
    /// 英雄が赤1で <paramref name="effect"/> のカードを使える状態の戦闘を組み立てる（英雄の手番の途中、使えるマナは赤1個）。
    /// </summary>
    public static (Battle Battle, CardInstance Card) CreateWithEffect(ICardEffect effect, CombatantState? enemy = null, Random? random = null)
    {
        var card = new CardInstance(new(10), new CardDefinition(new("test_red1_scripted"), "赤1・テストごとの効果", CardKind.Attack, CardStyle.Common, [CostSlot.Red], effect), isUpgraded: false);
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [TestCards.Red1Damage6, TestCards.Red2Damage14, TestCards.Blue1Barrier6, TestCards.YellowAnyNoEffect, card], Available = [ManaColor.Red] },
            Enemy = enemy ?? new(),
            Random = random ?? new ScriptedRandom(),
        }.Build();
        return (battle, card);
    }

    /// <summary><see cref="CreateWithEffect"/> のカードを、使えるマナの赤1個で使う。</summary>
    public static void PlayScripted(Battle battle, CardInstance card) => battle.Play(new(card.Id, Ids(battle, ManaColor.Red)));

    /// <summary>手番の陣営の使えるマナから、指定色の未使用個体を前から順に選ぶ。</summary>
    public static ManaId[] Ids(Battle battle, params ManaColor[] colors)
    {
        var remaining = battle.Active.AvailableMana.ToList();
        var ids = new ManaId[colors.Length];
        for (var i = 0; i < colors.Length; i++)
        {
            var mana = remaining.First(m => m.Color == colors[i]);
            remaining.Remove(mana);
            ids[i] = mana.Id;
        }

        return ids;
    }

    /// <summary>相手に何もさせずに手番を1周させ、元の陣営の自ターンに戻す。</summary>
    public static void PassRound(Battle battle)
    {
        battle.EndTurn([]);
        battle.EndTurn([]);
    }

    /// <summary>状態が変わっていないことを比べるための文字列表現。</summary>
    public static string Snapshot(Battle battle) =>
        string.Join(" | ",
            $"手番={battle.ActiveSide}",
            $"勝者={battle.Winner}",
            Describe(battle.Hero),
            Describe(battle.Enemy));

    private static string Describe(Combatant c) =>
        string.Join(";",
            $"HP={c.Hp}",
            $"B={c.Barrier}",
            $"使用={string.Join(",", c.Playables.Select(p => c.IsUsed(p.Key)))}",
            $"使える={string.Join(",", c.AvailableMana)}",
            $"プール={string.Join(",", c.Pool)}",
            $"袋={string.Join(",", Enum.GetValues<ManaColor>().Select(c.Bag.CountOf))}",
            $"履歴={string.Join(",", c.TurnRecord.Plays.Select(p => $"{p.Used.Key}[{string.Join("/", p.Paid.Select(m => m.Id))}]{{{string.Join("/", p.BodyDamage)}}}"))}");
}
