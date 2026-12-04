using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 戦闘での乱数の消費順と、状態の取り出し・戻し（M4-RUN-004「乱数状態の復元」の土台）
public class BattleRandomTests
{
    /// <summary>
    /// 手番の陣営の操作を1つ進める。使える最初のカードを使い、なければ未使用の当ターン抽選分を前から最大2個保存して自ターンを終える。
    /// 判定（<see cref="Battle.CanPlay"/>）を何度も呼ぶので、判定が乱数を進めないことも同時に確かめられる。
    /// </summary>
    private static void Step(Battle battle)
    {
        foreach (var card in battle.Active.Playables)
        {
            if (battle.Active.IsUsed(card.Key))
            {
                continue;
            }

            var available = battle.Active.AvailableMana.ToList();
            var ids = new List<ManaId>();
            foreach (var slot in card.Cost.OrderBy(s => s == CostSlot.Any))
            {
                var mana = available.FirstOrDefault(m => slot == CostSlot.Any || m.Color.ToString() == slot.ToString());
                if (mana is null)
                {
                    break;
                }

                available.Remove(mana);
                ids.Add(mana.Id);
            }

            // 支払いは印字の順に並べる必要があるので、色枠を先に選んだ結果を印字の順に並べ直す。
            if (ids.Count == card.Cost.Count)
            {
                var order = Enumerable.Range(0, card.Cost.Count).OrderBy(i => card.Cost[i] == CostSlot.Any).ToArray();
                var payment = new ManaId[card.Cost.Count];
                for (var i = 0; i < order.Length; i++)
                {
                    payment[order[i]] = ids[i];
                }

                var request = new PlayRequest(card.Key, payment);
                if (battle.CanPlay(request))
                {
                    battle.Play(request);
                    return;
                }
            }
        }

        battle.EndTurn([.. battle.Active.AvailableMana.Where(m => !m.IsCarried).Take(CombatTestSupport.MaxPoolSize).Select(m => m.Id)]);
    }

    /// <summary>決着まで進め、各操作の後の状態を返す。</summary>
    private static List<string> PlayToEnd(Battle battle)
    {
        var snapshots = new List<string> { Snapshot(battle) };
        for (var step = 0; step < 500 && !battle.IsOver; step++)
        {
            Step(battle);
            snapshots.Add(Snapshot(battle));
        }

        Assert.True(battle.IsOver);
        return snapshots;
    }

    [Fact]
    public void 同じ種の乱数で同じ操作をすれば同じ戦闘になる()
    {
        for (ulong seed = 1; seed <= 10; seed++)
        {
            var first = PlayToEnd(Create(random: new DeterministicRandom(seed)));
            var second = PlayToEnd(Create(random: new DeterministicRandom(seed)));

            Assert.Equal(first, second);
        }
    }

    [Fact]
    public void 開始前に取り出した状態に戻すと同じ戦闘をやり直せる()
    {
        var random = new DeterministicRandom(99);
        var saved = random.GetState();
        var first = PlayToEnd(Create(random: random));

        random.Restore(saved);
        var second = PlayToEnd(Create(random: random));

        Assert.Equal(first, second);
    }

    // 戦闘の途中で乱数の状態を取り出し、別の使い方で乱数を進めてから戻しても、戦闘の続きは変わらない。
    [Fact]
    public void 途中で取り出した状態に戻すとその後の戦闘は変わらない()
    {
        var reference = Create(random: new DeterministicRandom(7));
        var random = new DeterministicRandom(7);
        var battle = Create(random: random);
        for (var i = 0; i < 6; i++)
        {
            Step(reference);
            Step(battle);
        }

        var saved = random.GetState();
        for (var i = 0; i < 50; i++)
        {
            random.Next(9);
        }

        random.Restore(saved);

        Assert.Equal(PlayToEnd(reference), PlayToEnd(battle));
    }

    // 消費するのは自ターン開始の抽選だけ（今のカードは乱数を使わない）。1回の抽選で袋から1個ずつ、抽選数ぶん引く。
    [Fact]
    public void 乱数を進めるのは自ターン開始の抽選で抽選数ぶんだけ()
    {
        var random = new ScriptedRandom();
        var battle = Create(random: random);
        Assert.Equal(CombatTestSupport.DrawCount, random.Calls);

        battle.Play(new(TestCards.Red1Damage6.Id, Ids(battle, ManaColor.Red)));
        Assert.Equal(CombatTestSupport.DrawCount, random.Calls);

        battle.EndTurn([]);
        Assert.Equal(CombatTestSupport.DrawCount * 2, random.Calls);
    }

    [Fact]
    public void 違う種では違う抽選になりうる()
    {
        var draws = Enumerable.Range(1, 10)
            .Select(seed => string.Join(",", Create(random: new DeterministicRandom((ulong)seed)).Hero.AvailableMana.Select(m => m.Color)))
            .Distinct()
            .Count();

        Assert.True(draws > 1);
    }
}
