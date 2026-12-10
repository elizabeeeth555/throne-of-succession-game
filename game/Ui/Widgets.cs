using Godot;

namespace ThroneOfSuccession.Game.Ui;

/// <summary>画面の部品をコードで組み立てるための小さな補助。</summary>
internal static class Widgets
{
    public static Label Label(string text, int fontSize = 14, Color? color = null)
    {
        var label = new Label { Text = text, MouseFilter = Control.MouseFilterEnum.Ignore };
        label.AddThemeFontSizeOverride("font_size", fontSize);
        label.AddThemeColorOverride("font_color", color ?? Palette.Text);
        return label;
    }

    /// <summary>幅に合わせて折り返すラベル。</summary>
    public static Label WrappedLabel(string text, int fontSize = 14, Color? color = null)
    {
        var label = Label(text, fontSize, color);
        label.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        return label;
    }

    public static StyleBoxFlat Box(Color background, Color border, int borderWidth = 1, int radius = 5, int margin = 0)
    {
        var box = new StyleBoxFlat { BgColor = background, BorderColor = border };
        box.SetBorderWidthAll(borderWidth);
        box.SetCornerRadiusAll(radius);
        box.SetContentMarginAll(margin);
        return box;
    }

    /// <summary>背景と枠を持つ入れ物。</summary>
    public static PanelContainer Panel(StyleBox style)
    {
        var panel = new PanelContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        panel.AddThemeStyleboxOverride("panel", style);
        return panel;
    }

    public static Button Button(string text, bool primary = false, int fontSize = 15)
    {
        var button = new Button { Text = text, FocusMode = Control.FocusModeEnum.None };
        var normal = primary ? Box(Palette.PrimaryBg, Palette.DialogBorder) : Box(Palette.ButtonBg, Palette.ButtonBorder);
        var hover = (StyleBoxFlat)normal.Duplicate();
        hover.BorderColor = Palette.GoldLight;
        var disabled = (StyleBoxFlat)normal.Duplicate();
        disabled.BgColor = normal.BgColor with { A = 0.4f };
        disabled.BorderColor = normal.BorderColor with { A = 0.4f };
        button.AddThemeStyleboxOverride("normal", normal);
        button.AddThemeStyleboxOverride("hover", hover);
        button.AddThemeStyleboxOverride("pressed", hover);
        button.AddThemeStyleboxOverride("disabled", disabled);
        button.AddThemeColorOverride("font_color", primary ? Palette.PrimaryText : Palette.Text);
        button.AddThemeColorOverride("font_hover_color", primary ? Palette.PrimaryText : Palette.Text);
        button.AddThemeColorOverride("font_disabled_color", Palette.Muted with { A = 0.6f });
        button.AddThemeFontSizeOverride("font_size", fontSize);
        return button;
    }

    /// <summary>モックの座標（1366×768）に置く。</summary>
    public static T Place<T>(this T control, float x, float y, float width, float height)
        where T : Control
    {
        control.Position = new Vector2(x, y);
        control.Size = new Vector2(width, height);
        return control;
    }

    public static HBoxContainer Row(int separation = 5)
    {
        var row = new HBoxContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        row.AddThemeConstantOverride("separation", separation);
        return row;
    }

    public static VBoxContainer Column(int separation = 5)
    {
        var column = new VBoxContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        column.AddThemeConstantOverride("separation", separation);
        return column;
    }

    /// <summary>
    /// HPのバー。枠の幅は <paramref name="width"/> を最小とし、親が広げたらそれに従う。
    /// 塗りは枠に対する割合（アンカー）で置くので、枠が広がっても満タンなら端まで満ちる。
    /// </summary>
    public static Control Bar(int value, int max, Color fill, float width)
    {
        var background = new ColorRect { Color = Palette.BarBg, CustomMinimumSize = new Vector2(width, 8), MouseFilter = Control.MouseFilterEnum.Ignore };
        var ratio = max > 0 ? Math.Clamp((float)value / max, 0f, 1f) : 0f;
        background.AddChild(new ColorRect
        {
            Color = fill,
            AnchorRight = ratio,
            AnchorBottom = 1f,
            MouseFilter = Control.MouseFilterEnum.Ignore,
        });
        return background;
    }

    /// <summary>子をすべて取り除いて解放する。</summary>
    public static void ClearChildren(Node parent)
    {
        foreach (var child in parent.GetChildren())
        {
            parent.RemoveChild(child);
            child.QueueFree();
        }
    }
}
