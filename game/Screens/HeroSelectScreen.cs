using Godot;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using ThroneOfSuccession.Game.Media;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// 英雄選択（M4-RUN-001）：力・護・技の各1人の候補（立ち絵・流派・名前・初期固有カード・初期刻印）と、共通の初期構成。
/// 候補と選択の決まりは core（<see cref="HeroSelection"/>）が持ち、ここは表示と入力だけを扱う。「冒険を始める」は未選択では押せず、押したら追加確認なしで確定する。
/// </summary>
public partial class HeroSelectScreen : Control
{
    private readonly Dictionary<CardStyle, (Button Card, Label Tick)> _candidates = [];
    private HeroSelection _selection = null!;
    private Action<Hero> _onStart = _ => { };
    private Button _start = null!;
    private bool _acted;

    /// <param name="selection">候補と今の選択。</param>
    /// <param name="onStart">「冒険を始める」を押したときに、選んだ英雄で1回だけ呼ぶ。</param>
    public static HeroSelectScreen Create(HeroSelection selection, Action<Hero> onStart)
    {
        ArgumentNullException.ThrowIfNull(selection);
        var screen = new HeroSelectScreen { _selection = selection, _onStart = onStart };
        screen.SetAnchorsPreset(LayoutPreset.FullRect);
        screen.Build();
        return screen;
    }

    private void Build()
    {
        var title = Widgets.Label("英雄を選択", 26, Palette.Text).Place(0, 18, 1366, 40);
        title.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(title);
        AddChild(new ColorRect { Color = Palette.PanelBorder, MouseFilter = MouseFilterEnum.Ignore }.Place(65, 62, 1236, 1));

        for (var i = 0; i < _selection.Candidates.Count; i++)
        {
            var hero = _selection.Candidates[i];
            var (card, tick) = CreateCandidate(hero);
            card.Place(123 + i * 381, 76, 358, 560);
            card.Pressed += () => Toggle(hero.Style);
            _candidates[hero.Style] = (card, tick);
            AddChild(card);
        }

        AddChild(CommonRow().Place(0, 646, 1366, 24));

        _start = Widgets.Button("冒険を始める", primary: true, fontSize: 16).Place(568, 682, 230, 45);
        _start.Pressed += () =>
        {
            // 二重に押されても、開始は1回だけにする。
            if (_selection.CanConfirm && !_acted)
            {
                _acted = true;
                _start.Disabled = true;
                _onStart(_selection.Confirm());
            }
        };
        AddChild(_start);

        var hint = Widgets.Label("立ち絵・名前は仮表示", 12, Palette.Muted).Place(1100, 714, 200, 20);
        hint.HorizontalAlignment = HorizontalAlignment.Right;
        AddChild(hint);
        UpdateSelection();
    }

    private static (Button Card, Label Tick) CreateCandidate(Hero hero)
    {
        var button = new Button { FocusMode = FocusModeEnum.None };

        var portrait = ArtView.Create(AssetIds.HeroPortrait(hero.Appearance), "（立ち絵）").Place(1, 1, 356, 300);
        button.AddChild(portrait);
        var school = Widgets.Panel(Widgets.Box(new Color("#141b25e8"), new Color("#68737f"), radius: 5, margin: 4)).Place(12, 12, 0, 0);
        school.AddChild(Widgets.Label($" {GameText.Style(hero.Style)} ", 17));
        button.AddChild(school);
        var tick = Widgets.Label("✓", 18, new Color("#18202a"));
        tick.HorizontalAlignment = HorizontalAlignment.Center;
        tick.VerticalAlignment = VerticalAlignment.Center;
        var tickBack = Widgets.Panel(Widgets.Box(Palette.Gold, Palette.Gold, radius: 14)).Place(318, 12, 28, 28);
        tickBack.AddChild(tick);
        button.AddChild(tickBack);

        var column = Widgets.Column(7).Place(13, 306, 332, 244);
        var name = Widgets.Label(hero.Name, 23);
        name.HorizontalAlignment = HorizontalAlignment.Center;
        column.AddChild(name);

        var kit = HeroLoadout.Kit(hero.Style);
        var styleCard = kit.Deck.Select(CardCatalog.Get).Single(c => c.Style == hero.Style);
        var cardItem = Item("初期固有カード", out var cardBody);
        var line = Widgets.Row(6);
        line.AddChild(Widgets.Label(styleCard.Name, 17));
        foreach (var slot in styleCard.Cost)
        {
            line.AddChild(ManaOrb.ForSlot(slot, 14));
        }

        cardBody.AddChild(line);
        cardBody.AddChild(Widgets.WrappedLabel(PlayableText.Describe(new CardInstance(new CardInstanceId(1), styleCard, isUpgraded: false)), 12));
        column.AddChild(cardItem);

        var sealItem = Item("初期刻印", out var sealBody);
        sealBody.AddChild(Widgets.WrappedLabel(InscriptionText.Describe(kit.Inscription), 13));
        column.AddChild(sealItem);

        button.AddChild(column);
        return (button, tick);
    }

    /// <summary>候補の中の項目の枠（小見出しと中身）。</summary>
    private static PanelContainer Item(string kicker, out VBoxContainer body)
    {
        var panel = Widgets.Panel(Widgets.Box(new Color("#1c2633"), new Color("#424e5e"), radius: 5, margin: 8));
        body = Widgets.Column(3);
        body.AddChild(Widgets.Label(kicker, 11, Palette.Muted));
        panel.AddChild(body);
        return panel;
    }

    /// <summary>3人に共通の初期構成（M4-RUN-001：HP40・共通カード4枚・袋は赤3青3黄3）。</summary>
    private static Control CommonRow()
    {
        var center = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
        var row = Widgets.Row(16);
        row.AddChild(Widgets.Label($"共通：HP {RunState.MaxHp}", 13, Palette.Muted));
        row.AddChild(Widgets.Label("基本カード 4枚", 13, Palette.Muted));
        var bag = Widgets.Row(4);
        bag.AddChild(Widgets.Label("マナ袋", 13, Palette.Muted));
        foreach (var color in new[] { ManaColor.Red, ManaColor.Blue, ManaColor.Yellow })
        {
            bag.AddChild(ManaOrb.ForBag(color, 11, drawn: false));
            bag.AddChild(Widgets.Label("×3 ", 13, Palette.Muted));
        }

        row.AddChild(bag);
        center.AddChild(row);
        return center;
    }

    private void Toggle(CardStyle style)
    {
        if (_acted)
        {
            return;
        }

        _selection.Toggle(style);
        UpdateSelection();
    }

    private void UpdateSelection()
    {
        foreach (var (style, (card, tick)) in _candidates)
        {
            var selected = _selection.Selected?.Style == style;
            var box = Widgets.Box(new Color("#141c27e8"), selected ? new Color("#c8ad75") : new Color("#54606c"), selected ? 2 : 1, 8);
            var hover = (StyleBoxFlat)box.Duplicate();
            hover.BorderColor = Palette.GoldLight;
            card.AddThemeStyleboxOverride("normal", box);
            card.AddThemeStyleboxOverride("hover", hover);
            card.AddThemeStyleboxOverride("pressed", hover);
            tick.GetParent<Control>().Visible = selected;
        }

        _start.Disabled = !_selection.CanConfirm || _acted;
    }
}
