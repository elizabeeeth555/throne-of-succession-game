using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 待機効果の共通の仕組み：同名の待機効果・2段目・期限・値の修正と消費・受けたダメージ・自ターン開始（M4-BAT-004）
public class PendingEffectTests
{
    private const string Watch = "test_watch";
    private const string SecondStage = "test_watch_second";

    /// <summary>赤1で使う、テスト用の効果のカード。</summary>
    private static CardInstance Card(int id, ICardEffect effect) =>
        new(new(id), new CardDefinition(new($"test_pending_card{id}"), $"テスト用{id}", CardKind.Support, CardStyle.Common, [CostSlot.Red], effect), isUpgraded: false);

    /// <summary>英雄の自ターンの途中から始める。手札はテスト用の5枚に <paramref name="extra"/> を足したもの。</summary>
    private static Battle HeroTurn(
        IReadOnlyList<CardInstance> extra,
        ManaColor[] available,
        IReadOnlyList<PendingEffect>? heroPending = null,
        CombatantState? enemy = null,
        Random? random = null) =>
        new BattleStateBuilder
        {
            Hero = new() { Hand = [.. Hand(), .. extra], Available = available, PendingEffects = heroPending ?? [] },
            Enemy = enemy ?? new(),
            Random = random ?? new ScriptedRandom(),
        }.Build();

    private static void PlayRed(Battle battle, CardInstance card) => battle.Play(new(card.Id, Ids(battle, ManaColor.Red)));

    // ---- 同名の待機効果（共通の合法性判定） ----

    [Fact]
    public void 同名の待機効果が残っている間は待機効果だけのカードは使えず状態も変わらない()
    {
        var card = Card(10, new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(Watch)));
        var battle = HeroTurn([card], [ManaColor.Red], heroPending: [new TestPending(Watch)]);
        var request = new PlayRequest(card.Id, Ids(battle, ManaColor.Red));
        var before = Snapshot(battle);

        Assert.False(battle.CanPlay(request));
        Assert.Throws<InvalidOperationException>(() => battle.Play(request));

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal([new TestPending(Watch)], battle.Hero.PendingEffects);
    }

    [Fact]
    public void 同名の待機効果が残っていても即時効果を持つカードは使え即時効果だけを解決する()
    {
        // 残っている待機効果と、カードが付けようとする待機効果は期限が違う。上書き・期限の延長がないことを確かめる。
        var remaining = new TestPending(Watch, PendingEffectExpiry.NextOpponentTurnEnd);
        var effect = new PendingSourceEffect(Watch, immediateBarrier: 4, () => new TestPending(Watch, PendingEffectExpiry.OwnerNextTurnStart));
        var card = Card(10, effect);
        var battle = HeroTurn([card], [ManaColor.Red], heroPending: [remaining]);

        PlayRed(battle, card);

        Assert.Equal(4, battle.Hero.Barrier);
        Assert.True(battle.Hero.IsUsed(card.Id));
        Assert.False(effect.LastAttached);
        Assert.Equal([remaining], battle.Hero.PendingEffects);
    }

    [Fact]
    public void 同名の待機効果がなければ待機効果を付ける()
    {
        var effect = new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(Watch));
        var card = Card(10, effect);
        var battle = HeroTurn([card], [ManaColor.Red]);

        PlayRed(battle, card);

        Assert.True(effect.LastAttached);
        Assert.Equal(Watch, Assert.Single(battle.Hero.PendingEffects).Key.Value);
    }

    [Fact]
    public void 二段目の待機効果は別のキーなので同名の判定に含めない()
    {
        var effect = new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(Watch));
        var card = Card(10, effect);
        var battle = HeroTurn([card], [ManaColor.Red], heroPending: [new TestPending(SecondStage)]);

        Assert.True(battle.CanPlay(new(card.Id, Ids(battle, ManaColor.Red))));
        PlayRed(battle, card);

        Assert.True(effect.LastAttached);
        Assert.Equal([SecondStage, Watch], battle.Hero.PendingEffects.Select(e => e.Key.Value));
    }

    [Fact]
    public void 相手に同じキーの待機効果があっても自分のカードの判定には含めない()
    {
        var effect = new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(Watch));
        var card = Card(10, effect);
        var battle = HeroTurn([card], [ManaColor.Red], enemy: new() { PendingEffects = [new TestPending(Watch)] });

        PlayRed(battle, card);

        Assert.True(effect.LastAttached);
        Assert.Single(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 宣言と別のキーの待機効果は付けられない()
    {
        var card = Card(10, new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(SecondStage)));
        var battle = HeroTurn([card], [ManaColor.Red]);

        Assert.Throws<InvalidOperationException>(() => PlayRed(battle, card));

        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 待機効果を宣言していない効果は待機効果を付けられない()
    {
        var card = Card(10, new ActionEffect(context => context.AddPendingEffect(new TestPending(Watch))));
        var battle = HeroTurn([card], [ManaColor.Red]);

        Assert.Throws<InvalidOperationException>(() => PlayRed(battle, card));

        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 同じキーの待機効果を2つ持つ状態は組み立てられない()
    {
        Assert.Throws<ArgumentException>(() => HeroTurn([], [], heroPending: [new TestPending(Watch), new TestPending(Watch, PendingEffectExpiry.NextOpponentTurnEnd)]));
    }

    // ---- 期限 ----

    [Fact]
    public void 持ち主の次の自ターン開始が期限の待機効果は相手ターンの間は残り次の自ターン開始で消える()
    {
        var card = Card(10, new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(Watch, PendingEffectExpiry.OwnerNextTurnStart)));
        var battle = HeroTurn([card], [ManaColor.Red]);
        PlayRed(battle, card);

        battle.EndTurn([]);
        Assert.Single(battle.Hero.PendingEffects);

        battle.EndTurn([]);
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 直後の相手ターン終了が期限の待機効果は自分のターン終了では残り相手ターンの終了で消える()
    {
        var card = Card(10, new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(Watch, PendingEffectExpiry.NextOpponentTurnEnd)));
        var battle = HeroTurn([card], [ManaColor.Red]);
        PlayRed(battle, card);

        battle.EndTurn([]);
        Assert.Single(battle.Hero.PendingEffects);

        battle.EndTurn([]);
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 持ち主の次の自ターン終了が期限の待機効果は付けた自ターンの終了では残り次の自ターンの終了で消える()
    {
        var card = Card(10, new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(Watch, PendingEffectExpiry.OwnerNextTurnEnd)));
        var battle = HeroTurn([card], [ManaColor.Red]);
        PlayRed(battle, card);

        // 付けた自ターンの終了 → 相手ターンの終了（次の自ターン開始）では残る。
        battle.EndTurn([]);
        Assert.Single(battle.Hero.PendingEffects);
        battle.EndTurn([]);
        Assert.Single(battle.Hero.PendingEffects);

        // 次の自ターンの終了で消える。
        battle.EndTurn([]);
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 持ち主の次の自ターン終了が期限の待機効果は相手ターンに付いたなら直後の自ターンの終了で消える()
    {
        var card = Card(10, new PendingSourceEffect(Watch, immediateBarrier: 0, () => new TestPending(Watch, PendingEffectExpiry.OwnerNextTurnEnd)));
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = Hand() },
            Enemy = new() { Hand = [.. Hand(), card], Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
            Random = new ScriptedRandom(),
        }.Build();
        PlayRed(battle, card);

        // 敵の自ターンに付けたものは、敵の次の自ターンの終了まで残る。英雄の自ターンの終了では消えない。
        battle.EndTurn([]);
        battle.EndTurn([]);
        Assert.Single(battle.Enemy.PendingEffects);
        battle.EndTurn([]);
        Assert.Empty(battle.Enemy.PendingEffects);
    }

    [Fact]
    public void 途中の状態から組み立てた戦闘に最初から付いている次の自ターン終了が期限の待機効果は今の自ターンの終了で消える()
    {
        var battle = HeroTurn([], [], heroPending: [new TestPending(Watch, PendingEffectExpiry.OwnerNextTurnEnd)]);

        battle.EndTurn([]);

        Assert.Empty(battle.Hero.PendingEffects);
    }

    // ---- 値の修正と消費 ----

    [Fact]
    public void 待機効果の倍率は基礎値にかけて端数を切り捨て加算はその後に足す()
    {
        var battle = HeroTurn(
            [],
            [ManaColor.Red],
            heroPending: [new AddingPending(Watch, 3, Consume: false), new MultiplyingPending(SecondStage, 125)]);

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        // 付けた順によらず倍率が先：6×1.25＝7.5→7、＋3＝10（加算が先なら (6＋3)×1.25＝11）。
        Assert.Equal(Hp - 10, battle.Enemy.Hp);
    }

    [Fact]
    public void 待機効果の倍率が複数あれば付けた順に1つずつかけてそれぞれ切り捨てる()
    {
        var battle = HeroTurn(
            [],
            [ManaColor.Blue],
            heroPending: [new MultiplyingPending(Watch, 150), new MultiplyingPending(SecondStage, 150)]);

        battle.Play(new(Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));

        // バリアにもかかる：6×1.5＝9、9×1.5＝13.5→13。
        Assert.Equal(13, battle.Hero.Barrier);
        Assert.Equal(13, battle.Hero.TurnRecord.BarrierGained);
    }

    [Fact]
    public void 待機効果の加算は基礎値の後バリアの吸収の前に入る()
    {
        var battle = HeroTurn([], [ManaColor.Red], heroPending: [new AddingPending(Watch, 3, Consume: false)], enemy: new() { Barrier = 2 });

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        // 6＋3＝9のうち2をバリアが吸収し、7がHPへ。
        Assert.Equal((Hp - 7, 0), (battle.Enemy.Hp, battle.Enemy.Barrier));
        Assert.Equal([new DamageResult(2, 7, 0)], battle.Hero.TurnRecord.Plays[0].BodyDamage);
        Assert.Single(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 待機効果の加算はバリアにも入り履歴の合計にも含める()
    {
        var battle = HeroTurn([], [ManaColor.Blue], heroPending: [new AddingPending(Watch, 3, Consume: false)]);

        battle.Play(new(Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));

        Assert.Equal(9, battle.Hero.Barrier);
        Assert.Equal(9, battle.Hero.TurnRecord.BarrierGained);
    }

    [Fact]
    public void 消費すると返した待機効果は修正した値を適用した直後に取り除かれる()
    {
        var battle = HeroTurn([], [ManaColor.Red, ManaColor.Red, ManaColor.Red], heroPending: [new AddingPending(Watch, 3, Consume: true)]);

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));
        Assert.Empty(battle.Hero.PendingEffects);

        battle.Play(new(Red2Damage14.Id, Ids(battle, ManaColor.Red, ManaColor.Red)));
        Assert.Equal(Hp - 9 - 14, battle.Enemy.Hp);
    }

    [Fact]
    public void 待機効果は持ち主が出す値だけを修正し相手が出す値は修正しない()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { PendingEffects = [new AddingPending(Watch, 3, Consume: true)] },
            Enemy = new() { Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Equal(Hp - 6, battle.Hero.Hp);
        Assert.Single(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 使用中に付けた待機効果はその使用自身の値を修正しない()
    {
        var effect = new PendingSourceEffect(
            Watch,
            immediateBarrier: 0,
            () => new AddingPending(Watch, 3, Consume: false),
            afterAttach: context => context.DealDamage(6, DamageOrigin.Direct, DamageMitigation.Normal));
        var card = Card(10, effect);
        var battle = HeroTurn([card], [ManaColor.Red, ManaColor.Red]);

        PlayRed(battle, card);
        Assert.Equal(Hp - 6, battle.Enemy.Hp);

        // 次のカードからは修正する。
        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));
        Assert.Equal(Hp - 6 - 9, battle.Enemy.Hp);
    }

    [Fact]
    public void 使用で消費する待機効果は持ち主の次の使用の解決後に値の修正によらず取り除かれる()
    {
        var effect = new PendingSourceEffect(Watch, immediateBarrier: 0, () => new ConsumedByPlayPending(Watch));
        var card = Card(10, effect);
        var battle = HeroTurn([card], [ManaColor.Red, ManaColor.Yellow, ManaColor.Blue]);

        // 付けた使用自身では消費しない。
        PlayRed(battle, card);
        Assert.Single(battle.Hero.PendingEffects);

        // 値を出さないカードでも消費する。
        battle.Play(new(YellowAnyNoEffect.Id, Ids(battle, ManaColor.Yellow, ManaColor.Blue)));
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 使用で消費する待機効果は相手の使用では消費しない()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { PendingEffects = [new ConsumedByPlayPending(Watch)] },
            Enemy = new() { Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Single(battle.Hero.PendingEffects);
    }

    // ---- 受けたダメージ ----

    [Fact]
    public void 受けたダメージは受けた陣営の待機効果に文脈と結果つきで渡る()
    {
        var heroLog = new List<(DamageContext Context, DamageResult Result)>();
        var enemyLog = new List<(DamageContext Context, DamageResult Result)>();
        var battle = new BattleStateBuilder
        {
            Hero = new() { Barrier = 2, PendingEffects = [new DamageRecordingPending(Watch, heroLog)] },
            Enemy = new() { Available = [ManaColor.Red], PendingEffects = [new DamageRecordingPending(Watch, enemyLog)] },
            ActiveSide = Side.Enemy,
        }.Build();

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        var (context, result) = Assert.Single(heroLog);
        Assert.Equal(Side.Enemy, context.Source);
        Assert.Same(Red1Damage6, context.SourcePlayable);
        Assert.True(context.IsDirect);
        Assert.Equal(new DamageResult(2, 4, 0), result);
        Assert.Empty(enemyLog);
    }

    [Fact]
    public void 決着したダメージは待機効果に渡らない()
    {
        var log = new List<(DamageContext Context, DamageResult Result)>();
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hp = 6, PendingEffects = [new DamageRecordingPending(Watch, log)] },
            Enemy = new() { Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Equal(Side.Enemy, battle.Winner);
        Assert.Empty(log);
    }

    [Fact]
    public void 受けたダメージのフックは待機効果を消費して別のキーの待機効果を付けられる()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new()
            {
                PendingEffects =
                [
                    new DamageReactingPending(Watch, context =>
                    {
                        context.AddPendingEffect(new TestPending(SecondStage));
                        context.Consume();
                    }),
                ],
            },
            Enemy = new() { Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();

        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Equal([SecondStage], battle.Hero.PendingEffects.Select(e => e.Key.Value));
    }

    [Fact]
    public void 手番でない陣営は追加で引けない()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { PendingEffects = [new DamageReactingPending(Watch, context => context.DrawMana())] },
            Enemy = new() { Available = [ManaColor.Red] },
            ActiveSide = Side.Enemy,
        }.Build();

        Assert.Throws<InvalidOperationException>(() => battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red))));

        Assert.Empty(battle.Hero.AvailableMana);
    }

    // ---- 自ターン開始 ----

    [Fact]
    public void 自ターン開始のフックは通常の抽選の後に呼ばれ追加で引いたマナは当ターン抽選と同じ扱い()
    {
        var countAtHook = -1;
        var random = new ScriptedRandom();
        var battle = new BattleStateBuilder
        {
            Hero = new()
            {
                PendingEffects =
                [
                    new TurnStartPending(Watch, context =>
                    {
                        countAtHook = random.Calls;
                        context.DrawMana();
                        context.Consume();
                    }),
                ],
            },
            ActiveSide = Side.Enemy,
            Random = random,
        }.Build();

        battle.EndTurn([]);

        Assert.Equal(DrawCount, countAtHook);
        Assert.Equal(DrawCount + 1, random.Calls);
        Assert.Equal(DrawCount + 1, battle.Hero.AvailableMana.Count);
        Assert.All(battle.Hero.AvailableMana, m => Assert.False(m.IsCarried));
        Assert.Equal(DrawCount + 1, battle.Hero.AvailableMana.Select(m => m.Id).Distinct().Count());
        Assert.Empty(battle.Hero.PendingEffects);
    }

    [Fact]
    public void 自ターン開始のフックで消費して付け直した同じキー同じ値の待機効果は古い効果の失効で消えない()
    {
        var original = new ReattachingPending(Watch);
        var battle = new BattleStateBuilder
        {
            Hero = new() { PendingEffects = [original] },
            ActiveSide = Side.Enemy,
        }.Build();

        battle.EndTurn([]);

        // 失効するのは自ターン開始の時点で付いていた古い効果だけ。付け直した効果は値が等しくても別の効果として残る。
        var reattached = Assert.Single(battle.Hero.PendingEffects);
        Assert.Equal(original, reattached);
        Assert.NotSame(original, reattached);
    }

    // ---- 決着後・解決後の操作 ----

    [Fact]
    public void 決着した後は追加の抽選と待機効果の追加も状態を変えない()
    {
        var attached = (bool?)null;
        var card = Card(10, new DecidingThenOperatingEffect(Watch, context =>
        {
            context.DealDamage(Hp, DamageOrigin.Direct, DamageMitigation.Normal);
            context.DrawMana();
            attached = context.AddPendingEffect(new TestPending(Watch));
            context.GainBarrier(5);
        }));
        var battle = HeroTurn([card], [ManaColor.Red]);

        PlayRed(battle, card);

        Assert.Equal(Side.Hero, battle.Winner);
        Assert.Empty(battle.Hero.AvailableMana);
        Assert.False(attached);
        Assert.Empty(battle.Hero.PendingEffects);
        Assert.Equal(0, battle.Hero.Barrier);
    }

    [Fact]
    public void 解決後に保持したコンテキストで追加の抽選と待機効果の追加をすると例外になる()
    {
        EffectContext? kept = null;
        var card = Card(10, new DecidingThenOperatingEffect(Watch, context => kept = context));
        var battle = HeroTurn([card], [ManaColor.Red]);
        PlayRed(battle, card);
        var before = Snapshot(battle);

        Assert.NotNull(kept);
        Assert.Throws<InvalidOperationException>(() => kept.DrawMana());
        Assert.Throws<InvalidOperationException>(() => kept.AddPendingEffect(new TestPending(Watch)));

        Assert.Equal(before, Snapshot(battle));
        Assert.Empty(battle.Hero.PendingEffects);
    }

    /// <summary>待機効果を宣言し、本体では決めた操作をする効果。</summary>
    private sealed class DecidingThenOperatingEffect(string key, Action<EffectContext> resolve) : IPendingEffectSource
    {
        public PendingEffectKey PendingEffectKey => new(key);

        public bool HasImmediateEffect => true;

        public string? FindError(Usage usage) => null;

        public void Resolve(Usage usage, EffectContext context) => resolve(context);
    }
}
