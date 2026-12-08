using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;

namespace ThroneOfSuccession.Core.Tests.Run;

/// <summary>
/// ランのテスト用の英雄・初期構成・敵の候補。初期構成（初期デッキ・初期刻印）と敵の候補表はゲームの中身の定義（M4-RUN-001・M4-ENEMY-001〜003）を使う。
/// </summary>
internal static class RunTestSupport
{
    public static readonly EnemyId Sentry = EnemyRoster.SootBladeSentry;
    public static readonly EnemyId Caster = EnemyRoster.FadedHexer;
    public static readonly EnemyId Warden = EnemyRoster.AshWallWarden;
    public static readonly EnemyId Executioner = EnemyRoster.RustExecutioner;
    public static readonly EnemyId EliteA = EnemyRoster.BlackGlassGuard;
    public static readonly EnemyId EliteB = EnemyRoster.AshBellPriest;
    public static readonly EnemyId King = EnemyRoster.FirstKing;

    public static EncounterTable Encounters => EnemyRoster.Encounters;

    public static Hero Hero(CardStyle style = CardStyle.Power) => new(style, "テストの英雄", "test_portrait");

    public static StarterKit Kit(CardStyle style = CardStyle.Power) => HeroLoadout.Kit(style);

    public static RunState Start(ulong seed = 1, CardStyle style = CardStyle.Power) => RunState.Start(Hero(style), Kit(style), Encounters, seed);

    /// <summary>流派の初期構成でランを始めて01の戦闘に入ったときの、英雄の戦闘の条件（HP40・袋は赤3青3黄3・抽選3・プール2）。</summary>
    public static CombatantSetup HeroSetup(CardStyle style)
    {
        var run = Start(style: style);
        MoveNext(run);
        return run.CreateHeroSetup(CardCatalog.Get);
    }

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
}
