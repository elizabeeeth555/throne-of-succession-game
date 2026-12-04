using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;
using static ThroneOfSuccession.Core.Tests.Cards.CardTestSupport;

namespace ThroneOfSuccession.Core.Tests.Cards;

// 受け流し（M4-CARD-001：バリア3→5、直後の敵ターンの直接攻撃を1以上吸収したら次自ターン追加抽選1。固有攻撃含む、爆弾等除外）
public class ParryTests
{
    private const int DrawCount = CombatTestSupport.DrawCount;

    private static readonly EnemyAction Strike =
        new(new EnemyActionId("test_enemy.strike"), CardKind.Attack, [CostSlot.Any], new FixedEffect(damage: (6, 6), barrier: default));

    /// <summary>独立・通常の6ダメージを与える固有行動（直接攻撃ではない）。</summary>
    private static readonly EnemyAction IndependentBlast =
        new(new EnemyActionId("test_enemy.independent_blast"), CardKind.Attack, [CostSlot.Any], new ActionEffect(context => context.DealDamage(6, DamageOrigin.Independent, DamageMitigation.Normal)));

    private static int DrawnThisTurn(Combatant combatant) => combatant.AvailableMana.Count(m => !m.IsCarried);

    [Theory]
    [InlineData(false, 3)]
    [InlineData(true, 5)]
    public void バリアを得て直後の相手ターンを監視する待機効果を付ける(bool upgraded, int barrier)
    {
        var parry = Instance(1, CardCatalog.Parry, upgraded);
        var battle = HeroTurn([parry], [ManaColor.Blue]);

        Play(battle, parry, ManaColor.Blue);

        Assert.Equal(barrier, battle.Hero.Barrier);
        var watch = Assert.Single(battle.Hero.PendingEffects);
        Assert.Equal("parry_watch", watch.Key.Value);
        Assert.Equal(PendingEffectExpiry.NextOpponentTurnEnd, watch.Expiry);
    }

    [Fact]
    public void 直後の相手ターンに固有攻撃を1以上吸収したら次の自ターンの通常の抽選の後に1個追加で引く()
    {
        var parry = Instance(1, CardCatalog.Parry);
        var random = new ScriptedRandom();
        var battle = HeroTurn([parry], [ManaColor.Blue], enemyActions: [Strike], random: random);
        Play(battle, parry, ManaColor.Blue);
        battle.EndTurn([]);

        battle.Play(new(Strike.Id, [battle.Enemy.AvailableMana[0].Id]));

        // バリア3が6のうち3を吸収した。監視は2段目（追加抽選の権利）に引き継ぐ。
        Assert.Equal(CombatTestSupport.Hp - 3, battle.Hero.Hp);
        Assert.Equal(["parry_extra_draw"], battle.Hero.PendingEffects.Select(e => e.Key.Value));

        var callsBefore = random.Calls;
        battle.EndTurn([]);

        Assert.Equal(DrawCount + 1, random.Calls - callsBefore);
        Assert.Equal(DrawCount + 1, DrawnThisTurn(battle.Hero));
        Assert.Empty(battle.Hero.PendingEffects);

        // 追加で引いたマナも当ターン抽選と同じ扱いで保存できる。
        var extra = battle.Hero.AvailableMana[^1];
        battle.EndTurn([extra.Id]);
        Assert.Equal([extra], battle.Hero.Pool);
    }

    // 直接攻撃はカードの種類を問わない（M4-CARD-001：攻撃カードを条件にするのは戦火・近衛だけ）。補助カードの直接ダメージにも反応する。
    [Fact]
    public void 直後の相手ターンに補助カードの分岐術の直接ダメージを1以上吸収したら次の自ターンに1個追加で引く()
    {
        var parry = Instance(1, CardCatalog.Parry);
        var branch = Instance(2, CardCatalog.BranchArt);
        var heroFillers = Enumerable.Range(10, CombatTestSupport.HandSize - 1).Select(i => Instance(i, CardCatalog.BasicDefense));
        var enemyFillers = Enumerable.Range(20, CombatTestSupport.HandSize - 1).Select(i => Instance(i, CardCatalog.Slash));
        var random = new ScriptedRandom();
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [parry, .. heroFillers], Available = [ManaColor.Blue] },
            // 常に0を返す乱数なので、敵は袋の先頭から黄・赤・黄を引く。
            Enemy = new() { Hand = [branch, .. enemyFillers], BagComposition = [ManaColor.Yellow, ManaColor.Red, ManaColor.Yellow] },
            Random = random,
        }.Build();
        Play(battle, parry, ManaColor.Blue);
        battle.EndTurn([]);

        Assert.Equal(CardKind.Support, branch.Kind);
        Play(battle, branch, ManaColor.Yellow, ManaColor.Red);

        // 分岐術（任意枠が赤）は8ダメージ。受け流しのバリア3が3を吸収し、5がHPへ。監視は追加抽選の権利に引き継ぐ。
        Assert.Equal(CombatTestSupport.Hp - 5, battle.Hero.Hp);
        Assert.Equal(["parry_extra_draw"], battle.Hero.PendingEffects.Select(e => e.Key.Value));

        var callsBefore = random.Calls;
        battle.EndTurn([]);

        Assert.Equal(DrawCount + 1, random.Calls - callsBefore);
        Assert.Equal(DrawCount + 1, DrawnThisTurn(battle.Hero));
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 吸収した量が0なら追加で引かない()
    {
        var battle = SentryTurnAgainstWatch(heroBarrier: 0);

        battle.Play(new(Strike.Id, [battle.Enemy.AvailableMana[0].Id]));
        battle.EndTurn([]);

        Assert.Equal(DrawCount, DrawnThisTurn(battle.Hero));
    }

    [Fact]
    public void 直接攻撃でない独立のダメージを吸収しても追加で引かない()
    {
        var battle = SentryTurnAgainstWatch(heroBarrier: 3);

        battle.Play(new(IndependentBlast.Id, [battle.Enemy.AvailableMana[0].Id]));
        Assert.Equal(0, battle.Hero.Barrier);
        battle.EndTurn([]);

        Assert.Equal(DrawCount, DrawnThisTurn(battle.Hero));
    }

    [Fact]
    public void 使ったものによらない直接ダメージは直接攻撃ではないので吸収しても追加で引かない()
    {
        var battle = SentryTurnAgainstWatch(heroBarrier: 3);

        battle.ApplyDamage(Side.Hero, 6, new DamageContext(Side.Enemy, sourcePlayable: null, DamageOrigin.Direct, DamageMitigation.Normal, piercing: 0));
        Assert.Equal(0, battle.Hero.Barrier);
        battle.EndTurn([]);

        Assert.Equal(DrawCount, DrawnThisTurn(battle.Hero));
    }

    [Fact]
    public void 相手ターンに直接攻撃がなければ監視は相手ターンの終了で消え追加で引かない()
    {
        var battle = SentryTurnAgainstWatch(heroBarrier: 3);

        battle.EndTurn([]);

        Assert.Empty(battle.Hero.PendingEffects);
        Assert.Equal(DrawCount, DrawnThisTurn(battle.Hero));
    }

    [Fact]
    public void 監視が残っていても2枚目の受け流しは使えバリアだけを得る()
    {
        var first = Instance(1, CardCatalog.Parry);
        var second = Instance(2, CardCatalog.Parry, upgraded: true);
        var battle = HeroTurn([first, second], [ManaColor.Blue, ManaColor.Blue]);
        Play(battle, first, ManaColor.Blue);
        var watch = Assert.Single(battle.Hero.PendingEffects);

        Assert.True(CanPlay(battle, second, ManaColor.Blue));
        Play(battle, second, ManaColor.Blue);

        Assert.Equal(3 + 5, battle.Hero.Barrier);
        Assert.Same(watch, Assert.Single(battle.Hero.PendingEffects));
    }

    [Fact]
    public void 追加抽選の権利だけが残っていれば受け流しは監視も付ける()
    {
        var parry = Instance(1, CardCatalog.Parry);
        var battle = new BattleStateBuilder
        {
            Hero = new()
            {
                Hand = [parry],
                Available = [ManaColor.Blue],
                PendingEffects = [new ParryExtraDrawPending()],
            },
        }.Build();

        Play(battle, parry, ManaColor.Blue);

        Assert.Equal(["parry_extra_draw", "parry_watch"], battle.Hero.PendingEffects.Select(e => e.Key.Value));
    }

    [Fact]
    public void 受け流しは即時効果を持つカードとして監視を宣言する()
    {
        var effect = Assert.IsAssignableFrom<IPendingEffectSource>(CardCatalog.Parry.Effect);

        Assert.Equal("parry_watch", effect.PendingEffectKey.Value);
        Assert.True(effect.HasImmediateEffect);
    }

    /// <summary>英雄が監視を持ち、指定したバリアで敵の自ターンの途中（使えるマナは赤1）から始める。</summary>
    private static Battle SentryTurnAgainstWatch(int heroBarrier) =>
        new BattleStateBuilder
        {
            Hero = new() { Barrier = heroBarrier, PendingEffects = [new ParryWatchPending()] },
            Enemy = new() { Hand = [Strike, IndependentBlast], DrawCount = 1, MaxPoolSize = 0, Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();
}
