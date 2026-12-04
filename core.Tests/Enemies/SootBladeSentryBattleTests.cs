using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Enemies;

// 英雄と煤刃の衛兵の1戦闘を、乱数の種を固定して決着まで通しで動かす確認。英雄は3流派それぞれの初期デッキで戦う。
public class SootBladeSentryBattleTests
{
    private const int MaxSteps = 500;

    /// <summary>流派ごとに初期デッキに加えるカード（M4-RUN-001：力は強撃、護は受け流し、技は分岐術）。</summary>
    public static TheoryData<string> Styles { get; } = new() { "power_strike", "parry", "branch_art" };

    /// <summary>
    /// 英雄の条件：HP40・袋は赤3青3黄3・抽選3・プール2（M4-RUN-001・M4-BAT-002）。
    /// 手札は初期デッキ：基本攻撃2枚・基本防御1枚・基本補助1枚＋流派のカード1枚（M4-RUN-001）。
    /// </summary>
    private static CombatantSetup Hero(string styleCardId) =>
        new(
            40,
            [
                new CardInstance(new(1), CardCatalog.BasicAttack, isUpgraded: false),
                new CardInstance(new(2), CardCatalog.BasicAttack, isUpgraded: false),
                new CardInstance(new(3), CardCatalog.BasicDefense, isUpgraded: false),
                new CardInstance(new(4), CardCatalog.BasicSupport, isUpgraded: false),
                new CardInstance(new(5), CardCatalog.Get(new CardId(styleCardId)), isUpgraded: false),
            ],
            [
                ManaColor.Red, ManaColor.Red, ManaColor.Red,
                ManaColor.Blue, ManaColor.Blue, ManaColor.Blue,
                ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow,
            ],
            DrawCount: 3,
            MaxPoolSize: 2);

    [Theory]
    [MemberData(nameof(Styles))]
    public void 乱数の種を固定した英雄と衛兵の戦闘は決着まで進み衛兵は毎ターン合法な行動を使う(string styleCardId)
    {
        var sentry = EnemyCatalog.SootBladeSentry;
        var winners = new HashSet<Side>();
        var heroPlayed = new HashSet<CardId>();
        for (ulong seed = 1; seed <= 20; seed++)
        {
            var battle = new Battle(Hero(styleCardId), sentry.Setup, new DeterministicRandom(seed));
            var sentryTurns = 0;

            for (var step = 0; step < MaxSteps && !battle.IsOver; step++)
            {
                if (battle.ActiveSide == Side.Hero)
                {
                    HeroStep(battle);
                    heroPlayed.UnionWith(battle.Hero.TurnRecord.Plays.Select(p => ((CardInstance)p.Used).Definition.Id));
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

        // 基本補助と流派のカードも実際に使われている（使えないまま決着した確認にならないように）。
        Assert.Contains(new CardId("basic_support"), heroPlayed);
        Assert.Contains(new CardId(styleCardId), heroPlayed);
    }

    [Theory]
    [MemberData(nameof(Styles))]
    public void 同じ種の戦闘は同じ経過で決着する(string styleCardId)
    {
        var first = Run(styleCardId, 7);

        // 決着していれば、結果の先頭に勝者が入る。
        Assert.Matches($"^({nameof(Side.Hero)}|{nameof(Side.Enemy)}):", first);
        Assert.Equal(first, Run(styleCardId, 7));
    }

    /// <summary>種を固定して決着まで進め、経過（各操作の後の両陣営のHP・バリア）と結果を文字列にする。</summary>
    private static string Run(string styleCardId, ulong seed)
    {
        var sentry = EnemyCatalog.SootBladeSentry;
        var battle = new Battle(Hero(styleCardId), sentry.Setup, new DeterministicRandom(seed));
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

    /// <summary>
    /// 英雄の操作を1つ進める。使える最初のカードを色枠を先に満たす支払いで使い、なければ未使用の当ターン抽選分を前から保存して自ターンを終える。
    /// 基本補助のように、同名の待機効果が残っていて使えないカードは飛ばす（M4-BAT-004）。
    /// </summary>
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
            if (payment is not null && battle.CanPlay(new PlayRequest(card.Key, payment)))
            {
                battle.Play(new PlayRequest(card.Key, payment));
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
