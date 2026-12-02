using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.M4;

namespace ThroneOfSuccession.Core.Tests.M4;

// M4-CARD-001（SPEC 7f4c2184b9cea97086447cf072f3804fd2cc1172）の6種と、M4-BAT-004のうち種類の固定・本体解決まで
public class M4CardsTests
{
    private static readonly Dictionary<string, M4CardDefinition> Definitions = new()
    {
        ["基本攻撃"] = M4Cards.BasicAttack,
        ["基本防御"] = M4Cards.BasicDefense,
        ["斬撃"] = M4Cards.Slash,
        ["重撃"] = M4Cards.HeavyBlow,
        ["結界"] = M4Cards.Ward,
        ["強撃"] = M4Cards.PowerStrike,
    };

    // SPECの表をそのまま写した期待値。コード側の定義とは独立に書く。
    public static TheoryData<string, CardKind, CardStyle, CostSlot[], int, int, int, int> SpecTable { get; } = new()
    {
        { "基本攻撃", CardKind.Attack, CardStyle.Common, [CostSlot.Red], 4, 6, 0, 0 },
        { "基本防御", CardKind.Defense, CardStyle.Common, [CostSlot.Blue], 0, 0, 3, 5 },
        { "斬撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red], 5, 7, 0, 0 },
        { "重撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Red], 11, 14, 0, 0 },
        { "結界", CardKind.Defense, CardStyle.Guard, [CostSlot.Blue], 0, 0, 4, 6 },
        { "強撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Any], 9, 12, 0, 0 },
    };

    [Theory]
    [MemberData(nameof(SpecTable))]
    public void 定義の種類と流派とコストと通常値と強化後の値がSPECどおり(
        string name, CardKind kind, CardStyle style, CostSlot[] cost,
        int damage, int upgradedDamage, int barrier, int upgradedBarrier)
    {
        var definition = Definitions[name];

        Assert.Equal(name, definition.Name);
        Assert.Equal(kind, definition.Kind);
        Assert.Equal(style, definition.Style);
        Assert.Equal(cost, definition.Cost);
        Assert.Equal(damage, definition.DirectDamage);
        Assert.Equal(upgradedDamage, definition.UpgradedDirectDamage);
        Assert.Equal(barrier, definition.Barrier);
        Assert.Equal(upgradedBarrier, definition.UpgradedBarrier);
    }

    [Theory]
    [MemberData(nameof(SpecTable))]
    public void 通常の個体と強化後の個体は数値と名称の強化記号だけが違い種類と流派とコストは変わらない(
        string name, CardKind kind, CardStyle style, CostSlot[] cost,
        int damage, int upgradedDamage, int barrier, int upgradedBarrier)
    {
        var definition = Definitions[name];

        var normal = definition.CreateCard(upgraded: false);
        var upgraded = definition.CreateCard(upgraded: true);

        Assert.Equal(name, normal.Name);
        Assert.Equal(name + "＋", upgraded.Name);
        foreach (var card in new[] { normal, upgraded })
        {
            Assert.Equal(kind, card.Kind);
            Assert.Equal(style, card.Style);
            Assert.Equal(cost, card.Cost);
        }

        Assert.Equal((damage, barrier), (normal.DirectDamage, normal.Barrier));
        Assert.Equal((upgradedDamage, upgradedBarrier), (upgraded.DirectDamage, upgraded.Barrier));
    }

    [Fact]
    public void 対象の6種がすべて定義されている()
    {
        Assert.Equal(SpecTable.Count(), Definitions.Count);
        Assert.Equal(Definitions.Count, Definitions.Values.Distinct().Count());
    }

    [Fact]
    public void 定義のコストはキャストしても書き換えられない()
    {
        var cost = (IList<CostSlot>)M4Cards.PowerStrike.Cost;

        Assert.Throws<NotSupportedException>(() => cost[0] = CostSlot.Blue);
    }

    // ---- 戦闘での解決（支払い確定 → カード本体 → 勝敗判定） ----

    private const int BasicAttackIndex = 0;
    private const int HeavyBlowPlusIndex = 1;
    private const int WardIndex = 2;
    private const int PowerStrikeIndex = 3;
    private const int BasicDefenseIndex = 4;

    private static IReadOnlyList<Card> Hand() =>
    [
        M4Cards.BasicAttack.CreateCard(upgraded: false),
        M4Cards.HeavyBlow.CreateCard(upgraded: true),
        M4Cards.Ward.CreateCard(upgraded: false),
        M4Cards.PowerStrike.CreateCard(upgraded: false),
        M4Cards.BasicDefense.CreateCard(upgraded: false),
    ];

    /// <summary>常に0を返す乱数なので、袋は構成の先頭から順に引かれる。</summary>
    private sealed class FirstRandom : Random
    {
        public override int Next(int maxValue) => 0;
    }

    private static Battle Create(ManaColor[] heroBag, ManaColor[] enemyBag, int enemyHp = 40) =>
        new(new CombatantSetup(40, Hand(), heroBag), new CombatantSetup(enemyHp, Hand(), enemyBag), new FirstRandom());

    private static int Id(Battle battle, int index) => battle.Active.AvailableMana[index].Id;

    [Fact]
    public void 攻撃カードの直接ダメージは相手のHPを減らす()
    {
        var battle = Create([ManaColor.Red, ManaColor.Red, ManaColor.Red], [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue]);

        battle.PlayCard(BasicAttackIndex, [Id(battle, 0)]);
        Assert.Equal(36, battle.Enemy.Hp);

        // 強化後の個体は強化後の値で解決する。
        battle.PlayCard(HeavyBlowPlusIndex, [Id(battle, 0), Id(battle, 1)]);
        Assert.Equal(22, battle.Enemy.Hp);
    }

    [Fact]
    public void 防御カードのバリアは相手の直接ダメージを先に吸収する()
    {
        var battle = Create([ManaColor.Red, ManaColor.Red, ManaColor.Blue], [ManaColor.Blue, ManaColor.Blue, ManaColor.Red]);
        battle.EndTurn([]);

        // 敵：結界4＋基本防御3でバリア7。
        battle.PlayCard(WardIndex, [Id(battle, 0)]);
        battle.PlayCard(BasicDefenseIndex, [Id(battle, 0)]);
        Assert.Equal(7, battle.Enemy.Barrier);
        battle.EndTurn([]);

        // 英雄：基本攻撃4はすべて吸収、強撃9は残りバリア3で吸収し6がHPへ。
        battle.PlayCard(BasicAttackIndex, [Id(battle, 0)]);
        Assert.Equal((40, 3), (battle.Enemy.Hp, battle.Enemy.Barrier));
        battle.PlayCard(PowerStrikeIndex, [Id(battle, 0), Id(battle, 1)]);
        Assert.Equal((34, 0), (battle.Enemy.Hp, battle.Enemy.Barrier));
    }

    [Theory]
    [InlineData(ManaColor.Red)]
    [InlineData(ManaColor.Blue)]
    [InlineData(ManaColor.Yellow)]
    public void 強撃は赤と任意の色の別個体で支払える(ManaColor anyColor)
    {
        var battle = Create([ManaColor.Red, anyColor, ManaColor.Yellow], [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue]);
        int red = Id(battle, 0), other = Id(battle, 1);

        Assert.False(battle.CanPlayCard(PowerStrikeIndex, [red]));
        Assert.False(battle.CanPlayCard(PowerStrikeIndex, [red, red]));

        battle.PlayCard(PowerStrikeIndex, [red, other]);

        Assert.Equal(31, battle.Enemy.Hp);
    }

    [Fact]
    public void 強撃の赤枠は赤以外では満たせない()
    {
        var battle = Create([ManaColor.Blue, ManaColor.Yellow, ManaColor.Blue], [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue]);

        Assert.False(battle.CanPlayCard(PowerStrikeIndex, [Id(battle, 0), Id(battle, 1)]));
    }

    [Fact]
    public void 本体の直接ダメージで相手のHPが0になれば勝敗が確定しそれ以降は使えない()
    {
        var battle = Create([ManaColor.Red, ManaColor.Red, ManaColor.Blue], [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue], enemyHp: 4);

        battle.PlayCard(BasicAttackIndex, [Id(battle, 0)]);

        Assert.Equal(0, battle.Enemy.Hp);
        Assert.Equal(Side.Hero, battle.Winner);
        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(WardIndex, [Id(battle, 1)]));
    }
}
