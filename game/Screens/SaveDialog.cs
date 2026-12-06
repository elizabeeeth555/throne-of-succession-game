using Godot;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// 自ターンを終えるときに、マナプールへ保存するマナを選ぶ画面（M4-UI-001）。
/// 候補・初期の選択・上限は保存候補の状態（<see cref="PoolSaveSelection"/>）の答えをそのまま出す（前ターンの持ち越し分は候補にない）。
/// 個別に外して選び直せ、0〜上限個で確定する。キャンセルでは何も変えない。
/// </summary>
public partial class SaveDialog : Modal
{
    private PoolSaveSelection _selection = null!;
    private Action<IReadOnlyList<ManaId>> _onConfirm = _ => { };
    private Action _onCancel = () => { };
    private HBoxContainer _choices = null!;
    private Label _count = null!;
    private Label _notice = null!;
    private bool _resolved;

    /// <param name="selection">保存候補（候補がある＝<see cref="PoolSaveSelection.IsNeeded"/> のときだけ開く）。</param>
    /// <param name="onConfirm">確定を押したときに、選んだマナのIDで1回だけ呼ぶ。</param>
    /// <param name="onCancel">キャンセルを押したときに1回だけ呼ぶ。</param>
    public static SaveDialog Create(PoolSaveSelection selection, Action<IReadOnlyList<ManaId>> onConfirm, Action onCancel)
    {
        var dialog = new SaveDialog { _selection = selection, _onConfirm = onConfirm, _onCancel = onCancel };
        dialog.Build(420);
        dialog.AddCenteredLabel("ターン終了", 22, new Color("#efe4cb"));
        dialog.AddCenteredLabel("次の自ターンに持ち越すマナを選ぶ。選ばなかったマナは消える。", 12, Palette.Muted);
        dialog._choices = Widgets.Row(17);
        dialog._choices.Alignment = BoxContainer.AlignmentMode.Center;
        dialog._choices.CustomMinimumSize = new Vector2(0, 56);
        dialog.Content.AddChild(dialog._choices);
        dialog._count = dialog.AddCenteredLabel("", 13, Palette.Text);
        dialog._notice = dialog.AddCenteredLabel("", 12, Palette.Error);
        var (cancel, confirm) = dialog.AddActions("キャンセル", "ターン終了");
        cancel.Pressed += dialog.Cancel;
        confirm.Pressed += () => dialog.Confirm(confirm);
        dialog.RenderChoices();
        return dialog;
    }

    private void RenderChoices()
    {
        Widgets.ClearChildren(_choices);
        var selected = _selection.Selected;
        foreach (var mana in _selection.Candidates)
        {
            _choices.AddChild(CreateChoice(mana, selected.Contains(mana.Id)));
        }

        _count.Text = $"保存 {selected.Count} / {_selection.MaxCount}";
    }

    private Button CreateChoice(Mana mana, bool selected)
    {
        var button = new Button { FocusMode = FocusModeEnum.None, Flat = true, TooltipText = GameText.Mana(mana) };
        var orb = ManaOrb.ForMana(mana, 42, selected);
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

            _notice.Text = _selection.Toggle(mana.Id) ? "" : $"保存できるのは{_selection.MaxCount}個までです。外してから選び直してください。";
            Callable.From(RenderChoices).CallDeferred();
        };
        return button;
    }

    private void Confirm(Button confirm)
    {
        if (_resolved)
        {
            return;
        }

        _resolved = true;
        confirm.Disabled = true;
        _onConfirm(_selection.Selected);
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
