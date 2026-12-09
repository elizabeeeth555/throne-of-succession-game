using System.Diagnostics;
using Godot;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using ThroneOfSuccession.Game.Screens;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game;

/// <summary>
/// 起動時の画面。流派の選択・マップ・戦闘・結果の画面を切り替える。ランの状態を1つ持ち、操作をランへ伝えてから、ランの段階に合う画面を出す。
/// ランの乱数の種はここで作って渡し（乱数は core の外から渡す方針）、戦闘の種はマスに入った時点でランが確定したものを使う。
/// <para>
/// プレイ時間（M4-RUN-003）は、ランの開始（流派の選択の確定）から結果画面を出すまでの実時間を、画面（マップ・戦闘）を区別せずに数える。
/// ランへの操作を伝える直前に、前回から経った時間をランへ加える（<see cref="RunState.AddPlayTime"/>）ので、ランを終える操作の直前までが含まれる。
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

    private void ShowStyleSelect(CardStyle? initial) => Show(StyleSelectScreen.Create(initial, style => Defer(() => StartRun(style))));

    /// <summary>選んだ流派の初期構成でランを始め、マップを出す（M4-RUN-001。選択確定後は追加確認なしでマップへ）。</summary>
    private void StartRun(CardStyle style)
    {
        _run = RunState.Start(HeroLoadout.CreateHero(style), HeroLoadout.Kit(style), EnemyRoster.Encounters, NewSeed());
        _playClock.Restart();
        ShowRun();
    }

    /// <summary>ランの段階に合う画面を出す：終わっていれば結果画面、それ以外はマップ（戦闘のマスでは戦闘を始める案内が重なる）。</summary>
    private void ShowRun()
    {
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
            proceedToKing: () => Defer(ProceedToKing)));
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
            abandon: () => Defer(Retire)));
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
