using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 5ルールを通しで動かす確認。双方を同じ単純な手順で操作し、決着まで進むことを確かめる。
public class FullBattleTests
{
    [Fact]
    public void 乱数の種を固定した戦闘は合法な操作だけで決着まで進む()
    {
        for (var seed = 1; seed <= 20; seed++)
        {
            var battle = Create(random: new Random(seed));

            for (var step = 0; step < 500 && !battle.IsOver; step++)
            {
                if (!TryPlayFirstPlayable(battle))
                {
                    // 未使用の当ターン抽選分を前から最大2個保存する。
                    var save = battle.Active.AvailableMana.Where(m => !m.IsCarried).Take(CombatTestSupport.MaxPoolSize);
                    battle.EndTurn([.. save.Select(m => m.Id)]);
                }

                foreach (var side in new[] { battle.Hero, battle.Enemy })
                {
                    Assert.InRange(side.Hp, 0, Hp);
                    Assert.True(side.Pool.Count <= CombatTestSupport.MaxPoolSize);
                    Assert.True(side.AvailableMana.Count <= CombatTestSupport.DrawCount + CombatTestSupport.MaxPoolSize);
                }
            }

            Assert.True(battle.IsOver, $"seed {seed} で決着しなかった");
            Assert.Equal(0, battle.Get(battle.Winner!.Value == Side.Hero ? Side.Enemy : Side.Hero).Hp);
        }
    }

    /// <summary>手番の陣営が使える最初のカードを、色枠を先に満たす支払いで使う。</summary>
    private static bool TryPlayFirstPlayable(Battle battle)
    {
        foreach (var card in battle.Active.Playables)
        {
            if (battle.Active.IsUsed(card.Key))
            {
                continue;
            }

            var ids = FindPayment(battle.Active.AvailableMana, card.Cost);
            if (ids is not null)
            {
                Assert.True(battle.CanPlay(new(card.Key, ids)));
                battle.Play(new(card.Key, ids));
                return true;
            }
        }

        return false;
    }

    private static ManaId[]? FindPayment(IReadOnlyList<Mana> available, IReadOnlyList<CostSlot> cost)
    {
        var remaining = available.ToList();
        var ids = new ManaId[cost.Count];
        var order = Enumerable.Range(0, cost.Count).OrderBy(i => cost[i] == CostSlot.Any);
        foreach (var i in order)
        {
            var mana = remaining.FirstOrDefault(m => cost[i] == CostSlot.Any || m.Color.ToString() == cost[i].ToString());
            if (mana is null)
            {
                return null;
            }

            remaining.Remove(mana);
            ids[i] = mana.Id;
        }

        return ids;
    }
}
