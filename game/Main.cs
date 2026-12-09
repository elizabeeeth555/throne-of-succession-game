using System.Diagnostics;
using Godot;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Content.Run;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using ThroneOfSuccession.Game.Screens;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game;

/// <summary>
/// 起動時の画面。流派の選択・マップ・戦闘・結果の画面を切り替える。ランの状態を1つ持ち、操作をランへ伝えてから、ランの段階に合う画面を出す。
/// ランの乱数の種はここで作って渡し（乱数は core の外から渡す方針）、戦闘の種はマスに入った時点でランが確定したものを使う。
/// <para>
/// プレイ時間（M4-RUN-003）は、ランの開始（流派の選択の確定）から結果画面を出すまでの実時間を、画面（マップ・戦闘）を区別せずに数える。
/// ランへの操作を伝える直前と保存の直前に、前回から経った時間をランへ加える（<see cref="RunState.AddPlayTime"/>）ので、ランを終える操作の直前までが含まれる。
/// 中断してから再開するまで（流派の選択に戻っている間）は数えない。
/// </para>
/// <para>
/// 自動保存（M4-RUN-004）：ランの段階が変わって画面を出し直すたびに、core の決まり（<see cref="RunSave.ActionFor"/>）に従って保存データを上書き・維持・削除する。
/// 中断はランを手放して流派の選択へ戻るだけで、再開は最後の保存地点から行う。
/// </para>
/// </summary>
public partial class Main : Control
{
    private Control? _screen;
    private RunState? _run;

    /// <summary>前回ランへプレイ時間を加えてからの経過時間。</summary>
    private readonly Stopwatch _playClock = new();

    private RunState Run => _run ?? throw new InvalidOperationException("ランが始まっていません。");

    public override void _Ready()
    {
        // 日本語を確実に出すため、OSの日本語フォントを既定にする（見つからなければGodotの既定フォントのフォールバックに任せる）。
        var font = new SystemFont { FontNames = ["Yu Gothic UI", "Meiryo", "Noto Sans CJK JP", "Hiragino Sans"] };
        Theme = new Theme { DefaultFont = font, DefaultFontSize = 14 };

        var background = new ColorRect { Color = Palette.Background, MouseFilter = MouseFilterEnum.Ignore };
        background.SetAnchorsPreset(LayoutPreset.FullRect);
        AddChild(background);
        ShowStyleSelect(null);
    }

    private void ShowStyleSelect(CardStyle? initial) =>
        Show(StyleSelectScreen.Create(initial, style => Defer(() => StartRun(style)), LoadContinueOption()));

    /// <summary>
    /// 保存データを読み、「続きから」の表示を作る。保存データがなければ null。読めない・壊れている・版が違う保存データは、理由を出して押せない「続きから」にする
    /// （新しいランに置き換えたり、例外で止めたりしない。保存データは新しいランを始めたときに上書きされる）。
    /// </summary>
    private StyleSelectScreen.ContinueOption? LoadContinueOption()
    {
        string? text;
        try
        {
            text = RunSaveFile.Read();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            GD.PushError($"保存データを読み込めません：{ex.Message}");
            return new("保存データを読み込めないため、続きから再開できません", null);
        }

        if (text is null)
        {
            return null;
        }

        var result = RunSave.Read(text, SaveContent.Current);
        if (result.Run is { } run)
        {
            return new(Summary(run), () => Defer(() => ResumeRun(run)));
        }

        GD.PushWarning($"保存データから再開できません（{result.Status}）：{result.Problem}");
        return new(
            result.Status == RunSaveStatus.VersionMismatch
                ? "保存データの版が違うため、続きから再開できません"
                : "保存データが壊れているため、続きから再開できません",
            null);
    }

    /// <summary>「続きから」の下に出す、中断したランの概要。</summary>
    private static string Summary(RunState run)
    {
        var progress = run.Current switch
        {
            null => "出発前",
            { Row: > RunMap.LastRow } current => GameText.Row(current.Row),
            { } current => $"{GameText.Row(current.Row)} / {RunMap.LastRow}",
        };
        return $"中断したラン：英雄（{GameText.Style(run.Hero.Style)}）　進行 {progress}　HP {run.Hp} / {RunState.MaxHp}";
    }

    /// <summary>選んだ流派の初期構成でランを始め、マップを出す（M4-RUN-001。選択確定後は追加確認なしでマップへ）。</summary>
    private void StartRun(CardStyle style)
    {
        _run = RunState.Start(HeroLoadout.CreateHero(style), HeroLoadout.Kit(style), EnemyRoster.Encounters, NewSeed());
        _playClock.Restart();
        ShowRun();
    }

    /// <summary>保存地点から再開する（M4-RUN-004）。戻したランの段階に合う画面をそのまま出す（戦闘開始前なら戦闘を始める案内から）。</summary>
    private void ResumeRun(RunState run)
    {
        _run = run;
        _playClock.Restart();
        ShowRun();
    }

    /// <summary>
    /// ランの段階に合う画面を出す：終わっていれば結果画面、それ以外はマップ（戦闘のマスでは戦闘を始める案内が重なる）。
    /// 出す前に保存データを今の段階に合わせる。
    /// </summary>
    private void ShowRun()
    {
        UpdateSave();
        if (Run.Phase == RunPhase.Ended)
        {
            ShowResult();
            return;
        }

        Show(MapScreen.Create(
            Run,
            enter: id => Defer(() => Enter(id)),
            startBattle: () => Defer(StartBattle),
            passEvent: () => Defer(PassEvent),
            proceedToKing: () => Defer(ProceedToKing),
            suspend: () => Defer(Suspend),
            retire: () => Defer(Retire)));
    }

    /// <summary>
    /// 保存データを今の段階に合わせる（保存地点なら上書き、イベント中は維持、ランが終わったら削除）。保存の直前に、まだ加えていないプレイ時間を加える。
    /// 書き込めなくてもゲームは続ける（前の保存データは原子的な書き込みで壊れずに残る）。
    /// </summary>
    private void UpdateSave()
    {
        CountPlayTime();
        try
        {
            switch (RunSave.ActionFor(Run))
            {
                case RunSaveAction.Write:
                    RunSaveFile.Write(RunSave.Write(Run));
                    break;
                case RunSaveAction.Delete:
                    RunSaveFile.Delete();
                    break;
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            GD.PushError($"保存データを更新できません：{ex.Message}");
        }
    }

    /// <summary>中断してタイトルへ（M4-RUN-004）。ランを手放し、プレイ時間の計測を止める。再開は最後の保存地点から。</summary>
    private void Suspend()
    {
        _playClock.Reset();
        _run = null;
        ShowStyleSelect(null);
    }

    private void Enter(MapNodeId id)
    {
        CountPlayTime();
        Run.MoveTo(id, EnemyRoster.Encounters);
        ShowRun();
    }

    /// <summary>王門の支度場を終え、その次の王戦のマスへ入る（M4-MAP-001。支度場の次は王戦のマスだけ）。</summary>
    private void ProceedToKing()
    {
        CountPlayTime();
        Run.FinishEvent();
        Run.MoveTo(Run.Choices.Single(n => n.Kind == MapNodeKind.KingBattle).Id, EnemyRoster.Encounters);
        ShowRun();
    }

    /// <summary>今のマスの戦闘を、ランの今のHP・デッキ・恒久袋と、マスに入った時点で確定した敵と種で始める（M4-RUN-002）。</summary>
    private void StartBattle()
    {
        var encounter = Run.CurrentEncounter!;
        var (enemy, _) = EnemyCatalog.ForBattle(encounter.Enemy!.Value);
        Show(BattleScreen.Create(
            Run.CreateHeroSetup(CardCatalog.Get),
            RunState.MaxHp,
            Run.Hero.Style,
            enemy,
            encounter.Seed,
            finished: battle => Defer(() => FinishBattle(battle)),
            abandon: () => Defer(Retire),
            suspend: () => Defer(Suspend)));
    }

    /// <summary>決着した戦闘をランへ反映し、マップへ戻る（王戦の決着や英雄の敗北でランが終わったら結果画面を出す）。</summary>
    private void FinishBattle(Battle battle)
    {
        CountPlayTime();
        Run.FinishBattle(battle);
        ShowRun();
    }

    private void PassEvent()
    {
        CountPlayTime();
        Run.FinishEvent();
        ShowRun();
    }

    private void Retire()
    {
        CountPlayTime();
        Run.Retire();
        ShowRun();
    }

    /// <summary>
    /// 結果画面を出す（M4-RUN-003）。タイトルの画面はまだないので、「タイトルへ戻る」は流派を選んでいない流派の選択へ、
    /// 「新しいランを始める」は直前の流派を選んだ流派の選択（英雄選択）へ、どちらも追加確認なしで遷移する。
    /// </summary>
    private void ShowResult()
    {
        _playClock.Reset();
        var style = Run.Hero.Style;
        Show(ResultScreen.Create(
            Run,
            toTitle: () => Defer(() => LeaveRun(null)),
            newRun: () => Defer(() => LeaveRun(style))));
    }

    private void LeaveRun(CardStyle? initial)
    {
        _run = null;
        ShowStyleSelect(initial);
    }

    /// <summary>前回加えてから経った時間をランのプレイ時間へ加える。ランへの操作を伝える直前に呼ぶ。</summary>
    private void CountPlayTime()
    {
        if (Run.Phase != RunPhase.Ended)
        {
            Run.AddPlayTime(_playClock.Elapsed);
        }

        _playClock.Restart();
    }

    /// <summary>画面の切り替えは、押されたボタンの処理が終わってから行う（押されたボタンを含む画面を、その処理中に解放しない）。</summary>
    private static void Defer(Action action) => Callable.From(action).CallDeferred();

    /// <summary>ランごとに変える乱数の種。</summary>
    private static ulong NewSeed() => (ulong)System.Random.Shared.NextInt64(1, long.MaxValue);

    private void Show(Control screen)
    {
        if (_screen is not null)
        {
            RemoveChild(_screen);
            _screen.QueueFree();
        }

        _screen = screen;
        AddChild(screen);
    }
}
