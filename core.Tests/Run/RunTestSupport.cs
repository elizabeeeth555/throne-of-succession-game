using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;

namespace ThroneOfSuccession.Core.Tests.Run;

/// <summary>
/// ランのテスト用の英雄・初期構成・敵の候補。初期デッキはゲームの中身の流派の初期手札（M4-RUN-001）から種類IDを取る。
/// 刻印と、ゲームの中身にまだ定義のない敵はテスト用のIDで代える（ランは種類IDを持つだけで、定義を引かない）。
/// </summary>
internal static class RunTestSupport
{
    public static readonly EnemyId Sentry = EnemyCatalog.SootBladeSentry.Id;
    public static readonly EnemyId Caster = new("test_caster");
    public static readonly EnemyId Warden = new("test_warden");
    public static readonly EnemyId Executioner = new("test_executioner");
    public static readonly EnemyId EliteA = new("test_elite_a");
    public static readonly EnemyId EliteB = new("test_elite_b");
    public static readonly EnemyId King = new("test_king");

    /// <summary>M4-ENEMY-001〜003の出現条件の形：序盤＝衛兵／呪術師、中盤＝全4種、終盤＝呪術師／守衛／処刑人、エリート2種。</summary>
    public static EncounterTable Encounters { get; } = new(
        firstEnemy: Sentry,
        early: [Sentry, Caster],
        middle: [Sentry, Caster, Warden, Executioner],
        late: [Caster, Warden, Executioner],
        elites: [EliteA, EliteB],
        king: King);

    public static Hero Hero(CardStyle style = CardStyle.Power) => new(style, "テストの英雄", "test_portrait");

    /// <summary>流派の初期手札の種類IDと、テスト用の初期刻印（同調＋流派の色）。</summary>
    public static StarterKit Kit(CardStyle style = CardStyle.Power) => new(
        [.. HeroLoadout.StarterHand(style).Select(card => card.Definition.Id)],
        new Inscription(new InscriptionConditionId("test_attunement"), StyleColor(style), new InscriptionEffectId("test_starter_effect")));

    public static RunState Start(ulong seed = 1, CardStyle style = CardStyle.Power) => RunState.Start(Hero(style), Kit(style), Encounters, seed);

    /// <summary>次のマスのうち、指定した枝（なければ最初の枝）へ入る。</summary>
    public static MapNode MoveNext(RunState run, int lane = 0)
    {
        var next = run.Map.NextOf(run.Current);
        var node = next.FirstOrDefault(n => n.Id.Lane == lane) ?? next[0];
        run.MoveTo(node.Id, Encounters);
        return node;
    }

    /// <summary>今のマスを終える：戦闘なら英雄のHPを <paramref name="hpLoss"/> 減らして勝ち、イベントならマップへ戻る。</summary>
    public static void Clear(RunState run, int hpLoss = 0)
    {
        if (run.Phase == RunPhase.Battle)
        {
            run.FinishBattle(run.Hp - hpLoss, enemyHp: 0);
        }
        else
        {
            run.FinishEvent();
        }
    }

    private static ManaColor StyleColor(CardStyle style) => style switch
    {
        CardStyle.Power => ManaColor.Red,
        CardStyle.Guard => ManaColor.Blue,
        _ => ManaColor.Yellow,
    };
}
