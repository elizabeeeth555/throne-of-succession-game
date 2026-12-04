using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;

namespace ThroneOfSuccession.Core.Tests.Cards;

/// <summary>カタログのカードを途中の状態の戦闘で使うテストの補助。</summary>
internal static class CardTestSupport
{
    /// <summary>カタログの定義から個体を作る。</summary>
    public static CardInstance Instance(int id, CardDefinition definition, bool upgraded = false) => new(new(id), definition, upgraded);

    /// <summary>
    /// 英雄の自ターンの途中から始める。手札は <paramref name="hand"/>（足りない分は斬撃で5枚にそろえる）、敵は固有行動 <paramref name="enemyActions"/>（なければテスト用の手札）。
    /// </summary>
    public static Battle HeroTurn(
        IReadOnlyList<CardInstance> hand,
        ManaColor[] available,
        IReadOnlyList<Playable>? enemyActions = null,
        int enemyHp = CombatTestSupport.Hp,
        Random? random = null)
    {
        var fillers = Enumerable.Range(100, Math.Max(0, CombatTestSupport.HandSize - hand.Count))
            .Select(i => Instance(i, CardCatalog.Slash));
        return new BattleStateBuilder
        {
            Hero = new() { Hand = [.. hand, .. fillers], Available = available },
            Enemy = enemyActions is null ? new() { Hp = enemyHp } : new() { Hp = enemyHp, Hand = enemyActions, DrawCount = 1, MaxPoolSize = 0 },
            Random = random ?? new ScriptedRandom(),
        }.Build();
    }

    /// <summary>手番の陣営がこのカードを、指定した色の使えるマナで（印字コストの左から右の順に）使う。</summary>
    public static void Play(Battle battle, Playable card, params ManaColor[] colors) =>
        battle.Play(new(card.Key, CombatTestSupport.Ids(battle, colors)));

    /// <summary>手番の陣営がこのカードを指定した色で使えるか。</summary>
    public static bool CanPlay(Battle battle, Playable card, params ManaColor[] colors) =>
        battle.CanPlay(new(card.Key, CombatTestSupport.Ids(battle, colors)));
}
