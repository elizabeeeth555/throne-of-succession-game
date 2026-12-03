using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Combat;

// カードの種類ID・定義・個体・強化で変わる値の組
public class CardTypeTests
{
    [Theory]
    [InlineData("slash")]
    [InlineData("heavy_blow")]
    [InlineData("a1")]
    [InlineData("tier2_card3")]
    public void 種類IDは英小文字で始まり英小文字と数字の語を下線1個でつないだ形(string value)
    {
        Assert.Equal(value, new CardId(value).Value);
        Assert.Equal(value, new CardId(value).ToString());
    }

    [Theory]
    [InlineData("")]
    [InlineData("Slash")]
    [InlineData("heavy-blow")]
    [InlineData("1st")]
    [InlineData("_slash")]
    [InlineData("斬撃")]
    [InlineData("slash ")]
    [InlineData("slash\n")]
    [InlineData("slash\r\n")]
    [InlineData("heavy__blow")]
    [InlineData("heavy_blow_")]
    [InlineData("heavy_Blow")]
    public void 種類IDの書式に合わない文字列は例外(string value)
    {
        Assert.Throws<ArgumentException>(() => new CardId(value));
    }

    [Fact]
    public void 種類IDは値が同じなら等しく別の値なら等しくない()
    {
        Assert.Equal(new CardId("slash"), new CardId("slash"));
        Assert.NotEqual(new CardId("slash"), new CardId("ward"));
    }

    [Fact]
    public void 強化で変わる値の組は強化済みかどうかで値を選ぶ()
    {
        Upgradable<int> value = (4, 6);

        Assert.Equal(4, value.Get(upgraded: false));
        Assert.Equal(6, value.Get(upgraded: true));
    }

    [Fact]
    public void 定義は種類IDの指定がないと作れない()
    {
        Assert.Throws<ArgumentException>(() => Define(id: default(CardId)));
    }

    [Fact]
    public void 定義は未定義の種類や流派や空の名前では作れない()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => Define(kind: (CardKind)99));
        Assert.Throws<ArgumentOutOfRangeException>(() => Define(style: (CardStyle)99));
        Assert.Throws<ArgumentException>(() => Define(name: " "));
        Assert.Throws<ArgumentNullException>(() => Define(omitCost: true));
        Assert.Throws<ArgumentNullException>(() => Define(omitEffect: true));
    }

    [Fact]
    public void 個体は定義なしでは作れない()
    {
        Assert.Throws<ArgumentNullException>(() => new CardInstance(new(1), null!, isUpgraded: false));
    }

    private static CardDefinition Define(
        CardId? id = null,
        string name = "定義",
        CardKind kind = CardKind.Attack,
        CardStyle style = CardStyle.Common,
        bool omitCost = false,
        bool omitEffect = false) =>
        new(id ?? new CardId("sample"), name, kind, style, omitCost ? null! : [CostSlot.Red], omitEffect ? null! : new DamageAndBarrierEffect(1, 0));
}
