using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 支払い（M4-BAT-001）
public class PaymentTests
{
    // 旧：「requires colored costs and limits cards to once」の色コスト部分
    [Fact]
    public void 色枠は同じ色の実マナでしか満たせない()
    {
        var battle = Create(heroBag: [ManaColor.Blue, ManaColor.Yellow, ManaColor.Red]);

        Assert.False(battle.CanPlayCard(SlashIndex, Ids(battle, ManaColor.Blue)));
        Assert.False(battle.CanPlayCard(SlashIndex, Ids(battle, ManaColor.Yellow)));
        Assert.True(battle.CanPlayCard(SlashIndex, Ids(battle, ManaColor.Red)));
        // 赤1個では赤2枠を満たせない。
        Assert.False(battle.CanPlayCard(HeavyBlowIndex, [.. Ids(battle, ManaColor.Red), .. Ids(battle, ManaColor.Blue)]));
    }

    // 旧：「wildcard consumes distinct tokens and prefers carried mana globally」の任意枠部分
    [Theory]
    [InlineData(ManaColor.Red)]
    [InlineData(ManaColor.Blue)]
    [InlineData(ManaColor.Yellow)]
    public void 任意枠はどの色の実マナでも満たし色枠とは別の個体を消費する(ManaColor anyColor)
    {
        var battle = Create(heroBag: [ManaColor.Yellow, anyColor, ManaColor.Red]);
        var yellow = battle.Hero.AvailableMana[0].Id;
        var other = battle.Hero.AvailableMana[1].Id;

        battle.PlayCard(YellowAnyIndex, [yellow, other]);

        Assert.True(battle.Hero.IsCardUsed(YellowAnyIndex));
        Assert.Equal([ManaColor.Red], battle.Hero.AvailableMana.Select(m => m.Color));
    }

    [Fact]
    public void 黄1個だけでは黄枠と任意枠の両方を満たせない()
    {
        var battle = Create(heroBag: [ManaColor.Yellow, ManaColor.Red, ManaColor.Blue]);
        var yellow = Ids(battle, ManaColor.Yellow)[0];

        Assert.False(battle.CanPlayCard(YellowAnyIndex, [yellow]));
        Assert.False(battle.CanPlayCard(YellowAnyIndex, [yellow, yellow]));
        Assert.False(battle.CanPlayCard(YellowAnyIndex, Ids(battle, ManaColor.Red, ManaColor.Blue)));
    }

    [Fact]
    public void 支払いは印字コストの左から右の枠に順に割り当てる()
    {
        var battle = Create(heroBag: [ManaColor.Red, ManaColor.Yellow, ManaColor.Blue]);
        var red = Ids(battle, ManaColor.Red)[0];
        var yellow = Ids(battle, ManaColor.Yellow)[0];

        // 1枠目は黄枠なので、赤を先に並べた指定は不正。
        Assert.False(battle.CanPlayCard(YellowAnyIndex, [red, yellow]));

        var paid = battle.PlayCard(YellowAnyIndex, [yellow, red]);

        Assert.Equal([yellow, red], paid.Select(m => m.Id));
    }

    // 旧：「player amplification requires valid distinct explicit IDs and preserves chosen fresh tokens」
    //     ／M2「重複ID・不存在ID・使用済み・キャンセル相当の未確定入力は不変」
    //     ／「新カードは支払い・フェーズ・1自ターン1回を検証し、不正操作では袋・乱数・権利を変えない」
    [Fact]
    public void 不正な支払い指定では例外になり状態も袋も乱数も変わらない()
    {
        var random = new ScriptedRandom();
        var battle = Create(heroBag: [ManaColor.Yellow, ManaColor.Red, ManaColor.Blue], random: random);
        var mana = battle.Hero.AvailableMana;
        int yellow = mana[0].Id, red = mana[1].Id, blue = mana[2].Id;
        var before = Snapshot(battle);
        var calls = random.Calls;

        int[][] invalid =
        [
            [],
            [yellow],
            [yellow, yellow],
            [yellow, 999],
            [red, blue],
            [yellow, red, blue],
        ];
        foreach (var ids in invalid)
        {
            Assert.False(battle.CanPlayCard(YellowAnyIndex, ids));
            Assert.Throws<InvalidOperationException>(() => battle.PlayCard(YellowAnyIndex, ids));
        }

        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(-1, [red]));
        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(Battle.HandSize, [red]));

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(calls, random.Calls);

        // 不正な指定の後でも、正しい指定なら使える。使用後の再使用指定も状態を変えない。
        battle.PlayCard(YellowAnyIndex, [yellow, red]);
        var afterPlay = Snapshot(battle);
        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(YellowAnyIndex, [blue, blue]));
        Assert.Equal(afterPlay, Snapshot(battle));
    }

    // Issue #10 の修正承認 2：CanPlayCard は判定だけで状態を変えない
    [Fact]
    public void CanPlayCardは有効な指定でも不正な指定でも何度呼んでも状態と乱数を変えない()
    {
        var random = new ScriptedRandom();
        var battle = Create(heroBag: [ManaColor.Red, ManaColor.Yellow, ManaColor.Blue], random: random);
        var mana = battle.Hero.AvailableMana;
        int red = mana[0].Id, yellow = mana[1].Id, blue = mana[2].Id;
        battle.PlayCard(GuardIndex, [blue]);
        var before = Snapshot(battle);
        var calls = random.Calls;

        (int CardIndex, int[] ManaIds, bool Expected)[] cases =
        [
            (SlashIndex, [red], true),
            (YellowAnyIndex, [yellow, red], true),
            (SlashIndex, [yellow], false),
            (SlashIndex, [red, yellow], false),
            (HeavyBlowIndex, [red, red], false),
            (YellowAnyIndex, [red, yellow], false),
            (GuardIndex, [blue], false),
            (SecondGuardIndex, [red], false),
            (SlashIndex, [999], false),
            (-1, [red], false),
            (Battle.HandSize, [red], false),
        ];
        for (var round = 0; round < 3; round++)
        {
            foreach (var (cardIndex, manaIds, expected) in cases)
            {
                Assert.Equal(expected, battle.CanPlayCard(cardIndex, manaIds));
            }
        }

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(calls, random.Calls);
        // 判定しただけで使用済みにならないので、そのまま使える。
        battle.PlayCard(SlashIndex, [red]);
    }

    [Fact]
    public void 支払いに使ったマナは別のカードに使えない()
    {
        var battle = Create();
        var red = Ids(battle, ManaColor.Red)[0];
        battle.PlayCard(SlashIndex, [red]);

        Assert.False(battle.CanPlayCard(HeavyBlowIndex, [red, Ids(battle, ManaColor.Red)[0]]));
    }

    [Fact]
    public void 相手のマナでは支払えない()
    {
        var battle = Create();
        var heroRed = Ids(battle, ManaColor.Red)[0];
        battle.EndTurn([]);

        Assert.False(battle.CanPlayCard(SlashIndex, [heroRed]));
    }

    [Fact]
    public void マナIDの指定がnullなら例外()
    {
        var battle = Create();

        Assert.Throws<ArgumentNullException>(() => battle.CanPlayCard(SlashIndex, null!));
        Assert.Throws<ArgumentNullException>(() => battle.PlayCard(SlashIndex, null!));
    }
}
