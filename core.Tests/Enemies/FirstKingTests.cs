using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;
using ThroneOfSuccession.Core.Tests.Run;

namespace ThroneOfSuccession.Core.Tests.Enemies;

// 初代王（M4-ENEMY-003）：定義の値と、汎用ボスAIでの行動
public class FirstKingTests
{
    private const int MaxSteps = 2000;

    private static readonly EnemyDefinition King = EnemyCatalog.FirstKing;

    private static CardInstance Card(string id) =>
        King.Setup.Playables.Cast<CardInstance>().Single(c => c.Definition.Id == new CardId(id));

    [Fact]
    public void 初代王はHP48で袋は赤3青3黄3で抽選3とプール2()
    {
        var setup = King.Setup;

        Assert.Equal("first_king", King.Id.Value);
        Assert.Equal("初代王", King.Name);
        Assert.Equal(48, setup.Hp);
        Assert.Equal(3, setup.BagComposition.Count(c => c == ManaColor.Red));
        Assert.Equal(3, setup.BagComposition.Count(c => c == ManaColor.Blue));
        Assert.Equal(3, setup.BagComposition.Count(c => c == ManaColor.Yellow));
        Assert.Equal(9, setup.BagComposition.Count);
        Assert.Equal(3, setup.DrawCount);
        Assert.Equal(2, setup.MaxPoolSize);
    }

    [Fact]
    public void デッキは強化なしの斬撃と重撃と結界と基本防御と増幅の5枚()
    {
        var cards = King.Setup.Playables.Cast<CardInstance>().ToArray();

        Assert.Equal(["slash", "heavy_blow", "ward", "basic_defense", "amplify"], cards.Select(c => c.Definition.Id.Value));
        Assert.All(cards, c => Assert.False(c.IsUpgraded));
        Assert.Equal(cards.Length, cards.Select(c => c.Id).Distinct().Count());
    }

    [Fact]
    public void 特性は王の号令でバリア2を得て行動は汎用ボスAIで選ぶ()
    {
        var command = Assert.IsType<RoyalCommandTrait>(Assert.Single(King.Setup.Traits!));

        Assert.Equal(2, command.Barrier);
        Assert.IsType<BossStrategy>(King.Strategy);
    }

    /// <summary>王の自ターンの途中。王の使えるマナは当ターン抽選分の <paramref name="available"/>（抽選数はその個数に合わせる）。</summary>
    private static Battle KingTurn(ManaColor[] available, int heroHp = 40, int heroBarrier = 0) =>
        new BattleStateBuilder
        {
            ActiveSide = Side.Enemy,
            Hero = new() { Hp = heroHp, Barrier = heroBarrier },
            Enemy = new()
            {
                Hp = King.Setup.Hp,
                Hand = King.Setup.Playables,
                Traits = King.Setup.Traits!,
                Available = available,
                DrawCount = Math.Max(King.Setup.DrawCount, available.Length),
                MaxPoolSize = King.Setup.MaxPoolSize,
                BagComposition = King.Setup.BagComposition,
            },
        }.Build();

    /// <summary>王の選び方に従って自ターンを終える直前まで進め、使ったカードの種類IDを順に返す。</summary>
    private static List<string> RunKingTurn(Battle battle)
    {
        var played = new List<string>();
        while (!battle.IsOver && King.Strategy.ChooseNextPlay(battle) is { } request)
        {
            battle.Play(request);
            played.Add(((CardInstance)battle.Enemy.FindPlayable(request.Playable)!).Definition.Id.Value);
        }

        return played;
    }

    [Fact]
    public void 青と赤なら防御カードを先に使って号令のバリアも得る()
    {
        var battle = KingTurn([ManaColor.Blue, ManaColor.Red, ManaColor.Blue]);

        var played = RunKingTurn(battle);

        // 号令専用の手順は持たないが、仮の実行で号令のバリアが状態に表れるので、防御カードを斬撃より先に使う順が選ばれる。
        Assert.True(played.IndexOf("slash") > Math.Min(played.IndexOf("ward"), played.IndexOf("basic_defense")));
        Assert.Equal(40 - 5, battle.Hero.Hp);
        Assert.Equal(4 + 3 + 2, battle.Enemy.Barrier);
    }

    [Fact]
    public void 黄2と赤2なら増幅を先に使って重撃のダメージを上げる()
    {
        var battle = KingTurn([ManaColor.Red, ManaColor.Yellow, ManaColor.Red, ManaColor.Yellow]);

        var played = RunKingTurn(battle);

        Assert.Equal(["amplify", "heavy_blow"], played);
        // 11×1.5＝16.5→16。
        Assert.Equal(40 - 16, battle.Hero.Hp);
    }

    [Fact]
    public void 英雄を倒せるなら倒す手順を選ぶ()
    {
        var battle = KingTurn([ManaColor.Red, ManaColor.Blue, ManaColor.Red], heroHp: 11);

        RunKingTurn(battle);

        Assert.Equal(Side.Enemy, battle.Winner);
    }

    /// <summary>英雄の流派。</summary>
    public static TheoryData<CardStyle> Styles { get; } = new() { CardStyle.Power, CardStyle.Guard, CardStyle.Technique };

    /// <summary>
    /// 英雄（流派の初期構成）と王の戦闘を、種を固定して決着まで進める。英雄は <paramref name="heroStrategy"/> があればその選び方で、なければ単純な手順（使える最初のカード）で動く。
    /// 王の選択は毎回合法（不正なら戦闘の操作が例外）で、保存は保存資格とプール上限を守る。
    /// </summary>
    internal static (Battle Battle, List<PlayRecord> KingPlays) RunBattle(CombatantSetup hero, ulong seed, IEnemyStrategy? heroStrategy = null)
    {
        var battle = new Battle(hero, King.Setup, new DeterministicRandom(seed));
        var kingPlays = new List<PlayRecord>();
        for (var step = 0; step < MaxSteps && !battle.IsOver; step++)
        {
            if (battle.ActiveSide == Side.Hero)
            {
                if (heroStrategy is null)
                {
                    SootBladeSentryBattleTests.HeroStep(battle);
                }
                else if (heroStrategy.ChooseNextPlay(battle) is { } heroRequest)
                {
                    battle.Play(heroRequest);
                }
                else
                {
                    battle.EndTurn(heroStrategy.ChoosePoolSaves(battle));
                }

                continue;
            }

            if (King.Strategy.ChooseNextPlay(battle) is { } request)
            {
                battle.Play(request);
                kingPlays.Add(battle.Enemy.TurnRecord.Plays[^1]);
                continue;
            }

            var saves = King.Strategy.ChoosePoolSaves(battle);
            Assert.True(saves.Count <= King.Setup.MaxPoolSize);
            Assert.All(saves, id => Assert.False(battle.Enemy.AvailableMana.Single(m => m.Id == id).IsCarried));
            battle.EndTurn(saves);
        }

        return (battle, kingPlays);
    }

    [Theory]
    [MemberData(nameof(Styles))]
    public void 英雄との戦闘は決着まで進み王は号令と増幅を含む行動を取る(CardStyle style)
    {
        var kingPlays = new List<PlayRecord>();
        for (ulong seed = 1; seed <= 20; seed++)
        {
            var (battle, plays) = RunBattle(RunTestSupport.HeroSetup(style), seed);

            Assert.True(battle.IsOver, $"seed {seed} で決着しなかった");
            Assert.Equal(0, battle.Get(battle.Winner == Side.Hero ? Side.Enemy : Side.Hero).Hp);
            kingPlays.AddRange(plays);
        }

        Assert.Contains(kingPlays, p => p.Triggered.Count > 0);
        var used = kingPlays.Select(p => ((CardInstance)p.Used).Definition.Id.Value).ToHashSet();
        Assert.Superset(new HashSet<string> { "slash", "heavy_blow", "ward", "basic_defense", "amplify" }, used);
    }

    [Theory]
    [MemberData(nameof(Styles))]
    public void 英雄も汎用ボスAIで動かした対戦も決着まで進む(CardStyle style)
    {
        for (ulong seed = 1; seed <= 10; seed++)
        {
            var (battle, _) = RunBattle(RunTestSupport.HeroSetup(style), seed, new BossStrategy());

            Assert.True(battle.IsOver, $"seed {seed} で決着しなかった");
        }
    }

    [Fact]
    public void 同じ種の戦闘は同じ経過で決着する()
    {
        static string Trace(ulong seed)
        {
            var (battle, plays) = RunBattle(RunTestSupport.HeroSetup(CardStyle.Guard), seed);
            return $"{battle.Winner}:{battle.Hero.Hp}/{battle.Enemy.Hp}:" +
                string.Join(",", plays.Select(p => $"{p.Used.Key}[{string.Join("/", p.Paid.Select(m => m.Id))}]"));
        }

        Assert.Equal(Trace(7), Trace(7));
    }
}
