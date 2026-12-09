using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;

namespace ThroneOfSuccession.Core.Tests.Text;

// カード・固有行動・待機効果の表示用の短い文。文は効果のパラメータから作るので、数値を直せば表示もそろう。
public class PlayableTextTests
{
    // 期待値はSPECの表（M4-CARD-001・M4-ENEMY-001）の数値から独立に書く。
    public static TheoryData<string, bool, string> CardEffects { get; } = new()
    {
        { "basic_attack", false, "4ダメージ" },
        { "basic_attack", true, "6ダメージ" },
        { "basic_defense", false, "バリア3" },
        { "basic_defense", true, "バリア5" },
        { "basic_support", false, "次のカードのダメージ・バリア+2" },
        { "basic_support", true, "次のカードのダメージ・バリア+3" },
        { "slash", false, "5ダメージ" },
        { "heavy_blow", false, "11ダメージ" },
        { "ward", false, "バリア4" },
        { "power_strike", false, "9ダメージ" },
        { "power_strike", true, "12ダメージ" },
        { "parry", false, "バリア3。次の敵ターンに直接攻撃を吸収したら、次の自ターンに1個追加で引く" },
        { "parry", true, "バリア5。次の敵ターンに直接攻撃を吸収したら、次の自ターンに1個追加で引く" },
        { "branch_art", false, "任意枠が赤：8ダメージ／青：バリア7／黄：4ダメージ＋バリア3＋1個引く" },
        { "branch_art", true, "任意枠が赤：11ダメージ／青：バリア10／黄：6ダメージ＋バリア4＋1個引く" },
        { "amplify", false, "次のダメージを1.5倍（切り捨て）。次の自ターン終了まで" },
        { "amplify", true, "次のダメージを1.8倍（切り捨て）。次の自ターン終了まで" },
    };

    [Theory]
    [MemberData(nameof(CardEffects))]
    public void カードの効果の文は効果の数値から作る(string id, bool upgraded, string expected)
    {
        var card = new CardInstance(new(1), CardCatalog.Get(new CardId(id)), upgraded);

        Assert.Equal(expected, PlayableText.Describe(card));
    }

    [Fact]
    public void カタログのすべてのカードに効果の文がある()
    {
        Assert.All(CardCatalog.All, d => Assert.NotEmpty(PlayableText.Describe(new CardInstance(new(1), d, isUpgraded: false))));
    }

    [Theory]
    [InlineData(false, "基本攻撃")]
    [InlineData(true, "基本攻撃＋")]
    public void カードの名前はカードの表示名(bool upgraded, string expected)
    {
        Assert.Equal(expected, PlayableText.Name(new CardInstance(new(1), CardCatalog.BasicAttack, upgraded)));
    }

    [Theory]
    [InlineData("soot_blade_sentry.strike", "赤1：6ダメージ")]
    [InlineData("soot_blade_sentry.guard", "青1：バリア3")]
    public void 固有行動は名前がないのでコストと効果の文を名前にする(string id, string expected)
    {
        var action = EnemyCatalog.SootBladeSentry.Setup.Playables.OfType<EnemyAction>().Single(a => a.Id == new EnemyActionId(id));

        Assert.Equal(expected, PlayableText.Name(action));
    }

    [Fact]
    public void ダメージとバリアの両方を持つ効果は両方を書く()
    {
        var action = new EnemyAction(new EnemyActionId("test_enemy.both"), CardKind.Attack, [CostSlot.Red, CostSlot.Blue], new FixedEffect((6, 6), (2, 2)));

        Assert.Equal("6ダメージ＋バリア2", PlayableText.Describe(action));
    }

    [Theory]
    [InlineData(new[] { CostSlot.Red }, "赤1")]
    [InlineData(new[] { CostSlot.Red, CostSlot.Red }, "赤2")]
    [InlineData(new[] { CostSlot.Red, CostSlot.Any }, "赤＋任意")]
    [InlineData(new[] { CostSlot.Yellow, CostSlot.Any }, "黄＋任意")]
    [InlineData(new[] { CostSlot.Yellow, CostSlot.Blue }, "黄＋青")]
    [InlineData(new CostSlot[0], "なし")]
    public void コストの文は印字の順(CostSlot[] cost, string expected)
    {
        Assert.Equal(expected, PlayableText.Cost(cost));
    }

    [Fact]
    public void 文を作れない効果は例外()
    {
        var card = new CardInstance(new(1), new CardDefinition(new("test_unknown"), "テスト", CardKind.Attack, CardStyle.Common, [CostSlot.Red], new DamageAndBarrierEffect(1, 0)), isUpgraded: false);

        Assert.Throws<NotSupportedException>(() => PlayableText.Describe(card));
    }

    [Fact]
    public void 待機効果の短い名前()
    {
        Assert.Equal("基本補助", PendingEffectText.Describe(new BasicSupportPending(2)));
        Assert.Equal("増幅", PendingEffectText.Describe(new AmplifyPending(150)));
        Assert.Equal("受け流しの監視", PendingEffectText.Describe(new ParryWatchPending()));
        Assert.Equal("受け流しの追加抽選", PendingEffectText.Describe(new ParryExtraDrawPending()));
        Assert.Throws<NotSupportedException>(() => PendingEffectText.Describe(new TestPending("test_pending")));
    }

    [Fact]
    public void 王の号令の名前と効果の文と状態の文()
    {
        var command = new RoyalCommandTrait(barrier: 2);
        var battle = new BattleStateBuilder
        {
            ActiveSide = Side.Enemy,
            Enemy = new() { Traits = [command], Available = [ManaColor.Blue] },
        }.Build();

        Assert.Equal("王の号令", TraitText.Name(command));
        Assert.Equal("防御カードの後、最初の攻撃カードでバリア2（1ターン1回）", TraitText.Describe(command));
        Assert.Equal("防御カード待ち", TraitText.State(command, battle.Enemy));

        battle.Play(new(TestCards.Blue1Barrier6.Id, CombatTestSupport.Ids(battle, ManaColor.Blue)));
        Assert.Equal("次の攻撃カードで発動", TraitText.State(command, battle.Enemy));
    }

    [Fact]
    public void 文を作れない特性は例外()
    {
        var unknown = new UnknownTrait();

        Assert.Throws<NotSupportedException>(() => TraitText.Name(unknown));
        Assert.Throws<NotSupportedException>(() => TraitText.Describe(unknown));
        Assert.Null(TraitText.State(unknown, CombatTestSupport.Create().Hero));
    }

    private sealed class UnknownTrait : ICombatantTrait
    {
        public void OnAfterPlay(Usage usage, TraitContext context)
        {
        }
    }
}
