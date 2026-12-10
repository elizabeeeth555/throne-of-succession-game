using Godot;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;
using Side = ThroneOfSuccession.Core.Combat.Side;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// 開発用パネル：乱数の種と、両陣営の待機効果（キー・期限）、ターン内の履歴（支払ったマナのID）、使えるマナ・プールのID、袋の残り数、当ターン抽選分。
/// 本画面の敵マナ欄（<see cref="EnemyManaPanel"/>）より詳しく、敵側のマナもIDで見られる。表示だけで入力は受けない。
/// 作るかどうかは戦闘画面が開発ビルドか（<see cref="OS.IsDebugBuild"/>）で決める。
/// </summary>
public partial class DevPanel : PanelContainer
{
    private VBoxContainer _lines = null!;

    public static DevPanel Create()
    {
        var panel = new DevPanel { MouseFilter = MouseFilterEnum.Ignore, ZIndex = 100 };
        panel.AddThemeStyleboxOverride("panel", Widgets.Box(new Color("#05080ee6"), new Color("#4a7a5a"), radius: 6, margin: 8));
        panel.Place(8, 96, 340, 0);
        panel._lines = Widgets.Column(1);
        panel._lines.CustomMinimumSize = new Vector2(324, 0);
        panel.AddChild(panel._lines);
        return panel;
    }

    public void Refresh(BattleSession session, Func<Side, string> sideName)
    {
        Widgets.ClearChildren(_lines);
        var battle = session.Battle;
        Add($"開発用（F3で切り替え）　乱数の種 {session.Seed}", Palette.HeroHp);
        Add($"手番 {sideName(battle.ActiveSide)}　ターン {session.Turn}{(battle.Winner is { } w ? $"　勝者 {sideName(w)}" : "")}", Palette.Muted);
        foreach (var side in new[] { Side.Hero, Side.Enemy })
        {
            AddSide(session, side, sideName(side));
        }

        // 中身に合わせて高さを縮める。
        Size = new Vector2(Size.X, 0);
    }

    private void AddSide(BattleSession session, Side side, string name)
    {
        var combatant = session.Battle.Get(side);
        Add($"■ {name}　HP {combatant.Hp}　バリア {combatant.Barrier}", Palette.Gold);

        var bag = combatant.Bag;
        var colors = string.Join(" ", new[] { ManaColor.Red, ManaColor.Blue, ManaColor.Yellow }
            .Where(c => bag.RefillComposition.Contains(c))
            .Select(c => $"{GameText.Color(c)}{bag.CountOf(c)}"));
        Add($"袋 残り{bag.RemainingCount}（{colors}）");

        // 当ターンの抽選は手番の側だけ。手番でない側の最後の記録は前ターンの抽選なので出さない。
        if (side == session.Battle.ActiveSide)
        {
            var drawn = session.Log.OfType<TurnStartedEntry>().LastOrDefault(e => e.Side == side)?.Drawn ?? [];
            Add($"当ターン抽選 {Ids(drawn)}");
        }
        else
        {
            Add("当ターン抽選 —");
        }

        Add($"使えるマナ {Ids(combatant.AvailableMana)}");
        Add($"プール {Ids(combatant.Pool)}（上限{combatant.MaxPoolSize}）");

        if (combatant.PendingEffects.Count == 0)
        {
            Add("待機効果 なし");
        }

        foreach (var effect in combatant.PendingEffects)
        {
            Add($"待機効果 {effect.Key}「{PendingEffectText.Describe(effect)}」期限：{GameText.Expiry(effect.Expiry)}");
        }

        var record = combatant.TurnRecord;
        Add($"ターン内の履歴（得たバリア {record.BarrierGained}）");
        foreach (var play in record.Plays)
        {
            Add($"　{PlayableText.Name(play.Used)} ← {Ids(play.Paid)}");
        }
    }

    private static string Ids(IEnumerable<Mana> mana)
    {
        var text = string.Join(" ", mana.Select(GameText.ManaWithId));
        return text.Length == 0 ? "なし" : text;
    }

    private void Add(string text, Color? color = null) => _lines.AddChild(Widgets.WrappedLabel(text, 11, color ?? Palette.Text));
}
