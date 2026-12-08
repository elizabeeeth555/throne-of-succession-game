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
/// 起動時の画面。流派の選択・マップ・戦闘の画面を切り替える。ランの状態を1つ持ち、操作をランへ伝えてから、ランの段階に合う画面を出す。
/// ランの乱数の種はここで作って渡し（乱数は core の外から渡す方針）、戦闘の種はマスに入った時点でランが確定したものを使う。
/// </summary>
public partial class Main : Control
{
    private Control? _screen;
    private RunState? _run;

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
        ShowMap();
    }

    private void ShowMap() =>
        Show(MapScreen.Create(
            Run,
            enter: id => Defer(() => Enter(id)),
            startBattle: () => Defer(StartBattle),
            passEvent: () => Defer(PassEvent),
            leave: () => Defer(LeaveRun)));

    private void Enter(MapNodeId id)
    {
        Run.MoveTo(id, EnemyRoster.Encounters);
        ShowMap();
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

    /// <summary>決着した戦闘をランへ反映してマップへ戻る（ランが終わったら、マップの上にランの終わりを出す）。</summary>
    private void FinishBattle(Battle battle)
    {
        Run.FinishBattle(battle);
        ShowMap();
    }

    private void PassEvent()
    {
        Run.FinishEvent();
        ShowMap();
    }

    private void Retire()
    {
        Run.Retire();
        ShowMap();
    }

    private void LeaveRun()
    {
        var style = Run.Hero.Style;
        _run = null;
        ShowStyleSelect(style);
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
