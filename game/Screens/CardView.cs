using Godot;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Media;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>手札のカード1枚：名前・コスト・種類・絵・効果、使用済みか、使えるか。押せるのは使えるときだけ。</summary>
public partial class CardView : Button
{
    /// <param name="card">表示するカード。</param>
    /// <param name="isUsed">この自ターンに使用済みか。</param>
    /// <param name="isPlayable">今使えるか（合法な支払いがあり、入力を受け付けている）。</param>
    public static CardView Create(CardInstance card, bool isUsed, bool isPlayable)
    {
        var view = new CardView { FocusMode = FocusModeEnum.None, Disabled = !isPlayable };
        var frame = Palette.Frame(card.Kind);
        var normal = Widgets.Box(new Color("#1f2a38"), frame, 1, 5);
        var hover = Widgets.Box(new Color("#263140"), Palette.GoldLight, 2, 5);
        view.AddThemeStyleboxOverride("normal", normal);
        view.AddThemeStyleboxOverride("hover", hover);
        view.AddThemeStyleboxOverride("pressed", hover);
        view.AddThemeStyleboxOverride("disabled", normal);
        // 使用済み・使えないカードは薄くする（モックの used・unavailable）。
        if (!isPlayable)
        {
            view.Modulate = new Color(1, 1, 1, 0.45f);
        }

        var column = Widgets.Column(5);
        column.SetAnchorsPreset(LayoutPreset.FullRect);
        column.OffsetLeft = 8;
        column.OffsetTop = 7;
        column.OffsetRight = -8;
        column.OffsetBottom = -7;

        var name = Widgets.Label(card.Name, 14);
        name.ClipText = true;
        column.AddChild(name);

        var cost = Widgets.Row(4);
        foreach (var slot in card.Cost)
        {
            cost.AddChild(ManaOrb.ForSlot(slot, 16));
        }

        cost.AddChild(Widgets.Label(GameText.Kind(card.Kind), 11, Palette.Muted));
        column.AddChild(cost);

        var art = ArtView.Create(AssetIds.CardArt(card.Definition.Id), "カード絵");
        art.SizeFlagsVertical = SizeFlags.ExpandFill;
        column.AddChild(art);

        var effect = Widgets.WrappedLabel(PlayableText.Describe(card), 11);
        effect.CustomMinimumSize = new Vector2(0, 30);
        column.AddChild(effect);

        if (isUsed)
        {
            column.AddChild(Widgets.Label("使用済み", 11, Palette.Muted));
        }

        view.AddChild(column);
        return view;
    }
}
