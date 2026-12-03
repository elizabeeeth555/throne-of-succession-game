using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 合法性の判定（M4-BAT-001「合法な支払い・対象・追加選択を確定してから消費」）：共通の判定と効果ごとの判定の2層
public class PlayLegalityTests
{
    /// <summary>テスト用の固有の選択：色を1つ指定する。</summary>
    private sealed record ColorChoice(ManaColor Color) : CardChoice;

    private sealed record OtherChoice : CardChoice;

    /// <summary>
    /// 固有の選択（<see cref="ColorChoice"/>）を必須とし、指定した色のマナが支払い以外に残っていることを固有の合法性の条件にする効果。
    /// 判定が呼ばれた回数と、受け取った使用の内容を記録する。
    /// </summary>
    private sealed class ColorChoiceEffect : ICardEffect
    {
        public int FindErrorCalls { get; private set; }

        public CardPlay? LastChecked { get; private set; }

        public string? FindError(CardPlay play)
        {
            FindErrorCalls++;
            LastChecked = play;
            if (play.Choice is not ColorChoice choice)
            {
                return "色の指定が必要です。";
            }

            return play.User.AvailableMana.Except(play.Paid).Any(m => m.Color == choice.Color)
                ? null
                : "指定した色のマナが残っていません。";
        }

        public void Resolve(CardPlay play, EffectContext context) => context.DealDamage(1, DamageOrigin.Direct, DamageMitigation.Normal);
    }

    private static (Battle Battle, CardInstance Card, ColorChoiceEffect Effect, ScriptedRandom Random) Create()
    {
        var effect = new ColorChoiceEffect();
        var card = new CardInstance(new(10), new CardDefinition(new("test_yellow1_color_choice"), "黄1・色指定", CardKind.Support, CardStyle.Common, [CostSlot.Yellow], effect), isUpgraded: false);
        var random = new ScriptedRandom();
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [Red1Damage6, Red2Damage14, Blue1Barrier6, YellowAnyNoEffect, card], Available = [ManaColor.Yellow, ManaColor.Red, ManaColor.Blue] },
            Random = random,
        }.Build();
        return (battle, card, effect, random);
    }

    [Fact]
    public void 効果ごとの判定は固有の選択の有無と型と内容を確かめる()
    {
        var (battle, card, _, _) = Create();
        var yellow = Ids(battle, ManaColor.Yellow);

        Assert.False(battle.CanPlayCard(new(card.Id, yellow)));
        Assert.False(battle.CanPlayCard(new(card.Id, yellow, new OtherChoice())));
        // 黄は支払いに使うので、残っていない。
        Assert.False(battle.CanPlayCard(new(card.Id, yellow, new ColorChoice(ManaColor.Yellow))));
        Assert.True(battle.CanPlayCard(new(card.Id, yellow, new ColorChoice(ManaColor.Red))));
        Assert.True(battle.CanPlayCard(new(card.Id, yellow, new ColorChoice(ManaColor.Blue))));
    }

    [Fact]
    public void 効果ごとの判定は共通の判定を通った使用にだけ行う()
    {
        var (battle, card, effect, _) = Create();
        var choice = new ColorChoice(ManaColor.Red);

        Assert.False(battle.CanPlayCard(new(card.Id, Ids(battle, ManaColor.Red), choice)));
        Assert.False(battle.CanPlayCard(new(card.Id, [], choice)));
        Assert.False(battle.CanPlayCard(new(card.Id, [new ManaId(999)], choice)));
        Assert.Equal(0, effect.FindErrorCalls);

        Assert.True(battle.CanPlayCard(new(card.Id, Ids(battle, ManaColor.Yellow), choice)));
        Assert.Equal(1, effect.FindErrorCalls);
    }

    [Fact]
    public void 効果ごとの判定には使う陣営と相手と個体と枠の順の支払いと選択が渡る()
    {
        var (battle, card, effect, _) = Create();
        var yellow = Ids(battle, ManaColor.Yellow);
        var choice = new ColorChoice(ManaColor.Blue);

        battle.CanPlayCard(new(card.Id, yellow, choice));

        var play = Assert.IsType<CardPlay>(effect.LastChecked);
        Assert.Same(battle.Hero, play.User);
        Assert.Same(battle.Enemy, play.Opponent);
        Assert.Same(card, play.Card);
        Assert.Equal(yellow, play.Paid.Select(m => m.Id));
        Assert.Same(choice, play.Choice);
    }

    [Fact]
    public void 判定は合法でも不正でも状態と乱数を変えず不正な要求では何も消費しない()
    {
        var (battle, card, _, random) = Create();
        var yellow = Ids(battle, ManaColor.Yellow);
        var red = Ids(battle, ManaColor.Red);
        var before = Snapshot(battle);
        var calls = random.Calls;

        PlayRequest[] requests =
        [
            new(card.Id, yellow, new ColorChoice(ManaColor.Red)),
            new(card.Id, yellow),
            new(card.Id, yellow, new ColorChoice(ManaColor.Yellow)),
            new(card.Id, red, new ColorChoice(ManaColor.Blue)),
            new(Red1Damage6.Id, red, new OtherChoice()),
            new(Red1Damage6.Id, red),
        ];
        for (var round = 0; round < 3; round++)
        {
            foreach (var request in requests)
            {
                battle.CanPlayCard(request);
            }
        }

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(calls, random.Calls);

        // 効果ごとの判定で不正になった要求は、共通の判定を通っていても何も消費しない。
        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(new(card.Id, yellow, new ColorChoice(ManaColor.Yellow))));
        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(calls, random.Calls);

        battle.PlayCard(new(card.Id, yellow, new ColorChoice(ManaColor.Red)));
        Assert.True(battle.Hero.IsCardUsed(card.Id));
        Assert.Equal(Hp - 1, battle.Enemy.Hp);
    }

    private sealed class NegativeDamageEffect : ICardEffect
    {
        public string? FindError(CardPlay play) => null;

        public void Resolve(CardPlay play, EffectContext context) => context.DealDamage(-1, DamageOrigin.Direct, DamageMitigation.Normal);
    }

    private sealed class NegativeBarrierEffect : ICardEffect
    {
        public string? FindError(CardPlay play) => null;

        public void Resolve(CardPlay play, EffectContext context) => context.GainBarrier(-1);
    }

    public static TheoryData<string> NegativeEffects { get; } = new() { "damage", "barrier" };

    [Theory]
    [MemberData(nameof(NegativeEffects))]
    public void 効果は負のダメージや負のバリアを与えられない(string kind)
    {
        ICardEffect effect = kind == "damage" ? new NegativeDamageEffect() : new NegativeBarrierEffect();
        var card = new CardInstance(new(10), new CardDefinition(new("test_red1_negative"), "赤1・負の値", CardKind.Attack, CardStyle.Common, [CostSlot.Red], effect), isUpgraded: false);
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [Red1Damage6, Red2Damage14, Blue1Barrier6, YellowAnyNoEffect, card], Available = [ManaColor.Red] },
        }.Build();

        Assert.Throws<ArgumentOutOfRangeException>(() => battle.PlayCard(new(card.Id, Ids(battle, ManaColor.Red))));
        Assert.Equal(Hp, battle.Enemy.Hp);
        Assert.Equal(0, battle.Hero.Barrier);
    }
}
