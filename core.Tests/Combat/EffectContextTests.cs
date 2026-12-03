using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// EffectContext はカード効果の解決の間だけ有効
public class EffectContextTests
{
    /// <summary>受け取ったコンテキストを保持する効果。<paramref name="throwOnResolve"/> なら保持した後に例外で抜ける。</summary>
    private sealed class ContextKeepingEffect(bool throwOnResolve) : ICardEffect
    {
        public EffectContext? Kept { get; private set; }

        public string? FindError(CardPlay play) => null;

        public void Resolve(CardPlay play, EffectContext context)
        {
            Kept = context;
            context.DealDamage(1, DamageOrigin.Direct, DamageMitigation.Normal);
            if (throwOnResolve)
            {
                throw new InvalidOperationException("解決中の失敗");
            }
        }
    }

    private static (Battle Battle, CardInstance Card, ContextKeepingEffect Effect) Create(bool throwOnResolve)
    {
        var effect = new ContextKeepingEffect(throwOnResolve);
        var card = new CardInstance(new(10), new CardDefinition(new("test_red1_keep_context"), "赤1・コンテキスト保持", CardKind.Attack, CardStyle.Common, [CostSlot.Red], effect), isUpgraded: false);
        var battle = new BattleStateBuilder
        {
            Hero = new() { Hand = [Red1Damage6, Red2Damage14, Blue1Barrier6, YellowAnyNoEffect, card], Available = [ManaColor.Red] },
        }.Build();
        return (battle, card, effect);
    }

    [Fact]
    public void 保持したコンテキストを解決後に使うと例外になり状態は変わらない()
    {
        var (battle, card, effect) = Create(throwOnResolve: false);
        battle.PlayCard(new(card.Id, Ids(battle, ManaColor.Red)));
        var kept = Assert.IsType<EffectContext>(effect.Kept);
        var before = Snapshot(battle);

        Assert.Throws<InvalidOperationException>(() => kept.DealDamage(Hp, DamageOrigin.Direct, DamageMitigation.Normal));
        Assert.Throws<InvalidOperationException>(() => kept.GainBarrier(5));

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(Hp - 1, battle.Enemy.Hp);
        Assert.False(battle.IsOver);
    }

    [Fact]
    public void 解決が例外で抜けた場合もコンテキストは無効になる()
    {
        var (battle, card, effect) = Create(throwOnResolve: true);
        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(new(card.Id, Ids(battle, ManaColor.Red))));
        var kept = Assert.IsType<EffectContext>(effect.Kept);
        var before = Snapshot(battle);

        Assert.Throws<InvalidOperationException>(() => kept.DealDamage(Hp, DamageOrigin.Direct, DamageMitigation.Normal));
        Assert.Throws<InvalidOperationException>(() => kept.GainBarrier(5));

        Assert.Equal(before, Snapshot(battle));
    }
}
