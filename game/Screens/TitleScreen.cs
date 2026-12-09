using Godot;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// タイトル（M4-RUN-001）：「新しいランを始める」「続きから」「設定」。
/// 「続きから」は再開できる中断データがあるときだけ押せる（M4-RUN-004）。保存データがあるのに新しいランを始めるときは、破棄の確認を経る。
/// 設定の中身はまだないので項目だけ置く。
/// </summary>
public partial class TitleScreen : Control
{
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
        var screen = new TitleScreen { _onNewRun = onNewRun, _continue = continueOption };
        screen.SetAnchorsPreset(LayoutPreset.FullRect);
        screen.Build();
        return screen;
    }

    private void Build()
    {
        var subtitle = Widgets.Label("THRONE OF SUCCESSION", 14, Palette.Gold).Place(0, 180, 1366, 24);
        subtitle.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(subtitle);
        var title = Widgets.Label("継戦の王座", 48, Palette.Gold).Place(0, 206, 1366, 70);
        title.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(title);

        _newRun = Widgets.Button("新しいランを始める", primary: true, fontSize: 17).Place(563, 360, 240, 50);
        _newRun.Pressed += () =>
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
        };
        AddChild(_newRun);

        _resume = Widgets.Button("続きから", fontSize: 17).Place(563, 426, 240, 50);
        _resume.Disabled = _continue?.OnContinue is null;
        _resume.Pressed += () =>
        {
            if (_continue?.OnContinue is { } onContinue)
            {
                Act(onContinue);
            }
        };
        AddChild(_resume);

        var note = Widgets.Label(
            _continue?.Note ?? "中断したランはありません",
            13,
            _continue is { OnContinue: null } ? Palette.Error : Palette.Muted).Place(0, 480, 1366, 20);
        note.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(note);

        var settings = Widgets.Button("設定（準備中）", fontSize: 17).Place(563, 516, 240, 50);
        settings.Disabled = true;
        AddChild(settings);
    }

    /// <summary>既存のランの保存データを破棄して新しいランを始めるかの確認。</summary>
    private void ShowDiscardConfirm()
    {
        var modal = Modal.Create(400);
        modal.AddCenteredLabel("新しいランを始める", 22, Palette.Gold);
        modal.AddCenteredLabel(
            _continue?.OnContinue is null
                ? "保存データは、新しいランを始めると上書きされます。"
                : "中断したランは、新しいランを始めると破棄され、続きから再開できなくなります。",
            14,
            Palette.Text);
        var (cancel, confirm) = modal.AddActions("やめる", "破棄して始める");
        // QueueFree は押されたボタンの処理が終わってから確認ごと解放する。
        cancel.Pressed += modal.QueueFree;
        confirm.Pressed += () =>
        {
            cancel.Disabled = true;
            confirm.Disabled = true;
            Act(_onNewRun);
        };
        AddChild(modal);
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
