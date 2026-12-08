using Godot;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// 流派の選択（力・護・技）。同じ候補を再クリックで解除、別の候補で選択変更、未選択では開始できない（M4-RUN-001 の選択の振る舞い）。
/// 英雄の名前・容姿の生成は扱わない。
/// </summary>
public partial class StyleSelectScreen : Control
{
    private static readonly CardStyle[] Styles = [CardStyle.Power, CardStyle.Guard, CardStyle.Technique];

    private readonly Dictionary<CardStyle, Button> _candidates = [];
    private Button _start = null!;
    private CardStyle? _selected;
    private Action<CardStyle> _onStart = _ => { };

    /// <param name="initial">最初から選んでおく流派（ランを終えて戻ったときは直前の流派）。</param>
    /// <param name="onStart">開始を押したときに、選んだ流派で呼ぶ。</param>
    public static StyleSelectScreen Create(CardStyle? initial, Action<CardStyle> onStart)
    {
        var screen = new StyleSelectScreen { _selected = initial, _onStart = onStart };
        screen.SetAnchorsPreset(LayoutPreset.FullRect);
        screen.Build();
        return screen;
    }

    private void Build()
    {
        var title = Widgets.Label("流派を選ぶ", 28, Palette.Gold).Place(0, 90, 1366, 40);
        title.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(title);
        var note = Widgets.Label("同じ候補をもう一度押すと選択を解除します", 13, Palette.Muted).Place(0, 136, 1366, 20);
        note.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(note);

        for (var i = 0; i < Styles.Length; i++)
        {
            var style = Styles[i];
            var candidate = CreateCandidate(style).Place(263 + i * 290, 190, 260, 340);
            candidate.Pressed += () => Toggle(style);
            _candidates[style] = candidate;
            AddChild(candidate);
        }

        _start = Widgets.Button("この流派で始める →", primary: true, fontSize: 17).Place(583, 580, 200, 50);
        _start.Pressed += () =>
        {
            if (_selected is { } style)
            {
                // 二重に押されても開始は1回だけにする。
                _start.Disabled = true;
                _onStart(style);
            }
        };
        AddChild(_start);
        UpdateSelection();
    }

    private static Button CreateCandidate(CardStyle style)
    {
        var button = new Button { FocusMode = FocusModeEnum.None };
        var column = Widgets.Column(8);
        column.SetAnchorsPreset(LayoutPreset.FullRect);
        column.OffsetLeft = 20;
        column.OffsetTop = 20;
        column.OffsetRight = -20;
        column.OffsetBottom = -20;
        column.AddChild(Widgets.Label($"英雄（{GameText.Style(style)}）", 22, Palette.Gold));
        column.AddChild(Widgets.Label("HP 40　袋 赤3・青3・黄3", 13, Palette.Muted));
        column.AddChild(Widgets.Label("初期デッキ", 13, Palette.Muted));
        foreach (var card in HeroLoadout.Kit(style).Deck.Select(CardCatalog.Get))
        {
            var label = Widgets.Label($"・{card.Name}", 15);
            if (card.Style == style)
            {
                label.AddThemeColorOverride("font_color", Palette.GoldLight);
            }

            column.AddChild(label);
        }

        button.AddChild(column);
        return button;
    }

    private void Toggle(CardStyle style)
    {
        _selected = _selected == style ? null : style;
        UpdateSelection();
    }

    private void UpdateSelection()
    {
        foreach (var (style, button) in _candidates)
        {
            var selected = _selected == style;
            var box = Widgets.Box(selected ? new Color("#2b3546") : Palette.PanelBg, selected ? Palette.GoldLight : Palette.PanelBorder, selected ? 3 : 1, 8);
            var hover = (StyleBoxFlat)box.Duplicate();
            hover.BorderColor = Palette.GoldLight;
            button.AddThemeStyleboxOverride("normal", box);
            button.AddThemeStyleboxOverride("hover", hover);
            button.AddThemeStyleboxOverride("pressed", hover);
        }

        _start.Disabled = _selected is null;
    }
}
