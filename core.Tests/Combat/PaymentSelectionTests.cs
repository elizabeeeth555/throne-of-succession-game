using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 支払いの選択の状態（M4-UI-001「支払いは印字コスト順。実質1通りなら自動選択。複数の有意な候補なら選択。選択が揃うまで使用不可」）
public class PaymentSelectionTests
{
    private static readonly ManaKind Red = new(ManaColor.Red, IsCarried: false);
    private static readonly ManaKind CarriedRed = new(ManaColor.Red, IsCarried: true);
    private static readonly ManaKind Blue = new(ManaColor.Blue, IsCarried: false);
    private static readonly ManaKind Yellow = new(ManaColor.Yellow, IsCarried: false);
    private static readonly ManaKind CarriedYellow = new(ManaColor.Yellow, IsCarried: true);

    private static (Battle Battle, PaymentSelection Selection) Create(CardInstance card, ManaColor[] available, ManaColor[]? carried = null)
    {
        var battle = new BattleStateBuilder { Hero = new() { Available = available, Carried = carried ?? [] } }.Build();
        return (battle, new PaymentSelection(card.Id, PaymentOptions.For(battle, card.Id)));
    }

    [Fact]
    public void 支払いが1通りならすべての枠を選択済みで始まる()
    {
        var (battle, selection) = Create(Red1Damage6, [ManaColor.Red, ManaColor.Red, ManaColor.Blue]);

        Assert.True(selection.IsComplete);
        Assert.Equal(Red, selection.SelectedKind(0));
        Assert.Equal([battle.Hero.AvailableMana[0].Id], selection.ToRequest().Payment);
    }

    [Fact]
    public void 支払いが複数あれば未選択で始まり選ぶまで揃わない()
    {
        var (_, selection) = Create(Red1Damage6, [ManaColor.Red], carried: [ManaColor.Red]);

        Assert.False(selection.IsComplete);
        Assert.Null(selection.SelectedKind(0));
        // 枠に出す種類は色の順、同じ色なら当ターン抽選分・持ち越し分の順。
        Assert.Equal([Red, CarriedRed], selection.ChoicesFor(0));
        Assert.Throws<InvalidOperationException>(() => selection.ToRequest());
    }

    [Fact]
    public void ほかの枠によらず種類が1つしかない枠は自動で埋める()
    {
        // 黄＋任意に、当ターン抽選の黄・赤・青と持ち越しの赤。黄の枠は黄しかないので埋め、任意枠は赤・持越赤・青から選ぶ。
        var (_, selection) = Create(YellowAnyNoEffect, [ManaColor.Yellow, ManaColor.Red, ManaColor.Blue], carried: [ManaColor.Red]);

        Assert.Equal(Yellow, selection.SelectedKind(0));
        Assert.Null(selection.SelectedKind(1));
        Assert.Equal([Red, CarriedRed, Blue], selection.ChoicesFor(1));
        Assert.False(selection.IsComplete);
    }

    [Fact]
    public void 全部の枠を選ぶと揃い選んだ種類の支払いで要求を作る()
    {
        var (battle, selection) = Create(YellowAnyNoEffect, [ManaColor.Yellow, ManaColor.Red, ManaColor.Blue]);

        selection.Select(1, Blue);

        Assert.True(selection.IsComplete);
        var request = selection.ToRequest();
        Assert.Equal(new PlayableId(YellowAnyNoEffect.Id), request.Playable);
        Assert.Equal([battle.Hero.AvailableMana[0].Id, battle.Hero.AvailableMana[2].Id], request.Payment);
        Assert.Null(request.Choice);
        Assert.True(battle.CanPlay(request));
    }

    [Fact]
    public void 選び直すと最後に選んだ種類で要求を作る()
    {
        var (battle, selection) = Create(YellowAnyNoEffect, [ManaColor.Yellow, ManaColor.Red, ManaColor.Blue]);

        selection.Select(1, Blue);
        selection.Select(1, Red);

        Assert.Equal([battle.Hero.AvailableMana[0].Id, battle.Hero.AvailableMana[1].Id], selection.ToRequest().Payment);
    }

    [Fact]
    public void 選んだ結果ほかの枠と両立しなくなったらその枠の選択を外す()
    {
        // 黄＋任意に、持ち越しの黄1個と当ターン抽選の黄1個。黄の枠と任意枠で同じ1個は使えない。
        // 支払いは（持越黄・抽選黄）と（抽選黄・持越黄）の2通り。
        var (_, selection) = Create(YellowAnyNoEffect, [ManaColor.Yellow], carried: [ManaColor.Yellow]);
        Assert.Equal([Yellow, CarriedYellow], selection.ChoicesFor(0));
        Assert.Equal([Yellow, CarriedYellow], selection.ChoicesFor(1));

        selection.Select(0, CarriedYellow);
        selection.Select(1, Yellow);
        Assert.True(selection.IsComplete);

        // 黄の枠を抽選分に変えると、任意枠の抽選分とは両立しないので任意枠の選択を外す。
        selection.Select(0, Yellow);

        Assert.Equal(Yellow, selection.SelectedKind(0));
        Assert.Null(selection.SelectedKind(1));
        Assert.False(selection.IsComplete);
    }

    [Fact]
    public void 枠に出していない種類は選べない()
    {
        var (_, selection) = Create(YellowAnyNoEffect, [ManaColor.Yellow, ManaColor.Red]);

        Assert.Throws<ArgumentException>(() => selection.Select(1, Blue));
        Assert.Throws<ArgumentOutOfRangeException>(() => selection.Select(2, Red));
    }

    [Fact]
    public void 支払いがなければ作れない()
    {
        Assert.Throws<ArgumentException>(() => new PaymentSelection(Red1Damage6.Id, []));
    }
}
