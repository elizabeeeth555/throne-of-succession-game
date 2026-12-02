using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Combat;

/// <summary>
/// 検証用カード。M2-007（SPEC 24bf82d）の斬撃・重撃・防御の値をテストのためだけに使う。
/// 種類・流派は戦闘の共通土台のテストでは結果に影響しないため、M2での分類に合わせて仮に付けている。
/// コア本体にはM2のカード名・数値を置かない（Issue #10）。
/// </summary>
internal static class TestCards
{
    public static Card Slash { get; } = new("斬撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red], directDamage: 6, barrier: 0);

    public static Card HeavyBlow { get; } = new("重撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Red], directDamage: 14, barrier: 0);

    public static Card Guard { get; } = new("防御", CardKind.Defense, CardStyle.Guard, [CostSlot.Blue], directDamage: 0, barrier: 6);

    /// <summary>任意枠の支払いを確かめるためだけの効果なしカード（M2-007のカードではない）。</summary>
    public static Card YellowAny { get; } = new("支払い検証（黄・任意）", CardKind.Support, CardStyle.Common, [CostSlot.Yellow, CostSlot.Any], directDamage: 0, barrier: 0);

    public const int SlashIndex = 0;
    public const int HeavyBlowIndex = 1;
    public const int GuardIndex = 2;
    public const int YellowAnyIndex = 3;
    public const int SecondGuardIndex = 4;

    public static IReadOnlyList<Card> Hand() => [Slash, HeavyBlow, Guard, YellowAny, Guard];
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

    public static readonly ManaColor[] StandardBag =
    [
        ManaColor.Red, ManaColor.Red, ManaColor.Red,
        ManaColor.Blue, ManaColor.Blue, ManaColor.Blue,
        ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow,
    ];

    public static CombatantSetup Setup(IReadOnlyList<ManaColor>? bag = null, int hp = Hp) =>
        new(hp, TestCards.Hand(), bag ?? StandardBag);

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

    /// <summary>手番の陣営の使えるマナから、指定色の未使用個体を前から順に選ぶ。</summary>
    public static int[] Ids(Battle battle, params ManaColor[] colors)
    {
        var remaining = battle.Active.AvailableMana.ToList();
        var ids = new int[colors.Length];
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
            $"使用={string.Join(",", Enumerable.Range(0, c.Cards.Count).Select(c.IsCardUsed))}",
            $"使える={string.Join(",", c.AvailableMana)}",
            $"プール={string.Join(",", c.Pool)}",
            $"袋={string.Join(",", Enum.GetValues<ManaColor>().Select(c.Bag.CountOf))}");
}
