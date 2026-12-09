using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;

namespace ThroneOfSuccession.Core.Tests.Cards;

// M4-CARD-001（SPEC 2ee547931eb20b4b6a9d303197b7e54aadaacd47）の6種と、M4-BAT-004のうち種類の固定・本体解決まで
public class CardCatalogTests
{
    // SPECの表をそのまま写した期待値。コード側の定義とは独立に書く。種類IDは採用した構造案（Issue #14）の一覧による。
    public static TheoryData<string, string, CardKind, CardStyle, CostSlot[], int, int, int, int> SpecTable { get; } = new()
    {
        { "basic_attack", "基本攻撃", CardKind.Attack, CardStyle.Common, [CostSlot.Red], 4, 6, 0, 0 },
        { "basic_defense", "基本防御", CardKind.Defense, CardStyle.Common, [CostSlot.Blue], 0, 0, 3, 5 },
        { "slash", "斬撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red], 5, 7, 0, 0 },
        { "heavy_blow", "重撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Red], 11, 14, 0, 0 },
        { "ward", "結界", CardKind.Defense, CardStyle.Guard, [CostSlot.Blue], 0, 0, 4, 6 },
        { "power_strike", "強撃", CardKind.Attack, CardStyle.Power, [CostSlot.Red, CostSlot.Any], 9, 12, 0, 0 },
    };

    // 数値だけではないカード（M4-CARD-001、SPEC 23d66fb0f89f83eaca378e779b5107bbb8d8d739）。効果の値は各カードのテストで確かめる。
    public static TheoryData<string, string, CardKind, CardStyle, CostSlot[]> EffectCardTable { get; } = new()
    {
        { "basic_support", "基本補助", CardKind.Support, CardStyle.Common, [CostSlot.Yellow] },
        { "parry", "受け流し", CardKind.Defense, CardStyle.Guard, [CostSlot.Blue] },
        { "branch_art", "分岐術", CardKind.Support, CardStyle.Technique, [CostSlot.Yellow, CostSlot.Any] },

        // 初代王のデッキの増幅（通常版。M4-ENEMY-003・CARD-005）。流派はM4-CARD-001の増幅の分類（技）。
        { "amplify", "増幅", CardKind.Support, CardStyle.Technique, [CostSlot.Yellow, CostSlot.Any] },
    };

    [Theory]
    [MemberData(nameof(EffectCardTable))]
    public void 数値だけではないカードの種類IDと名前と種類と流派とコストがSPECどおり(string id, string name, CardKind kind, CardStyle style, CostSlot[] cost)
    {
        var definition = CardCatalog.Get(new CardId(id));

        Assert.Equal(id, definition.Id.Value);
        Assert.Equal(name, definition.Name);
        Assert.Equal(kind, definition.Kind);
        Assert.Equal(style, definition.Style);
        Assert.Equal(cost, definition.Cost);
    }

    [Theory]
    [MemberData(nameof(SpecTable))]
    public void 定義の種類IDと名前と種類と流派とコストと通常値と強化後の値がSPECどおり(
        string id, string name, CardKind kind, CardStyle style, CostSlot[] cost,
        int damage, int upgradedDamage, int barrier, int upgradedBarrier)
    {
        var definition = CardCatalog.Get(new CardId(id));

        Assert.Equal(id, definition.Id.Value);
        Assert.Equal(name, definition.Name);
        Assert.Equal(kind, definition.Kind);
        Assert.Equal(style, definition.Style);
        Assert.Equal(cost, definition.Cost);
        // 6種はどれも数値だけのカードなので、共通効果に数値を持たせる。
        var effect = Assert.IsType<FixedEffect>(definition.Effect);
        Assert.Equal(new Upgradable<int>(damage, upgradedDamage), effect.Damage);
        Assert.Equal(new Upgradable<int>(barrier, upgradedBarrier), effect.Barrier);
    }

    [Theory]
    [MemberData(nameof(SpecTable))]
    public void 通常の個体と強化後の個体は解決する数値と名称の強化記号だけが違い種類と流派とコストは変わらない(
        string id, string name, CardKind kind, CardStyle style, CostSlot[] cost,
        int damage, int upgradedDamage, int barrier, int upgradedBarrier)
    {
        var definition = CardCatalog.Get(new CardId(id));

        var normal = new CardInstance(new(1), definition, isUpgraded: false);
        var upgraded = new CardInstance(new(2), definition, isUpgraded: true);

        Assert.Equal(name, normal.Name);
        Assert.Equal(name + "＋", upgraded.Name);
        foreach (var card in new[] { normal, upgraded })
        {
            Assert.Same(definition, card.Definition);
            Assert.Equal(kind, card.Kind);
            Assert.Equal(style, card.Style);
            Assert.Equal(cost, card.Cost);
        }

        // 個体は数値を持たないので、その個体を途中の状態の戦闘で実際に使い、相手のHPと自分のバリアの増減で確かめる。
        Assert.Equal((damage, barrier), Resolve(normal));
        Assert.Equal((upgradedDamage, upgradedBarrier), Resolve(upgraded));
    }

    /// <summary>コストどおりのマナを持たせた英雄の自ターンからこの個体を使い、（相手が受けたダメージ, 自分が得たバリア）を返す。</summary>
    private static (int Damage, int Barrier) Resolve(CardInstance card)
    {
        var others = Enumerable.Range(10, CombatTestSupport.HandSize - 1)
            .Select(i => new CardInstance(new(i), CardCatalog.Slash, isUpgraded: false));
        var available = card.Cost.Select(slot => slot switch
        {
            CostSlot.Blue => ManaColor.Blue,
            CostSlot.Yellow => ManaColor.Yellow,
            _ => ManaColor.Red,
        }).ToArray();
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [card, .. others], Available = available },
            Enemy = new() { Hp = 100 },
        }.Build();

        battle.Play(new(card.Id, [.. battle.Hero.AvailableMana.Select(m => m.Id)]));

        return (100 - battle.Enemy.Hp, battle.Hero.Barrier);
    }

    [Fact]
    public void カタログには対象のカードだけがあり種類IDは重複しない()
    {
        var expected = SpecTable.Select(row => (string)row[0]).Concat(EffectCardTable.Select(row => (string)row[0])).Order();

        Assert.Equal(expected, CardCatalog.All.Select(d => d.Id.Value).Order());
        Assert.Equal(CardCatalog.All.Count, CardCatalog.All.Select(d => d.Id).Distinct().Count());
    }

    [Fact]
    public void 名前付きの定義と種類IDから引いた定義は同じもの()
    {
        Assert.Same(CardCatalog.HeavyBlow, CardCatalog.Get(new CardId("heavy_blow")));
        Assert.All(CardCatalog.All, d => Assert.Same(d, CardCatalog.Get(d.Id)));
    }

    [Fact]
    public void カタログにない種類IDは例外()
    {
        Assert.Throws<KeyNotFoundException>(() => CardCatalog.Get(new CardId("unknown_card")));
    }

    [Fact]
    public void 定義のコストと定義の一覧はキャストしても書き換えられない()
    {
        var cost = (IList<CostSlot>)CardCatalog.PowerStrike.Cost;
        var all = (IList<CardDefinition>)CardCatalog.All;

        Assert.Throws<NotSupportedException>(() => cost[0] = CostSlot.Blue);
        Assert.Throws<NotSupportedException>(() => all[0] = CardCatalog.Ward);
    }

    // ---- 戦闘での解決（支払い確定 → カード本体 → 勝敗判定） ----

    private static readonly CardInstanceId BasicAttackId = new(1);
    private static readonly CardInstanceId HeavyBlowPlusId = new(2);
    private static readonly CardInstanceId WardId = new(3);
    private static readonly CardInstanceId PowerStrikeId = new(4);
    private static readonly CardInstanceId BasicDefenseId = new(5);

    private static IReadOnlyList<CardInstance> Hand() =>
    [
        new(BasicAttackId, CardCatalog.BasicAttack, isUpgraded: false),
        new(HeavyBlowPlusId, CardCatalog.HeavyBlow, isUpgraded: true),
        new(WardId, CardCatalog.Ward, isUpgraded: false),
        new(PowerStrikeId, CardCatalog.PowerStrike, isUpgraded: false),
        new(BasicDefenseId, CardCatalog.BasicDefense, isUpgraded: false),
    ];

    /// <summary>常に0を返す乱数なので、袋は構成の先頭から順に引かれる。</summary>
    private sealed class FirstRandom : Random
    {
        public override int Next(int maxValue) => 0;
    }

    private static Battle Create(ManaColor[] heroBag, ManaColor[] enemyBag, int enemyHp = 40) =>
        new(
            new CombatantSetup(40, Hand(), heroBag, CombatTestSupport.DrawCount, CombatTestSupport.MaxPoolSize),
            new CombatantSetup(enemyHp, Hand(), enemyBag, CombatTestSupport.DrawCount, CombatTestSupport.MaxPoolSize),
            new FirstRandom());

    private static ManaId Id(Battle battle, int index) => battle.Active.AvailableMana[index].Id;

    [Fact]
    public void 攻撃カードの直接ダメージは相手のHPを減らす()
    {
        var battle = Create([ManaColor.Red, ManaColor.Red, ManaColor.Red], [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue]);

        battle.Play(new(BasicAttackId, [Id(battle, 0)]));
        Assert.Equal(36, battle.Enemy.Hp);

        // 強化後の個体は強化後の値で解決する。
        battle.Play(new(HeavyBlowPlusId, [Id(battle, 0), Id(battle, 1)]));
        Assert.Equal(22, battle.Enemy.Hp);
    }

    [Fact]
    public void 防御カードのバリアは相手の直接ダメージを先に吸収する()
    {
        var battle = Create([ManaColor.Red, ManaColor.Red, ManaColor.Blue], [ManaColor.Blue, ManaColor.Blue, ManaColor.Red]);
        battle.EndTurn([]);

        // 敵：結界4＋基本防御3でバリア7。
        battle.Play(new(WardId, [Id(battle, 0)]));
        battle.Play(new(BasicDefenseId, [Id(battle, 0)]));
        Assert.Equal(7, battle.Enemy.Barrier);
        battle.EndTurn([]);

        // 英雄：基本攻撃4はすべて吸収、強撃9は残りバリア3で吸収し6がHPへ。
        battle.Play(new(BasicAttackId, [Id(battle, 0)]));
        Assert.Equal((40, 3), (battle.Enemy.Hp, battle.Enemy.Barrier));
        battle.Play(new(PowerStrikeId, [Id(battle, 0), Id(battle, 1)]));
        Assert.Equal((34, 0), (battle.Enemy.Hp, battle.Enemy.Barrier));
    }

    [Theory]
    [InlineData(ManaColor.Red)]
    [InlineData(ManaColor.Blue)]
    [InlineData(ManaColor.Yellow)]
    public void 強撃は赤と任意の色の別個体で支払える(ManaColor anyColor)
    {
        var battle = Create([ManaColor.Red, anyColor, ManaColor.Yellow], [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue]);
        ManaId red = Id(battle, 0), other = Id(battle, 1);

        Assert.False(battle.CanPlay(new(PowerStrikeId, [red])));
        Assert.False(battle.CanPlay(new(PowerStrikeId, [red, red])));

        battle.Play(new(PowerStrikeId, [red, other]));

        Assert.Equal(31, battle.Enemy.Hp);
    }

    [Fact]
    public void 強撃の赤枠は赤以外では満たせない()
    {
        var battle = Create([ManaColor.Blue, ManaColor.Yellow, ManaColor.Blue], [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue]);

        Assert.False(battle.CanPlay(new(PowerStrikeId, [Id(battle, 0), Id(battle, 1)])));
    }

    [Fact]
    public void 本体の直接ダメージで相手のHPが0になれば勝敗が確定しそれ以降は使えない()
    {
        var battle = Create([ManaColor.Red, ManaColor.Red, ManaColor.Blue], [ManaColor.Blue, ManaColor.Blue, ManaColor.Blue], enemyHp: 4);

        battle.Play(new(BasicAttackId, [Id(battle, 0)]));

        Assert.Equal(0, battle.Enemy.Hp);
        Assert.Equal(Side.Hero, battle.Winner);
        Assert.Throws<InvalidOperationException>(() => battle.Play(new(WardId, [Id(battle, 1)])));
    }
}
