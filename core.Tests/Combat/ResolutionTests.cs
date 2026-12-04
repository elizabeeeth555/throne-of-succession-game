using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 解決順の段と、決着の打ち切り（M4-BAT-004）・相打ち（M4-RUN-003）
public class ResolutionTests
{
    private static List<ResolutionStage> RecordStages(Battle battle)
    {
        var stages = new List<ResolutionStage>();
        battle.StageStarting += stages.Add;
        return stages;
    }

    [Fact]
    public void 決着しなければ支払い確定から刻印までの段を順に進む()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context => context.DealDamage(1, DamageOrigin.Direct, DamageMitigation.Normal)));
        var stages = RecordStages(battle);

        PlayScripted(battle, card);

        Assert.Equal(
            [
                ResolutionStage.Payment,
                ResolutionStage.CardBody,
                ResolutionStage.EnhancedMana,
                ResolutionStage.AfterPlayTriggers,
                ResolutionStage.Inscriptions,
            ],
            stages);
    }

    [Fact]
    public void カード本体で決着したら後の段に進まない()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context => context.DealDamage(Hp, DamageOrigin.Direct, DamageMitigation.Normal)));
        var stages = RecordStages(battle);

        PlayScripted(battle, card);

        Assert.Equal(Side.Hero, battle.Winner);
        Assert.Equal([ResolutionStage.Payment, ResolutionStage.CardBody], stages);
    }

    [Fact]
    public void 勝敗はダメージを適用するたびに判定する()
    {
        Battle? battle = null;
        var winners = new List<Side?>();
        var (created, card) = CreateWithEffect(new ActionEffect(context =>
        {
            context.DealDamage(Hp - 1, DamageOrigin.Direct, DamageMitigation.Normal);
            winners.Add(battle!.Winner);
            context.DealDamage(1, DamageOrigin.Direct, DamageMitigation.Normal);
            winners.Add(battle.Winner);
        }));
        battle = created;

        PlayScripted(battle, card);

        Assert.Equal([null, Side.Hero], winners);
    }

    [Fact]
    public void 決着した後の効果の操作は状態を変えない()
    {
        var results = new List<DamageResult>();
        var (battle, card) = CreateWithEffect(
            new ActionEffect(context =>
            {
                results.Add(context.DealDamage(10, DamageOrigin.Direct, DamageMitigation.Normal));
                results.Add(context.DealDamage(5, DamageOrigin.Direct, DamageMitigation.IgnoreBarrier));
                context.GainBarrier(5);
            }),
            new CombatantState { Hp = 10, Barrier = 0 });

        PlayScripted(battle, card);

        Assert.Equal(Side.Hero, battle.Winner);
        Assert.Equal([new DamageResult(0, 10, 0), default], results);
        Assert.Equal(0, battle.Hero.Barrier);
    }

    [Fact]
    public void 効果が例外で抜けてもそれまでに適用したダメージで勝敗が決まる()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context =>
        {
            context.DealDamage(Hp, DamageOrigin.Direct, DamageMitigation.Normal);
            throw new InvalidOperationException("解決中の失敗");
        }));
        var stages = RecordStages(battle);

        var thrown = Assert.Throws<InvalidOperationException>(() => PlayScripted(battle, card));

        Assert.Equal("解決中の失敗", thrown.Message);
        Assert.Equal(0, battle.Enemy.Hp);
        Assert.Equal(Side.Hero, battle.Winner);
        Assert.Equal([ResolutionStage.Payment, ResolutionStage.CardBody], stages);
        Assert.Throws<InvalidOperationException>(() => battle.EndTurn([]));
    }

    [Fact]
    public void 効果が決着前に例外で抜けたら勝敗は決まらず後の段にも進まない()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context =>
        {
            context.DealDamage(1, DamageOrigin.Direct, DamageMitigation.Normal);
            throw new InvalidOperationException("解決中の失敗");
        }));
        var stages = RecordStages(battle);

        Assert.Throws<InvalidOperationException>(() => PlayScripted(battle, card));

        Assert.Equal(Hp - 1, battle.Enemy.Hp);
        Assert.False(battle.IsOver);
        Assert.Equal([ResolutionStage.Payment, ResolutionStage.CardBody], stages);
    }

    [Fact]
    public void 決着しなかったダメージは文脈と結果と受けた陣営を通知する()
    {
        DamageResult dealt = default;
        var (battle, card) = CreateWithEffect(
            new ActionEffect(context => dealt = context.DealDamage(8, DamageOrigin.Independent, DamageMitigation.Normal, piercing: 3)),
            new CombatantState { Barrier = 2 });
        var notified = new List<(DamageContext Context, DamageResult Result, Side Target, int TargetHp)>();
        battle.DamageTaken += (context, result, target) => notified.Add((context, result, target, battle.Get(target).Hp));

        PlayScripted(battle, card);

        var (context, result, target, targetHp) = Assert.Single(notified);
        Assert.Equal(Side.Hero, context.Source);
        Assert.Same(card, context.SourcePlayable);
        Assert.Equal(DamageOrigin.Independent, context.Origin);
        Assert.Equal(DamageMitigation.Normal, context.Mitigation);
        Assert.Equal(3, context.Piercing);
        Assert.Equal(dealt, result);
        Assert.Equal(Side.Enemy, target);
        Assert.Equal(Hp - dealt.HpDamage, targetHp); // 適用した後に通知する
    }

    // 勝敗が確定したら以降の処理をしない（M4-BAT-004）。とどめのダメージに反応させると、反撃で勝者が変わりうる。
    [Fact]
    public void 決着したダメージは通知しない()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context =>
        {
            context.DealDamage(Hp - 1, DamageOrigin.Direct, DamageMitigation.Normal);
            context.DealDamage(1, DamageOrigin.Direct, DamageMitigation.Normal);
        }));
        var notified = new List<DamageResult>();
        battle.DamageTaken += (_, result, _) => notified.Add(result);

        PlayScripted(battle, card);

        Assert.Equal(Side.Hero, battle.Winner);
        Assert.Equal([new DamageResult(0, Hp - 1, 0)], notified);
    }

    // 1件のダメージ適用で両陣営のHPが0になる仕組みはまだないので、判定そのものを確かめる。
    [Theory]
    [InlineData(0, 0, Side.Enemy)] // 相打ちは英雄の敗北
    [InlineData(0, 5, Side.Enemy)]
    [InlineData(5, 0, Side.Hero)]
    public void 英雄のHPが0なら敵のHPに関わらず英雄の敗北になる(int heroHp, int enemyHp, Side expected)
    {
        Assert.Equal(expected, Battle.DecideWinner(heroHp, enemyHp));
    }

    [Fact]
    public void 両陣営のHPが残っていれば決着しない()
    {
        Assert.Null(Battle.DecideWinner(1, 1));
    }
}
