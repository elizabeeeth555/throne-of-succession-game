using Godot;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Media;

/// <summary>立ち絵・カード絵の枠。素材があれば画像、なければ色の四角とラベルの仮表示。</summary>
public partial class ArtView : Control
{
    public ArtView()
    {
        MouseFilter = MouseFilterEnum.Ignore;
        ClipContents = true;
    }

    /// <param name="assetId">素材のID（<see cref="AssetIds"/>）。</param>
    /// <param name="placeholderText">素材がないときに出す文字。</param>
    public static ArtView Create(string assetId, string placeholderText)
    {
        if (AssetLibrary.Texture(assetId) is { } texture)
        {
            var view = new ArtView();
            var image = new TextureRect
            {
                Texture = texture,
                ExpandMode = TextureRect.ExpandModeEnum.IgnoreSize,
                StretchMode = TextureRect.StretchModeEnum.KeepAspectCovered,
                MouseFilter = MouseFilterEnum.Ignore,
            };
            image.SetAnchorsPreset(LayoutPreset.FullRect);
            view.AddChild(image);
            return view;
        }

        return Placeholder(placeholderText);
    }

    /// <summary>素材を持たない枠の仮表示（色の四角とラベル）。</summary>
    public static ArtView Placeholder(string text)
    {
        var view = new ArtView();
        var placeholder = Widgets.Panel(Widgets.Box(Palette.Placeholder, new Color("#65718080"), radius: 4));
        placeholder.SetAnchorsPreset(LayoutPreset.FullRect);
        var label = Widgets.WrappedLabel(text, 11, new Color("#8f9ba9"));
        label.HorizontalAlignment = HorizontalAlignment.Center;
        label.VerticalAlignment = VerticalAlignment.Center;
        placeholder.AddChild(label);
        view.AddChild(placeholder);
        return view;
    }
}
