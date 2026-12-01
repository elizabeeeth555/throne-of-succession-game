using System;
using System.Linq;
using Godot;
using ThroneOfSuccession.Core.AptitudePoc;

namespace ThroneOfSuccession.Game.AptitudePoc;

// 【適性検証用の仮画面】Issue #4。core の仮ルールを呼び出して表示するだけで、ゲーム仕様ではない。
// 正式実装に置き換えるときは AptitudePoc フォルダごと削除し、project.godot の run/main_scene を差し替える。
public partial class AptitudeScreen : Control
{
    private AptitudeBattle _battle = null!;
    private Label _enemyHpLabel = null!;
    private Label _manaLabel = null!;
    private Button _playCardButton = null!;

    public override void _Ready()
    {
        _enemyHpLabel = GetNode<Label>("Layout/EnemyHpLabel");
        _manaLabel = GetNode<Label>("Layout/ManaLabel");
        _playCardButton = GetNode<Button>("Layout/PlayCardButton");

        _battle = new AptitudeBattle(new Random());
        // 表示の変化を確かめるため、開始時とカード使用後に1つずつマナを引く（画面側の進行で、ルールではない）。
        _battle.DrawMana();

        _playCardButton.Pressed += OnPlayCardPressed;
        Refresh();
    }

    private void OnPlayCardPressed()
    {
        _battle.PlayCard();
        if (!_battle.IsEnemyDefeated)
        {
            _battle.DrawMana();
        }
        Refresh();
    }

    private void Refresh()
    {
        _enemyHpLabel.Text = _battle.IsEnemyDefeated
            ? "敵HP：0（撃破）"
            : $"敵HP：{_battle.EnemyHp} / {AptitudeBattle.InitialEnemyHp}";
        _manaLabel.Text = $"引いたマナ：{string.Join("、", _battle.DrawnMana.Select(ToLabel))}";
        // 撃破後は core が PlayCard を拒否するので、押せないようにする。
        _playCardButton.Disabled = _battle.IsEnemyDefeated;
    }

    private static string ToLabel(ManaColor color) => color switch
    {
        ManaColor.Red => "赤",
        ManaColor.Blue => "青",
        ManaColor.Green => "緑",
        _ => throw new ArgumentOutOfRangeException(nameof(color), color, null),
    };
}
