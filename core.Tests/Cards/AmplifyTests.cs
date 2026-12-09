using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;
using static ThroneOfSuccession.Core.Tests.Cards.CardTestSupport;

namespace ThroneOfSuccession.Core.Tests.Cards;

// 増幅（M4-CARD-001。初代王のデッキは通常版。M4-ENEMY-003）：黄＋任意1を異なる実マナ2個で支払い、次の正の直接ダメージの基礎値を1.5倍（強化後1.8倍・切り捨て）。
// バリアは対象外、ダメージのないカードでは消費しない、次の自ターン終了まで、二重付与なし（M2-014・M4-BAT-004）
public class AmplifyTests
{
    private const int Hp = CombatTestSupport.Hp;

    /// <summary>英雄の自ターンの途中（<see cref="CardTestSupport.HeroTurn"/> と同じで、抽選数を当ターン抽選分の個数に合わせる）。</summary>
    /// <param name="heroBag">英雄の袋の補充用構成（次の自ターンに引く色を決めたいとき）。</param>
    private static Battle Turn(IReadOnlyList<CardInstance> hand, ManaColor[] available, IReadOnlyList<ManaColor>? heroBag = null)
    {
        var fillers = Enumerable.Range(100, CombatTestSupport.HandSize - hand.Count).Select(i => Instance(i, CardCatalog.Slash));
        return new BattleStateBuilder
        {
            Hero = new()
            {
                Hand = [.. hand, .. fillers],
                Available = available,
                DrawCount = Math.Max(CombatTestSupport.DrawCount, available.Length),
                BagComposition = heroBag ?? CombatTestSupport.StandardBag,
            },
        }.Build();
    }

    [Fact]
    public void 次の正の直接ダメージの基礎値を1点5倍にして端数を切り捨てる()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var heavy = Instance(2, CardCatalog.HeavyBlow);
        var battle = Turn([amplify, heavy], [ManaColor.Yellow, ManaColor.Blue, ManaColor.Red, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Blue);
        Play(battle, heavy, ManaColor.Red, ManaColor.Red);

        // 11×1.5＝16.5→16。かけたところで消費する。
        Assert.Equal(Hp - 16, battle.Enemy.Hp);
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 強化後は1点8倍にする()
    {
        var amplify = Instance(1, CardCatalog.Amplify, upgraded: true);
        var heavy = Instance(2, CardCatalog.HeavyBlow);
        var battle = Turn([amplify, heavy], [ManaColor.Yellow, ManaColor.Blue, ManaColor.Red, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Blue);
        Play(battle, heavy, ManaColor.Red, ManaColor.Red);

        // 11×1.8＝19.8→19。
        Assert.Equal(Hp - 19, battle.Enemy.Hp);
    }

    [Fact]
    public void 倍率をかけるのは次の1枚だけ()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var slash = Instance(2, CardCatalog.Slash);
        var secondSlash = Instance(3, CardCatalog.Slash);
        var battle = Turn([amplify, slash, secondSlash], [ManaColor.Yellow, ManaColor.Blue, ManaColor.Red, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Blue);
        Play(battle, slash, ManaColor.Red);
        Play(battle, secondSlash, ManaColor.Red);

        // 5×1.5＝7.5→7、2枚目はそのまま5。
        Assert.Equal(Hp - 7 - 5, battle.Enemy.Hp);
    }

    [Fact]
    public void バリアは対象外でダメージのないカードでは消費しない()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var ward = Instance(2, CardCatalog.Ward);
        var slash = Instance(3, CardCatalog.Slash);
        var battle = Turn([amplify, ward, slash], [ManaColor.Yellow, ManaColor.Yellow, ManaColor.Blue, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Yellow);
        Play(battle, ward, ManaColor.Blue);

        Assert.Equal(4, battle.Hero.Barrier);
        Assert.IsType<AmplifyPending>(Assert.Single(battle.Hero.PendingEffects));

        Play(battle, slash, ManaColor.Red);
        Assert.Equal(Hp - 7, battle.Enemy.Hp);
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 倍率を先にかけ加算型の基本補助はその後に足す()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var support = Instance(2, CardCatalog.BasicSupport);
        var slash = Instance(3, CardCatalog.Slash);
        var battle = Turn([amplify, support, slash], [ManaColor.Yellow, ManaColor.Blue, ManaColor.Yellow, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Blue);
        // 別名の基本補助は使え、ダメージのない基本補助では増幅を消費しない。
        Assert.True(CanPlay(battle, support, ManaColor.Yellow));
        Play(battle, support, ManaColor.Yellow);
        Assert.Equal(2, battle.Hero.PendingEffects.Count);

        Play(battle, slash, ManaColor.Red);

        // 5×1.5＝7.5→7、＋2＝9（加算が先なら (5＋2)×1.5＝10.5→10）。
        Assert.Equal(Hp - 9, battle.Enemy.Hp);
        Assert.Empty(battle.Hero.PendingEffects);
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
    public void 未消費の増幅が残っている間は次の自ターンでも増幅を使えない()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var secondAmplify = Instance(2, CardCatalog.Amplify);
        var battle = Turn([amplify, secondAmplify], [ManaColor.Yellow, ManaColor.Blue, ManaColor.Yellow, ManaColor.Red], heroBag: [ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Blue);
        Assert.False(CanPlay(battle, secondAmplify, ManaColor.Yellow, ManaColor.Red));

        battle.EndTurn([]);
        battle.EndTurn([]);
        Assert.False(CanPlay(battle, amplify, ManaColor.Yellow, ManaColor.Yellow));
    }

    [Fact]
    public void 次の自ターンの攻撃にも倍率をかける()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var slash = Instance(2, CardCatalog.Slash);
        var battle = Turn([amplify, slash], [ManaColor.Yellow, ManaColor.Yellow], heroBag: [ManaColor.Red, ManaColor.Red, ManaColor.Red]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Yellow);
        battle.EndTurn([]);
        battle.EndTurn([]);
        Assert.IsType<AmplifyPending>(Assert.Single(battle.Hero.PendingEffects));

        Play(battle, slash, ManaColor.Red);
        Assert.Equal(Hp - 7, battle.Enemy.Hp);
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 使わなければ持ち主の次の自ターン終了で失効する()
    {
        var amplify = Instance(1, CardCatalog.Amplify);
        var battle = Turn([amplify], [ManaColor.Yellow, ManaColor.Yellow]);

        Play(battle, amplify, ManaColor.Yellow, ManaColor.Yellow);
        battle.EndTurn([]);
        battle.EndTurn([]);
        var pending = Assert.IsType<AmplifyPending>(Assert.Single(battle.Hero.PendingEffects));
        Assert.Equal(PendingEffectExpiry.OwnerNextTurnEnd, pending.Expiry);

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
        Assert.Equal(new Upgradable<int>(150, 180), ((AmplifyEffect)effect).MultiplierPercent);
    }
}
