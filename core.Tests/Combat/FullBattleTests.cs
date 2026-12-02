using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 5ルールを通しで動かす確認。
// 旧：「seeded full battles preserve counts and terminate」（マナ変換・ボスAIは対象外。双方を同じ単純な手順で操作する）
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
                    var save = battle.Active.AvailableMana.Where(m => !m.IsCarried).Take(Battle.MaxPoolSize);
                    battle.EndTurn([.. save.Select(m => m.Id)]);
                }

                foreach (var side in new[] { battle.Hero, battle.Enemy })
                {
                    Assert.InRange(side.Hp, 0, Hp);
                    Assert.True(side.Pool.Count <= Battle.MaxPoolSize);
                    Assert.True(side.AvailableMana.Count <= Battle.DrawPerTurn + Battle.MaxPoolSize);
                }
            }

            Assert.True(battle.IsOver, $"seed {seed} で決着しなかった");
            Assert.Equal(0, battle.Get(battle.Winner!.Value == Side.Hero ? Side.Enemy : Side.Hero).Hp);
        }
    }

    /// <summary>手番の陣営が使える最初のカードを、色枠を先に満たす支払いで使う。</summary>
    private static bool TryPlayFirstPlayable(Battle battle)
    {
        for (var index = 0; index < Battle.HandSize; index++)
        {
            if (battle.Active.IsCardUsed(index))
            {
                continue;
            }

            var ids = FindPayment(battle.Active.AvailableMana, battle.Active.Cards[index].Cost);
            if (ids is not null)
            {
                Assert.True(battle.CanPlayCard(index, ids));
                battle.PlayCard(index, ids);
                return true;
            }
        }

        return false;
    }

    private static int[]? FindPayment(IReadOnlyList<Mana> available, IReadOnlyList<CostSlot> cost)
    {
        var remaining = available.ToList();
        var ids = new int[cost.Count];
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
