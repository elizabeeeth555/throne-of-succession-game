using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 合法な支払い候補の列挙（M4-BAT-001「合法な支払い」、M4-UI-001「合法な実マナのみ候補、実質1通りなら自動選択」）
public class PaymentOptionsTests
{
    private static readonly ManaKind Red = new(ManaColor.Red, IsCarried: false);
    private static readonly ManaKind CarriedRed = new(ManaColor.Red, IsCarried: true);
    private static readonly ManaKind Blue = new(ManaColor.Blue, IsCarried: false);
    private static readonly ManaKind Yellow = new(ManaColor.Yellow, IsCarried: false);

    private static Battle HeroTurn(ManaColor[] available, ManaColor[]? carried = null, IReadOnlyList<PlayableId>? used = null, IReadOnlyList<PendingEffect>? pending = null) =>
        new BattleStateBuilder
        {
            Hero = new()
            {
                Available = available,
                Carried = carried ?? [],
                Used = used ?? [],
                PendingEffects = pending ?? [],
            },
        }.Build();

    [Fact]
    public void 同じ種類のマナが複数あっても実質同じ支払いは1つにまとめ並び順で先の個体を使う()
    {
        var battle = HeroTurn([ManaColor.Blue, ManaColor.Red, ManaColor.Red]);

        var option = Assert.Single(PaymentOptions.For(battle, Red1Damage6.Id));

        Assert.Equal([Red], option.Kinds);
        Assert.Equal([battle.Hero.AvailableMana[1].Id], option.Payment);
    }

    [Fact]
    public void 持ち越し分と当ターン抽選分は別の種類として挙げる()
    {
        var battle = HeroTurn([ManaColor.Red], carried: [ManaColor.Red]);

        var options = PaymentOptions.For(battle, Red1Damage6.Id);

        Assert.Equal([[CarriedRed], [Red]], options.Select(o => o.Kinds.ToArray()));
        Assert.Equal([[battle.Hero.AvailableMana[0].Id], [battle.Hero.AvailableMana[1].Id]], options.Select(o => o.Payment.ToArray()));
    }

    [Fact]
    public void 同じ印字の枠どうしの入れ替えは同じ支払いとみなす()
    {
        // 赤2のカードに、持ち越しの赤1個と当ターン抽選の赤2個。（持越・抽選）と（抽選・持越）は同じ、（抽選・抽選）は別。
        var battle = HeroTurn([ManaColor.Red, ManaColor.Red], carried: [ManaColor.Red]);

        var options = PaymentOptions.For(battle, Red2Damage14.Id);

        Assert.Equal([[CarriedRed, Red], [Red, Red]], options.Select(o => o.Kinds.ToArray()));
        var ids = battle.Hero.AvailableMana.Select(m => m.Id).ToArray();
        Assert.Equal([[ids[0], ids[1]], [ids[1], ids[2]]], options.Select(o => o.Payment.ToArray()));
    }

    [Fact]
    public void 印字の異なる枠は枠ごとの種類の並びで区別する()
    {
        // 黄＋任意に、黄2個と赤1個。任意枠を黄で払うか赤で払うかは別の支払い。
        var battle = HeroTurn([ManaColor.Yellow, ManaColor.Red, ManaColor.Yellow]);

        var options = PaymentOptions.For(battle, YellowAnyNoEffect.Id);

        Assert.Equal([[Yellow, Red], [Yellow, Yellow]], options.Select(o => o.Kinds.ToArray()));
        var ids = battle.Hero.AvailableMana.Select(m => m.Id).ToArray();
        Assert.Equal([[ids[0], ids[1]], [ids[0], ids[2]]], options.Select(o => o.Payment.ToArray()));
    }

    [Fact]
    public void 挙げた支払いはすべて合法で状態も乱数も変えない()
    {
        var random = new ScriptedRandom();
        var battle = new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Yellow, ManaColor.Red, ManaColor.Blue], Carried = [ManaColor.Yellow] },
            Random = random,
        }.Build();
        var before = Snapshot(battle);

        var options = PaymentOptions.For(battle, YellowAnyNoEffect.Id);

        Assert.NotEmpty(options);
        Assert.All(options, o => Assert.True(battle.CanPlay(new(YellowAnyNoEffect.Id, o.Payment))));
        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(0, random.Calls);
    }

    [Fact]
    public void 色の合うマナが足りなければ空()
    {
        var battle = HeroTurn([ManaColor.Red, ManaColor.Blue]);

        Assert.Empty(PaymentOptions.For(battle, Red2Damage14.Id));
    }

    [Fact]
    public void 使用済みのカードは空()
    {
        var battle = HeroTurn([ManaColor.Red], used: [Red1Damage6.Id]);

        Assert.Empty(PaymentOptions.For(battle, Red1Damage6.Id));
    }

    [Fact]
    public void 同名の待機効果が残っている待機効果だけのカードは空()
    {
        // 共通の判定（同名の待機効果）で使えないものは、合法性の判定1か所に任せて候補から外れる。
        var source = new CardInstance(
            new(10),
            new CardDefinition(new("test_yellow1_pending_only"), "黄1・待機効果だけ", CardKind.Support, CardStyle.Common, [CostSlot.Yellow], new PendingSourceEffect("test_pending", 0, () => new TestPending("test_pending"))),
            isUpgraded: false);
        var battle = new BattleStateBuilder
        {
            Hero = new()
            {
                Hand = [Red1Damage6, Red2Damage14, Blue1Barrier6, YellowAnyNoEffect, source],
                Available = [ManaColor.Yellow],
                PendingEffects = [new TestPending("test_pending")],
            },
        }.Build();

        Assert.Empty(PaymentOptions.For(battle, source.Id));
    }

    [Fact]
    public void 手番の陣営の使えるものにないものは空()
    {
        var battle = HeroTurn([ManaColor.Red]);

        Assert.Empty(PaymentOptions.For(battle, new EnemyActionId("test_enemy.none")));
    }

    [Fact]
    public void 決着後は空()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Red, ManaColor.Red] },
            Enemy = new() { Hp = 6 },
        }.Build();
        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.True(battle.IsOver);
        Assert.Empty(PaymentOptions.For(battle, Red2Damage14.Id));
    }

    [Fact]
    public void 敵の手番では敵の固有行動の支払いを挙げる()
    {
        var action = new EnemyAction(new EnemyActionId("test_enemy.blue_barrier3"), CardKind.Defense, [CostSlot.Blue], new DamageAndBarrierEffect(0, 3));
        var battle = new BattleStateBuilder
        {
            Enemy = new() { Hand = [action], DrawCount = 2, MaxPoolSize = 0, Available = [ManaColor.Blue, ManaColor.Blue] },
            ActiveSide = Side.Enemy,
        }.Build();

        var option = Assert.Single(PaymentOptions.For(battle, action.Id));

        Assert.Equal([Blue], option.Kinds);
        Assert.Equal([battle.Enemy.AvailableMana[0].Id], option.Payment);
    }

    [Fact]
    public void コストのないものは空の支払い1つ()
    {
        var action = new EnemyAction(new EnemyActionId("test_enemy.free"), CardKind.Support, [], new DamageAndBarrierEffect(0, 1));
        var battle = new BattleStateBuilder
        {
            Enemy = new() { Hand = [action], DrawCount = 1, MaxPoolSize = 0 },
            ActiveSide = Side.Enemy,
        }.Build();

        var option = Assert.Single(PaymentOptions.For(battle, action.Id));

        Assert.Empty(option.Kinds);
        Assert.Empty(option.Payment);
    }
}
