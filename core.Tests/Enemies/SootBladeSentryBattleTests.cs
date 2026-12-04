using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Enemies;

// 英雄と煤刃の衛兵の1戦闘を、乱数の種を固定して決着まで通しで動かす確認。
public class SootBladeSentryBattleTests
{
    private const int MaxSteps = 500;

    /// <summary>
    /// 英雄の条件：HP40・袋は赤3青3黄3・抽選3・プール2（M4-RUN-001・M4-BAT-002）。
    /// 手札は力の初期デッキ（基本攻撃2枚・基本防御・強撃）に、まだカタログにない基本補助の代わりに結界を入れた5枚。
    /// </summary>
    private static CombatantSetup Hero() =>
        new(
            40,
            [
                new CardInstance(new(1), CardCatalog.BasicAttack, isUpgraded: false),
                new CardInstance(new(2), CardCatalog.BasicAttack, isUpgraded: false),
                new CardInstance(new(3), CardCatalog.BasicDefense, isUpgraded: false),
                new CardInstance(new(4), CardCatalog.PowerStrike, isUpgraded: false),
                new CardInstance(new(5), CardCatalog.Ward, isUpgraded: false),
            ],
            [
                ManaColor.Red, ManaColor.Red, ManaColor.Red,
                ManaColor.Blue, ManaColor.Blue, ManaColor.Blue,
                ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow,
            ],
            DrawCount: 3,
            MaxPoolSize: 2);

    [Fact]
    public void 乱数の種を固定した英雄と衛兵の戦闘は決着まで進み衛兵は毎ターン合法な行動を使う()
    {
        var sentry = EnemyCatalog.SootBladeSentry;
        var winners = new HashSet<Side>();
        for (ulong seed = 1; seed <= 20; seed++)
        {
            var battle = new Battle(Hero(), sentry.Setup, new DeterministicRandom(seed));
            var sentryTurns = 0;

            for (var step = 0; step < MaxSteps && !battle.IsOver; step++)
            {
                if (battle.ActiveSide == Side.Hero)
                {
                    HeroStep(battle);
                    continue;
                }

                var request = sentry.Strategy.ChooseNextPlay(battle);
                if (request is not null)
                {
                    battle.Play(request);
                    continue;
                }

                // 合法な行動があれば必ず使う（M4-ENEMY-001）。衛兵は抽選1でどの色にも合う行動があるので、毎ターン1回使ってマナが残らない。
                Assert.Empty(battle.Enemy.AvailableMana);
                Assert.Single(battle.Enemy.TurnRecord.Plays);
                sentryTurns++;
                battle.EndTurn(sentry.Strategy.ChoosePoolSaves(battle));

                // 衛兵の自ターンが終わったら、抽選1・プール0の値どおりに英雄の自ターンへ移っている。
                Assert.Empty(battle.Enemy.Pool);
                Assert.Equal(Side.Hero, battle.ActiveSide);
            }

            Assert.True(battle.IsOver, $"seed {seed} で決着しなかった");
            Assert.True(sentryTurns > 0, $"seed {seed} で衛兵の自ターンが来なかった");
            var loser = battle.Get(battle.Winner == Side.Hero ? Side.Enemy : Side.Hero);
            Assert.Equal(0, loser.Hp);
            winners.Add(battle.Winner!.Value);
        }

        // 英雄の手札と衛兵の値の差から、この単純な手順でも英雄が勝つ種がある。
        Assert.Contains(Side.Hero, winners);
    }

    [Fact]
    public void 同じ種の戦闘は同じ経過で決着する()
    {
        Assert.Equal(Run(7), Run(7));
    }

    /// <summary>種を固定して決着まで進め、経過（各自ターンに使ったものと支払いの色）と結果を文字列にする。</summary>
    private static string Run(ulong seed)
    {
        var sentry = EnemyCatalog.SootBladeSentry;
        var battle = new Battle(Hero(), sentry.Setup, new DeterministicRandom(seed));
        var log = new List<string>();
        for (var step = 0; step < MaxSteps && !battle.IsOver; step++)
        {
            if (battle.ActiveSide == Side.Hero)
            {
                HeroStep(battle);
            }
            else if (sentry.Strategy.ChooseNextPlay(battle) is { } request)
            {
                battle.Play(request);
            }
            else
            {
                battle.EndTurn(sentry.Strategy.ChoosePoolSaves(battle));
            }

            log.Add($"{battle.Hero.Hp}/{battle.Hero.Barrier}-{battle.Enemy.Hp}/{battle.Enemy.Barrier}");
        }

        return $"{battle.Winner}:{string.Join(",", log)}";
    }

    /// <summary>英雄の操作を1つ進める。使える最初のカードを色枠を先に満たす支払いで使い、なければ未使用の当ターン抽選分を前から保存して自ターンを終える。</summary>
    private static void HeroStep(Battle battle)
    {
        var hero = battle.Hero;
        foreach (var card in hero.Playables)
        {
            if (hero.IsUsed(card.Key))
            {
                continue;
            }

            var payment = FindPayment(hero.AvailableMana, card.Cost);
            if (payment is not null)
            {
                var request = new PlayRequest(card.Key, payment);
                Assert.True(battle.CanPlay(request));
                battle.Play(request);
                return;
            }
        }

        battle.EndTurn([.. hero.AvailableMana.Where(m => !m.IsCarried).Take(hero.MaxPoolSize).Select(m => m.Id)]);
    }

    private static ManaId[]? FindPayment(IReadOnlyList<Mana> available, IReadOnlyList<CostSlot> cost)
    {
        var remaining = available.ToList();
        var ids = new ManaId[cost.Count];
        foreach (var i in Enumerable.Range(0, cost.Count).OrderBy(i => cost[i] == CostSlot.Any))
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
