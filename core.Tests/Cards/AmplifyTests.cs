using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;
using static ThroneOfSuccession.Core.Tests.Cards.CardTestSupport;

namespace ThroneOfSuccession.Core.Tests.Cards;

// 増幅の通常版（初代王のデッキ。M4-ENEMY-003・CARD-005：黄＋任意1を異なる実マナ2個で支払い、次のカード1枚の正のダメージ・バリアに＋6）と失効（BAT-006）
public class AmplifyTests
{
    private const int Hp = CombatTestSupport.Hp;

    /// <summary>英雄の自ターンの途中（<see cref="CardTestSupport.HeroTurn"/> と同じで、抽選数を当ターン抽選分の個数に合わせる）。</summary>
    private static Battle Turn(IReadOnlyList<CardInstance> hand, ManaColor[] available)
    {
        var fillers = Enumerable.Range(100, CombatTestSupport.HandSize - hand.Count).Select(i => Instance(i, CardCatalog.Slash));
        return new BattleStateBuilder
        {
            Hero = new() { Hand = [.. hand, .. fillers], Available = available, DrawCount = Math.Max(CombatTestSupport.DrawCount, available.Length) },
        }.Build();
    }

    [Fact]
    public void 次のカードの正のダメージに6を加算する()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var heavy = Instance(2, CardCatalog.HeavyBlow);
        var battle = Turn([amplify, heavy], [ManaColor.Yellow, ManaColor.Blue, ManaColor.Red, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Blue);
        Play(battle, heavy, ManaColor.Red, ManaColor.Red);

        Assert.Equal(Hp - (11 + 6), battle.Enemy.Hp);
    }

    [Fact]
    public void 次のカードの正のバリアに6を加算する()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var ward = Instance(2, CardCatalog.Ward);
        var battle = Turn([amplify, ward], [ManaColor.Yellow, ManaColor.Yellow, ManaColor.Blue]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Yellow);
        Play(battle, ward, ManaColor.Blue);

        Assert.Equal(4 + 6, battle.Hero.Barrier);
    }

    [Fact]
    public void 値0には加算せず次のカード1枚で消費する()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var defense = Instance(2, CardCatalog.BasicDefense);
        var slash = Instance(3, CardCatalog.Slash);
        var battle = Turn([amplify, defense, slash], [ManaColor.Yellow, ManaColor.Red, ManaColor.Blue, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Red);
        Play(battle, defense, ManaColor.Blue);

        // 基本防御はダメージ0なので、ダメージは作らずバリアだけに加算し、ここで消費する。
        Assert.Equal(Hp, battle.Enemy.Hp);
        Assert.Equal(3 + 6, battle.Hero.Barrier);
        Assert.Empty(battle.Hero.PendingEffects);

        Play(battle, slash, ManaColor.Red);
        Assert.Equal(Hp - 5, battle.Enemy.Hp);
    }

    [Fact]
    public void 黄と任意を異なる実マナ2個で支払い黄がなければ使えない()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var battle = Turn([amplify], [ManaColor.Red, ManaColor.Blue, ManaColor.Yellow]);
        var yellow = battle.Hero.AvailableMana.Single(m => m.Color == ManaColor.Yellow).Id;

        Assert.False(battle.CanPlay(new(amplify.Id, [yellow, yellow])));
        Assert.False(CanPlay(battle, amplify, ManaColor.Red, ManaColor.Blue));
        Assert.True(CanPlay(battle, amplify, ManaColor.Yellow, ManaColor.Red));
    }

    [Fact]
    public void 増幅が残っていても別名の基本補助は使えその基本補助が増幅を消費する次のカードになる()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var support = Instance(2, CardCatalog.BasicSupport);
        var slash = Instance(3, CardCatalog.Slash);
        var battle = Turn([amplify, support, slash], [ManaColor.Yellow, ManaColor.Blue, ManaColor.Yellow, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Blue);
        Assert.True(CanPlay(battle, support, ManaColor.Yellow));
        Play(battle, support, ManaColor.Yellow);
        Play(battle, slash, ManaColor.Red);

        // 増幅は次のカード（基本補助）で消費され、斬撃には基本補助の+2だけが乗る。
        Assert.Equal(Hp - (5 + 2), battle.Enemy.Hp);
    }

    [Fact]
    public void 使わなければ持ち主の次の自ターン開始で失効する()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var battle = Turn([amplify], [ManaColor.Yellow, ManaColor.Yellow]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Yellow);
        battle.EndTurn([]);
        Assert.IsType<AmplifyPending>(Assert.Single(battle.Hero.PendingEffects));

        battle.EndTurn([]);
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 増幅は即時効果を持たない待機効果だけのカードとして基本補助と別名で宣言する()
    {
        var effect = Assert.IsAssignableFrom<IPendingEffectSource>(CardCatalog.Amplify.Effect);

        Assert.Equal("amplify", effect.PendingEffectKey.Value);
        Assert.NotEqual(PendingEffectKeys.BasicSupport, effect.PendingEffectKey);
        Assert.False(effect.HasImmediateEffect);
        Assert.Equal(new Upgradable<int>(6, 6), ((AmplifyEffect)effect).Bonus);
    }
}
