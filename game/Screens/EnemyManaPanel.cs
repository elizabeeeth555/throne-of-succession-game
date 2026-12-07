using Godot;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Ui;
using Side = ThroneOfSuccession.Core.Combat.Side;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// 戦闘画面右上の敵マナ欄（M4-UI-001「右上敵マナ当ターン・持越固定領域＋抽選順」）。通常戦闘・王戦で共通の部品。
/// 当ターンは敵が直近の自ターンに引いたマナを抽選順に並べ、もう持っていないもの（使った・消滅した）は中抜きにする。
/// 持越は持ち越し分（プールと、自ターン中ならプールから移った使えるマナ）を角型枠で出し、空きはプール上限まで空枠で示す。
/// 表示だけで、ルールの判断はせず <see cref="BattleSession"/> の状態とログを読むだけにする（開発用パネルと同じ読み取り）。
/// </summary>
internal static class EnemyManaPanel
{
    private const float OrbDiameter = 18;

    public static PanelContainer Create(BattleSession session)
    {
        var enemy = session.Battle.Get(Side.Enemy);
        var panel = Widgets.Panel(Widgets.Box(new Color("#121a24c4"), new Color("#465363"), radius: 7, margin: 10));
        var column = Widgets.Column(3);
        column.AddChild(Widgets.Label("敵マナ", 13, Palette.Gold));
        column.AddChild(Line("当ターン", DrawnOrbs(session, enemy)));
        column.AddChild(Line("持越", CarriedOrbs(enemy)));
        panel.AddChild(column);
        return panel;
    }

    /// <summary>
    /// 当ターン抽選分。直近の自ターン開始で引いたマナに、自ターン中に効果で追加で引いたもの（使えるマナ・支払い・プールのうち持ち越しでないもの）を足し、
    /// IDの順（引いた順）に並べる。使えるマナにもプールにも残っていないものは中抜き。
    /// </summary>
    private static IEnumerable<Control> DrawnOrbs(BattleSession session, Combatant enemy)
    {
        var started = session.Log.OfType<TurnStartedEntry>().LastOrDefault(e => e.Side == Side.Enemy);
        if (started is null)
        {
            return [];
        }

        var held = enemy.AvailableMana.Concat(enemy.Pool).Select(m => m.Id).ToHashSet();
        var paid = enemy.TurnRecord.Plays.SelectMany(p => p.Paid);
        return started.Drawn
            .Concat(enemy.AvailableMana)
            .Concat(paid)
            .Concat(enemy.Pool)
            .Where(m => !m.IsCarried)
            .DistinctBy(m => m.Id)
            .OrderBy(m => m.Id.Value)
            .Select(m => (Control)ManaOrb.ForBag(m.Color, OrbDiameter, drawn: !held.Contains(m.Id)))
            .ToArray();
    }

    /// <summary>持ち越し分（角型枠）と、プール上限までの空枠。</summary>
    private static IEnumerable<Control> CarriedOrbs(Combatant enemy)
    {
        var carried = enemy.Pool.Concat(enemy.AvailableMana.Where(m => m.IsCarried)).ToArray();
        var orbs = carried.Select(m => (Control)ManaOrb.ForMana(m with { IsCarried = true }, OrbDiameter)).ToList();
        for (var i = carried.Length; i < enemy.MaxPoolSize; i++)
        {
            orbs.Add(ManaOrb.EmptySlot(OrbDiameter, carriedFrame: true));
        }

        return orbs;
    }

    /// <summary>見出し（幅をそろえる）と玉の並び。玉がなければ「—」。玉が多ければ折り返す。</summary>
    private static Control Line(string title, IEnumerable<Control> orbs)
    {
        var row = Widgets.Row(6);
        var label = Widgets.Label(title, 11, Palette.Muted);
        label.CustomMinimumSize = new Vector2(48, 0);
        label.VerticalAlignment = VerticalAlignment.Center;
        row.AddChild(label);

        var flow = new HFlowContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        flow.AddThemeConstantOverride("h_separation", 4);
        flow.AddThemeConstantOverride("v_separation", 4);
        flow.SizeFlagsHorizontal = Control.SizeFlags.ExpandFill;
        flow.SizeFlagsVertical = Control.SizeFlags.ShrinkCenter;
        var any = false;
        foreach (var orb in orbs)
        {
            flow.AddChild(orb);
            any = true;
        }

        if (!any)
        {
            flow.AddChild(Widgets.Label("—", 13, Palette.Muted));
        }

        row.AddChild(flow);
        return row;
    }
}
