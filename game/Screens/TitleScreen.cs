using Godot;
using ThroneOfSuccession.Game.Dialogs;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// タイトル（M4-RUN-001）：「新しいランを始める」「続きから」「設定」。見た目と配置は <c>TitleScreen.tscn</c>、ここは状態の反映と入力だけ。
/// 「続きから」は再開できる中断データがあるときだけ押せる（M4-RUN-004）。保存データがあるのに新しいランを始めるときは、破棄の確認を経る。
/// 設定の中身はまだないので項目だけ置く。
/// </summary>
public partial class TitleScreen : Control
{
    private const string ScenePath = "res://Screens/TitleScreen.tscn";

    private Action _onNewRun = () => { };
    private ContinueOption? _continue;
    private Button _newRun = null!;
    private Button _resume = null!;
    private bool _acted;

    /// <summary>保存データがあるときの「続きから」の表示。</summary>
    /// <param name="Note">ボタンの下に出す文（再開できるときは中断したランの概要、できないときは理由）。</param>
    /// <param name="OnContinue">「続きから」を押したときに呼ぶ。再開できないときは null で、ボタンを押せなくする。</param>
    public sealed record ContinueOption(string Note, Action? OnContinue);

    /// <param name="onNewRun">新しいランを始めるとき（保存データがあれば破棄の確認の後）に1回だけ呼ぶ。</param>
    /// <param name="continueOption">保存データの「続きから」の表示。保存データがなければ null で、「続きから」は押せない。</param>
    public static TitleScreen Create(Action onNewRun, ContinueOption? continueOption)
    {
        var screen = GD.Load<PackedScene>(ScenePath).Instantiate<TitleScreen>();
        screen._onNewRun = onNewRun;
        screen._continue = continueOption;
        return screen;
    }

    public override void _Ready()
    {
        _newRun = GetNode<Button>("%NewRunButton");
        _resume = GetNode<Button>("%ResumeButton");
        var note = GetNode<Label>("%ResumeNoteLabel");

        _resume.Disabled = _continue?.OnContinue is null;
        if (_continue is { } option)
        {
            note.Text = option.Note;
            // 再開できない理由は、色を変えて目立たせる（見た目はTheme側の型バリエーション）。
            note.ThemeTypeVariation = option.OnContinue is null ? "ErrorNoteLabel" : "NoteLabel";
        }

        _newRun.Pressed += OnNewRunPressed;
        _resume.Pressed += () =>
        {
            if (_continue?.OnContinue is { } onContinue)
            {
                Act(onContinue);
            }
        };
    }

    private void OnNewRunPressed()
    {
        if (_acted)
        {
            return;
        }

        // 保存データ（再開できないものも含む）は新しいランの開始で上書きされるので、どれも破棄の確認を経る。
        if (_continue is null)
        {
            Act(_onNewRun);
        }
        else
        {
            // 確認の表示は押されたボタンの処理が終わってから行う。
            Callable.From(ShowDiscardConfirm).CallDeferred();
        }
    }

    /// <summary>既存のランの保存データを破棄して新しいランを始めるかの確認。</summary>
    private void ShowDiscardConfirm()
    {
        var dialog = DiscardConfirmDialog.Create(
            _continue?.OnContinue is null
                ? "保存データは、新しいランを始めると上書きされます。"
                : "中断したランは、新しいランを始めると破棄され、続きから再開できなくなります。");
        dialog.Confirmed += () => Act(_onNewRun);
        AddChild(dialog);
    }

    /// <summary>画面を抜ける通知。二重に押されても、ほかのボタンと合わせて1回だけ呼ぶ。</summary>
    private void Act(Action action)
    {
        if (_acted)
        {
            return;
        }

        _acted = true;
        _newRun.Disabled = true;
        _resume.Disabled = true;
        action();
    }
}
