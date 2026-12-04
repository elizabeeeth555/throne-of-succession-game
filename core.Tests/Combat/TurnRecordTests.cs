using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// ターン内の履歴（M4-INS-001 の条件の判定に使う情報）
public class TurnRecordTests
{
    [Fact]
    public void 使ったカードの個体と種類と払ったマナを使った順に記録する()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Carried = [ManaColor.Yellow], Available = [ManaColor.Red, ManaColor.Blue] },
        }.Build();
        var red = Ids(battle, ManaColor.Red);
        var blue = Ids(battle, ManaColor.Blue);
        var carriedYellow = battle.Hero.AvailableMana.Single(m => m.IsCarried);

        battle.Play(new(Blue1Barrier6.Id, blue));
        battle.Play(new(YellowAnyNoEffect.Id, [carriedYellow.Id, red[0]]));

        var plays = battle.Hero.TurnRecord.Plays;
        Assert.Equal(2, plays.Count);
        Assert.Same(Blue1Barrier6, plays[0].Used);
        Assert.Equal(CardKind.Defense, plays[0].Kind);
        Assert.Equal(blue, plays[0].Paid.Select(m => m.Id));
        // テスト用の防御カードも0のダメージを適用する効果なので、0の結果が1件残る。
        Assert.Equal([new DamageResult(0, 0, 0)], plays[0].BodyDamage);

        Assert.Same(YellowAnyNoEffect, plays[1].Used);
        Assert.Equal(CardKind.Support, plays[1].Kind);
        // 支払いは印字コストの左から右の順で、色と持ち越し分か（プール由来）を含む。
        Assert.Equal(
            [(carriedYellow.Id, ManaColor.Yellow, true), (red[0], ManaColor.Red, false)],
            plays[1].Paid.Select(m => (m.Id, m.Color, m.IsCarried)));
        Assert.Empty(battle.Enemy.TurnRecord.Plays);
    }

    [Fact]
    public void 同じ種類の別個体は個体で区別し種類IDは同じになる()
    {
        var battle = new BattleStateBuilder { Hero = new() { Available = [ManaColor.Blue, ManaColor.Blue] } }.Build();
        var blue = Ids(battle, ManaColor.Blue, ManaColor.Blue);

        battle.Play(new(Blue1Barrier6.Id, [blue[0]]));
        battle.Play(new(SecondBlue1Barrier6.Id, [blue[1]]));

        var plays = battle.Hero.TurnRecord.Plays;
        Assert.Equal([Blue1Barrier6.Id, SecondBlue1Barrier6.Id], plays.Select(p => ((CardInstance)p.Used).Id));
        Assert.Equal(Blue1Barrier6Definition.Id, ((CardInstance)plays[0].Used).Definition.Id);
        Assert.Equal(Blue1Barrier6Definition.Id, ((CardInstance)plays[1].Used).Definition.Id);
    }

    [Fact]
    public void 本体のダメージの結果を適用した順に記録する()
    {
        var (battle, card) = CreateWithEffect(
            new ActionEffect(context =>
            {
                context.DealDamage(5, DamageOrigin.Direct, DamageMitigation.Normal);
                context.DealDamage(3, DamageOrigin.Direct, DamageMitigation.IgnoreBarrier);
                context.GainBarrier(2);
            }),
            new CombatantState { Barrier = 4 });

        PlayScripted(battle, card);

        var play = Assert.Single(battle.Hero.TurnRecord.Plays);
        Assert.Equal([new DamageResult(4, 1, 0), new DamageResult(0, 3, 0)], play.BodyDamage);
    }

    // M4-INS-001「連斬」は直接ダメージだけを数えるので、独立のダメージは本体のダメージに記録しない。
    [Fact]
    public void 本体のダメージは直接ダメージだけを記録する()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context =>
        {
            context.DealDamage(4, DamageOrigin.Direct, DamageMitigation.Normal);
            context.DealDamage(3, DamageOrigin.Independent, DamageMitigation.Normal);
        }));

        PlayScripted(battle, card);

        Assert.Equal(Hp - 7, battle.Enemy.Hp);
        Assert.Equal([new DamageResult(0, 4, 0)], Assert.Single(battle.Hero.TurnRecord.Plays).BodyDamage);
    }

    [Fact]
    public void 受けたダメージの通知が例外で抜けても適用したダメージは記録に残る()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context => context.DealDamage(5, DamageOrigin.Direct, DamageMitigation.Normal)));
        battle.DamageTaken += (_, _, _) => throw new InvalidOperationException("受け手の失敗");

        Assert.Throws<InvalidOperationException>(() => PlayScripted(battle, card));

        Assert.Equal(Hp - 5, battle.Enemy.Hp);
        Assert.Equal([new DamageResult(0, 5, 0)], Assert.Single(battle.Hero.TurnRecord.Plays).BodyDamage);
    }

    [Fact]
    public void バリアを得た量は得るたびに合計に足す()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context =>
        {
            context.GainBarrier(3);
            context.GainBarrier(5);
        }));

        PlayScripted(battle, card);

        Assert.Equal(8, battle.Hero.TurnRecord.BarrierGained);
        Assert.Equal(8, battle.Hero.Barrier);
        Assert.Equal(0, battle.Enemy.TurnRecord.BarrierGained);
    }

    // M4-INS-001「鉄壁」は自ターン中に得た合計で判定するので、今のバリア残量とは別に持つ。
    [Fact]
    public void バリアを得た合計は削られても減らず持ち主の次の自ターン開始で0に戻る()
    {
        // 乱数が常に0なので、敵は標準の袋の先頭から赤を引く。
        var battle = new BattleStateBuilder { Hero = new() { Available = [ManaColor.Blue] } }.Build();
        battle.Play(new(Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));
        battle.EndTurn([]);

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Equal(0, battle.Hero.Barrier);
        Assert.Equal(6, battle.Hero.TurnRecord.BarrierGained);

        battle.EndTurn([]);

        Assert.Equal(0, battle.Hero.TurnRecord.BarrierGained);
    }

    [Fact]
    public void 決着したダメージは記録し決着後に適用しなかったダメージは記録しない()
    {
        var (battle, card) = CreateWithEffect(
            new ActionEffect(context =>
            {
                context.DealDamage(10, DamageOrigin.Direct, DamageMitigation.Normal);
                context.DealDamage(5, DamageOrigin.Direct, DamageMitigation.Normal);
            }),
            new CombatantState { Hp = 10 });

        PlayScripted(battle, card);

        Assert.True(battle.IsOver);
        Assert.Equal([new DamageResult(0, 10, 0)], Assert.Single(battle.Hero.TurnRecord.Plays).BodyDamage);
    }

    [Fact]
    public void 効果が例外で抜けても支払いとそれまでに適用したダメージは記録に残る()
    {
        var (battle, card) = CreateWithEffect(new ActionEffect(context =>
        {
            context.DealDamage(2, DamageOrigin.Direct, DamageMitigation.Normal);
            throw new InvalidOperationException("解決中の失敗");
        }));

        Assert.Throws<InvalidOperationException>(() => PlayScripted(battle, card));

        var play = Assert.Single(battle.Hero.TurnRecord.Plays);
        Assert.Same(card, play.Used);
        Assert.Equal([new DamageResult(0, 2, 0)], play.BodyDamage);
    }

    [Fact]
    public void 使えなかった要求は記録しない()
    {
        var battle = new BattleStateBuilder { Hero = new() { Available = [ManaColor.Red] } }.Build();
        var red = Ids(battle, ManaColor.Red);

        Assert.False(battle.CanPlay(new(Blue1Barrier6.Id, red)));
        Assert.Throws<InvalidOperationException>(() => battle.Play(new(Blue1Barrier6.Id, red)));

        Assert.Empty(battle.Hero.TurnRecord.Plays);
    }

    // 履歴は持ち主の次の自ターン開始で消す。相手ターンの間は残る。
    [Fact]
    public void 履歴は相手ターンの間は残り持ち主の次の自ターン開始で消える()
    {
        var battle = Create();
        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));
        var heroPlays = battle.Hero.TurnRecord.Plays.ToArray();

        battle.EndTurn([]);

        Assert.Equal(Side.Enemy, battle.ActiveSide);
        Assert.Equal(heroPlays, battle.Hero.TurnRecord.Plays);
        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));
        Assert.Single(battle.Enemy.TurnRecord.Plays);

        battle.EndTurn([]);

        Assert.Equal(Side.Hero, battle.ActiveSide);
        Assert.Empty(battle.Hero.TurnRecord.Plays);
        Assert.Single(battle.Enemy.TurnRecord.Plays);

        battle.EndTurn([]);

        Assert.Empty(battle.Enemy.TurnRecord.Plays);
    }

    [Fact]
    public void 公開した履歴はキャストしても書き換えられない()
    {
        var battle = new BattleStateBuilder { Hero = new() { Available = [ManaColor.Red] } }.Build();
        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));
        var play = battle.Hero.TurnRecord.Plays[0];

        Assert.Throws<NotSupportedException>(() => ((IList<PlayRecord>)battle.Hero.TurnRecord.Plays).Clear());
        Assert.Throws<NotSupportedException>(() => ((IList<Mana>)play.Paid).Clear());
        Assert.Throws<NotSupportedException>(() => ((IList<DamageResult>)play.BodyDamage).Clear());
    }
}
