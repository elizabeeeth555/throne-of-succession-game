using Godot;

namespace ThroneOfSuccession.Game.Dialogs;

/// <summary>
/// 既存のランの保存データを破棄して新しいランを始めるかの確認（M4-RUN-001）。暗幕が背景の操作を受け止める。
/// 「やめる」は自分で閉じ、「破棄して始める」は <see cref="ConfirmedEventHandler"/> を通知する（閉じるのは呼び出し側）。
/// </summary>
public partial class DiscardConfirmDialog : Control
{
    private const string ScenePath = "res://Dialogs/DiscardConfirmDialog.tscn";

    private string _message = "";

    /// <summary>「破棄して始める」が押された。二重に押されないよう、通知の前にボタンは押せなくしてある。</summary>
    [Signal]
    public delegate void ConfirmedEventHandler();

    /// <param name="message">本文（保存データの状態に合わせた説明）。</param>
    public static DiscardConfirmDialog Create(string message)
    {
        var dialog = GD.Load<PackedScene>(ScenePath).Instantiate<DiscardConfirmDialog>();
        dialog._message = message;
        return dialog;
    }

    public override void _Ready()
    {
        GetNode<Label>("%MessageLabel").Text = _message;
        var cancel = GetNode<Button>("%CancelButton");
        var confirm = GetNode<Button>("%ConfirmButton");
        // QueueFree は押されたボタンの処理が終わってから確認ごと解放する。
        cancel.Pressed += QueueFree;
        confirm.Pressed += () =>
        {
            cancel.Disabled = true;
            confirm.Disabled = true;
            EmitSignal(SignalName.Confirmed);
        };
    }
}
