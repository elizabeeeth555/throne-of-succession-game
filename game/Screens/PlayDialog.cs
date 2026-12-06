using Godot;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Media;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// カードを使うときの縦型の画面（M4-UI-001）：上からカードの詳細、枠ごとの支払いの選択、キャンセル／使用。
/// 選べる種類・自動で埋まる枠・選び終えたかは、支払いの選択の状態（<see cref="PaymentSelection"/>）の答えをそのまま出す。
/// 選び終えるまで使用は押せない。キャンセルでは何も変えない。
/// </summary>
public partial class PlayDialog : Modal
{
    private PaymentSelection _selection = null!;
    private IReadOnlyList<CostSlot> _printedCost = [];
    private Action<PlayRequest> _onUse = _ => { };
    private Action _onCancel = () => { };
    private VBoxContainer _slots = null!;
    private Button _use = null!;
    private bool _resolved;

    /// <param name="card">使うカード。</param>
    /// <param name="selection">そのカードの支払いの選択（合法な支払いから作ったもの）。</param>
    /// <param name="onUse">使用を押したときに、選んだ支払いの要求で1回だけ呼ぶ。</param>
    /// <param name="onCancel">キャンセルを押したときに1回だけ呼ぶ。</param>
    public static PlayDialog Create(CardInstance card, PaymentSelection selection, Action<PlayRequest> onUse, Action onCancel)
    {
        var dialog = new PlayDialog { _selection = selection, _printedCost = card.Cost, _onUse = onUse, _onCancel = onCancel };
        dialog.Build(430);
        dialog.Content.AddChild(CreateDetail(card));
        dialog.AddCenteredLabel("支払い", 12, Palette.Muted);
        dialog._slots = Widgets.Column(8);
        dialog.Content.AddChild(dialog._slots);
        (var cancel, dialog._use) = dialog.AddActions("キャンセル", "使用");
        cancel.Pressed += dialog.Cancel;
        dialog._use.Pressed += dialog.Use;
        dialog.RenderSlots();
        return dialog;
    }

    /// <summary>カードの詳細（名前・コスト・絵・効果）。全カード同じ大きさ（モックの 252×336 を参考寸法にする）。</summary>
    private static Control CreateDetail(CardInstance card)
    {
        var center = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
        var detail = Widgets.Panel(Widgets.Box(new Color("#2d3846"), new Color("#8f8061"), radius: 7, margin: 12));
        detail.CustomMinimumSize = new Vector2(252, 336);
        var column = Widgets.Column(6);

        var name = Widgets.Label(card.Name, 20, new Color("#efe4cb"));
        name.HorizontalAlignment = HorizontalAlignment.Center;
        column.AddChild(name);

        var cost = Widgets.Row(4);
        cost.Alignment = BoxContainer.AlignmentMode.Center;
        foreach (var slot in card.Cost)
        {
            cost.AddChild(ManaOrb.ForSlot(slot, 18));
        }

        cost.AddChild(Widgets.Label($"　{GameText.Kind(card.Kind)}・{GameText.Style(card.Style)}", 12, Palette.Muted));
        column.AddChild(cost);

        var art = ArtView.Create(AssetIds.CardArt(card.Definition.Id), "カード絵");
        art.CustomMinimumSize = new Vector2(0, 132);
        column.AddChild(art);

        var effect = Widgets.WrappedLabel(PlayableText.Describe(card), 13);
        effect.HorizontalAlignment = HorizontalAlignment.Center;
        effect.SizeFlagsVertical = SizeFlags.ExpandFill;
        effect.VerticalAlignment = VerticalAlignment.Center;
        column.AddChild(effect);

        detail.AddChild(column);
        center.AddChild(detail);
        return center;
    }

    /// <summary>枠ごとに、出せる種類を押せる玉で並べる。選んでいる種類は金枠＋チェック。</summary>
    private void RenderSlots()
    {
        Widgets.ClearChildren(_slots);
        var row = Widgets.Row(18);
        row.Alignment = BoxContainer.AlignmentMode.Center;
        for (var slot = 0; slot < _selection.SlotCount; slot++)
        {
            var column = Widgets.Column(4);
            var label = Widgets.Label($"{slot + 1}枠目（{GameText.Slot(_printedCost[slot])}）", 12, Palette.Muted);
            label.HorizontalAlignment = HorizontalAlignment.Center;
            column.AddChild(label);

            var choices = Widgets.Row(8);
            choices.Alignment = BoxContainer.AlignmentMode.Center;
            var selected = _selection.SelectedKind(slot);
            foreach (var kind in _selection.ChoicesFor(slot))
            {
                choices.AddChild(CreateChoice(slot, kind, kind == selected));
            }

            column.AddChild(choices);
            row.AddChild(column);
        }

        _slots.AddChild(row);
        _use.Disabled = !_selection.IsComplete;
    }

    private Button CreateChoice(int slot, ManaKind kind, bool selected)
    {
        var button = new Button { FocusMode = FocusModeEnum.None, Flat = true, TooltipText = GameText.Kind(kind) };
        var orb = ManaOrb.ForKind(kind, 30, selected);
        button.CustomMinimumSize = orb.CustomMinimumSize + new Vector2(8, 8);
        var center = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore };
        center.SetAnchorsPreset(LayoutPreset.FullRect);
        center.AddChild(orb);
        button.AddChild(center);
        button.Pressed += () =>
        {
            if (_resolved)
            {
                return;
            }

            _selection.Select(slot, kind);
            Callable.From(RenderSlots).CallDeferred();
        };
        return button;
    }

    private void Use()
    {
        if (_resolved || !_selection.IsComplete)
        {
            return;
        }

        _resolved = true;
        _use.Disabled = true;
        _onUse(_selection.ToRequest());
    }

    private void Cancel()
    {
        if (_resolved)
        {
            return;
        }

        _resolved = true;
        _onCancel();
    }
}
