using Godot;

namespace ThroneOfSuccession.Game.Ui;

/// <summary>
/// 画面全体を覆う暗幕と、中央の縦型の枠。暗幕がクリックを受け止めるので、表示中は背景を操作できない（M4-UI-001「背景操作禁止」）。
/// </summary>
public partial class Modal : Control
{
    /// <summary>中身を入れる縦の並び。</summary>
    public VBoxContainer Content { get; private set; } = null!;

    public static Modal Create(float width)
    {
        var modal = new Modal();
        modal.Build(width);
        return modal;
    }

    /// <summary>暗幕と枠を組み立てる。派生した画面は、作った直後にこれを呼んでから中身を足す。</summary>
    protected void Build(float width)
    {
        MouseFilter = MouseFilterEnum.Stop;
        SetAnchorsPreset(LayoutPreset.FullRect);
        var scrim = new ColorRect { Color = Palette.Scrim, MouseFilter = MouseFilterEnum.Stop };
        scrim.SetAnchorsPreset(LayoutPreset.FullRect);
        AddChild(scrim);

        var center = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
        center.SetAnchorsPreset(LayoutPreset.FullRect);
        var frame = Widgets.Panel(Widgets.Box(Palette.DialogBg, Palette.DialogBorder, radius: 10, margin: 18));
        frame.CustomMinimumSize = new Vector2(width, 0);
        Content = Widgets.Column(10);
        frame.AddChild(Content);
        center.AddChild(frame);
        AddChild(center);
    }

    /// <summary>「キャンセル」と「確定」などの2つのボタンの行を足す。</summary>
    public (Button Cancel, Button Confirm) AddActions(string cancelText, string confirmText)
    {
        var row = Widgets.Row(12);
        var cancel = Widgets.Button(cancelText);
        var confirm = Widgets.Button(confirmText, primary: true);
        foreach (var button in new[] { cancel, confirm })
        {
            button.CustomMinimumSize = new Vector2(0, 40);
            button.SizeFlagsHorizontal = SizeFlags.ExpandFill;
            row.AddChild(button);
        }

        Content.AddChild(row);
        return (cancel, confirm);
    }

    /// <summary>中央寄せのラベルを足す。</summary>
    public Label AddCenteredLabel(string text, int fontSize, Color color)
    {
        var label = Widgets.WrappedLabel(text, fontSize, color);
        label.HorizontalAlignment = HorizontalAlignment.Center;
        Content.AddChild(label);
        return label;
    }
}
