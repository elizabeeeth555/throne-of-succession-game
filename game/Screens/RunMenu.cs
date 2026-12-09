using Godot;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// ラン中メニュー（M4-RUN-004）：「ゲームに戻る」「設定」「中断してタイトルへ」「リタイア」。
/// 中断は最後の保存地点から再開する旨を、リタイアは再開できなくなる旨を、それぞれ確認してから呼ぶ。設定の中身はまだないので項目だけ置く。
/// </summary>
public partial class RunMenu : Modal
{
    private Action _onResume = () => { };
    private Action _onSuspend = () => { };
    private Action _onRetire = () => { };
    private bool _resolved;

    /// <param name="onResume">「ゲームに戻る」を押したときに呼ぶ（メニューを閉じるのは呼び出し側）。</param>
    /// <param name="onSuspend">中断を確定したときに1回だけ呼ぶ。</param>
    /// <param name="onRetire">リタイアを確定したときに1回だけ呼ぶ。</param>
    public static RunMenu Create(Action onResume, Action onSuspend, Action onRetire)
    {
        var menu = new RunMenu { _onResume = onResume, _onSuspend = onSuspend, _onRetire = onRetire };
        menu.Build(360);
        menu.ShowMain();
        return menu;
    }

    private void ShowMain()
    {
        Widgets.ClearChildren(Content);
        AddCenteredLabel("メニュー", 22, Palette.Gold);
        AddItem("ゲームに戻る", primary: true, () => Resolve(_onResume));
        var settings = AddItem("設定（準備中）", primary: false, () => { });
        settings.Disabled = true;
        AddItem("中断してタイトルへ", primary: false, () => ShowConfirm(
            "中断してタイトルへ",
            "最後の自動保存の地点（ラン開始直後・戦闘開始前・マップに戻ったとき）から再開します。戦闘中・イベント中の進行は保存されません。",
            "中断する",
            _onSuspend));
        AddItem("リタイア", primary: false, () => ShowConfirm(
            "リタイア",
            "このランを終えて結果画面へ進みます。リタイアすると、このランは再開できなくなります。",
            "リタイアする",
            _onRetire));
    }

    private void ShowConfirm(string title, string message, string confirmText, Action action)
    {
        Widgets.ClearChildren(Content);
        AddCenteredLabel(title, 22, Palette.Gold);
        AddCenteredLabel(message, 14, Palette.Text);
        var (cancel, confirm) = AddActions("やめる", confirmText);
        cancel.Pressed += () => Callable.From(ShowMain).CallDeferred();
        confirm.Pressed += () =>
        {
            cancel.Disabled = true;
            confirm.Disabled = true;
            Resolve(action);
        };
    }

    private Button AddItem(string text, bool primary, Action action)
    {
        var button = Widgets.Button(text, primary);
        button.CustomMinimumSize = new Vector2(0, 40);
        // 中身の差し替えは押されたボタンの処理が終わってから行う（押されたボタンを、その処理中に解放しない）。
        button.Pressed += () => Callable.From(action).CallDeferred();
        Content.AddChild(button);
        return button;
    }

    /// <summary>メニューを抜ける通知を1回だけ行う。</summary>
    private void Resolve(Action action)
    {
        if (_resolved)
        {
            return;
        }

        _resolved = true;
        action();
    }
}
