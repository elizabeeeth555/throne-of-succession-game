using Godot;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;
using Side = ThroneOfSuccession.Core.Combat.Side;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>戦闘ログの一覧（M4-UI-001「戦闘ログ閲覧入口」）。開いた時点の記録を、古い順に出して最新の位置までスクロールする。</summary>
public partial class LogDialog : Modal
{
    /// <param name="log">戦闘ログ。</param>
    /// <param name="sideName">陣営の表示名。</param>
    /// <param name="onClose">閉じるを押したときに呼ぶ。</param>
    public static LogDialog Create(IReadOnlyList<BattleLogEntry> log, Func<Side, string> sideName, Action onClose)
    {
        var dialog = new LogDialog();
        dialog.Build(620);
        dialog.AddCenteredLabel("戦闘ログ", 20, new Color("#efe4cb"));

        var scroll = new ScrollContainer { CustomMinimumSize = new Vector2(580, 480), HorizontalScrollMode = ScrollContainer.ScrollMode.Disabled };
        var lines = Widgets.Column(3);
        lines.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        foreach (var entry in log)
        {
            var (text, heading) = LogText.Format(entry, sideName);
            lines.AddChild(heading
                ? Widgets.WrappedLabel(text, 13, Palette.Gold)
                : Widgets.WrappedLabel($"　{text}", 12, Palette.Text));
        }

        scroll.AddChild(lines);
        dialog.Content.AddChild(scroll);

        var close = Widgets.Button("閉じる");
        close.CustomMinimumSize = new Vector2(0, 40);
        close.Pressed += onClose;
        dialog.Content.AddChild(close);

        // 中身の大きさが決まるのは配置の後なので、最新の位置へのスクロールは1フレーム遅らせる。
        scroll.Ready += () => Callable.From(() => scroll.ScrollVertical = (int)scroll.GetVScrollBar().MaxValue).CallDeferred();
        return dialog;
    }
}
