using Godot;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Screens;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game;

/// <summary>
/// 起動時の画面。流派の選択と戦闘の画面を切り替え、戦闘ごとに乱数の種を作って渡す（乱数は core の外から渡す方針）。
/// </summary>
public partial class Main : Control
{
    private Control? _screen;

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

    private void ShowStyleSelect(CardStyle? initial) => Show(StyleSelectScreen.Create(initial, style => Defer(() => StartBattle(style))));

    private void StartBattle(CardStyle style) =>
        Show(BattleScreen.Create(
            style,
            NewSeed(),
            rematch: () => Defer(() => StartBattle(style)),
            changeStyle: () => Defer(() => ShowStyleSelect(style))));

    /// <summary>画面の切り替えは、押されたボタンの処理が終わってから行う（押されたボタンを含む画面を、その処理中に解放しない）。</summary>
    private static void Defer(Action action) => Callable.From(action).CallDeferred();

    /// <summary>戦闘ごとに変える乱数の種。種は画面に出すので、同じ種で経過を再現できる。</summary>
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
