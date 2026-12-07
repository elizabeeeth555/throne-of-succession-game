using Godot;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Ui;
using Side = ThroneOfSuccession.Core.Combat.Side;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// 戦闘画面右上の敵マナ欄（M4-UI-001「右上敵マナ当ターン・持越固定領域」）。通常戦闘・王戦で共通の部品。
/// 当ターンは敵の手番中だけ、その自ターンに引いたマナを引いた順に並べ、支払いに使ったものは「使用済み」の中抜きにする。
/// 英雄の手番中（戦闘開始直後を含む）は「—」（敵の使えるマナは自ターン終了で消えるため）。
/// 持越は角型枠で、英雄の手番中は敵のプール、敵の手番中はプールから移った使えるマナ（使った分は中抜き）を出し、空きはプール上限まで空枠で示す。
/// 表示だけで、ルールの判断はせず <see cref="BattleSession"/> の状態・<see cref="Combatant.TurnRecord"/>・ログを読むだけにする
/// （開発用パネルと同じものを読むが、手番での表示の切り替えはこの部品で決める）。
/// 行は縦に並べるだけなので、後から SPEC の「抽選順」（敵の順列）の行を下に足せる。
/// </summary>
internal static class EnemyManaPanel
{
    private const float OrbDiameter = 18;

    public static PanelContainer Create(BattleSession session)
    {
        var enemy = session.Battle.Get(Side.Enemy);
        // 敵ターン中に決着したら手番は敵のまま残るので、その時点の状態をそのまま出す。
        var started = session.Battle.ActiveSide == Side.Enemy
            ? session.Log.OfType<TurnStartedEntry>().LastOrDefault(e => e.Side == Side.Enemy)
            : null;
        var panel = Widgets.Panel(Widgets.Box(new Color("#121a24c4"), new Color("#465363"), radius: 7, margin: 10));
        var column = Widgets.Column(3);
        column.AddChild(Widgets.Label("敵マナ", 13, Palette.Gold));
        column.AddChild(Line("当ターン", started is null ? [] : DrawnOrbs(started, enemy)));
        column.AddChild(Line("持越", started is null ? PoolOrbs(enemy) : CarriedOrbs(started, enemy)));
        panel.AddChild(column);
        return panel;
    }

    /// <summary>
    /// 敵の手番中の当ターン抽選分。自ターン開始で引いた順（<see cref="TurnStartedEntry.Drawn"/>）のまま並べ、
    /// 自ターンの途中で引いたもの（使えるマナ・支払い済みのうち持ち越しでなく開始時に無いもの）を後ろに足す。
    /// 支払いの記録（<see cref="TurnRecord.Plays"/> の <see cref="PlayRecord.Paid"/>）にあるものを使用済みにする。持ち越し分は入れない。
    /// </summary>
    private static IEnumerable<Control> DrawnOrbs(TurnStartedEntry started, Combatant enemy)
    {
        var paid = Paid(enemy);
        return started.Drawn
            .Concat(enemy.AvailableMana.Where(m => !m.IsCarried))
            .Concat(paid.Where(m => !m.IsCarried))
            .DistinctBy(m => m.Id)
            .Select(m => Orb(m, paid))
            .ToArray();
    }

    /// <summary>
    /// 敵の手番中の持越。自ターン開始でプールから移った持ち越し分（<see cref="TurnStartedEntry.Carried"/>）を角型枠で並べ、
    /// 支払いの記録にあるものは角型枠のまま使用済みにする。このときプールは空。
    /// </summary>
    private static IEnumerable<Control> CarriedOrbs(TurnStartedEntry started, Combatant enemy)
    {
        var paid = Paid(enemy);
        var carried = started.Carried
            .Concat(enemy.AvailableMana.Where(m => m.IsCarried))
            .Concat(paid.Where(m => m.IsCarried))
            .DistinctBy(m => m.Id)
            .ToArray();
        return WithEmptySlots(carried.Select(m => Orb(m, paid)), carried.Length, enemy.MaxPoolSize);
    }

    /// <summary>英雄の手番中の持越。敵が次の自ターンへ持ち越すプールを角型枠で出す。</summary>
    private static IEnumerable<Control> PoolOrbs(Combatant enemy) =>
        WithEmptySlots(
            enemy.Pool.Select(m => (Control)ManaOrb.ForMana(m with { IsCarried = true }, OrbDiameter)),
            enemy.Pool.Count,
            enemy.MaxPoolSize);

    /// <summary>この自ターンに支払ったマナ（IDで照合する）。</summary>
    private static IReadOnlyList<Mana> Paid(Combatant enemy) => enemy.TurnRecord.Plays.SelectMany(p => p.Paid).ToArray();

    private static Control Orb(Mana mana, IReadOnlyList<Mana> paid) =>
        paid.Any(p => p.Id == mana.Id) ? ManaOrb.ForUsed(mana, OrbDiameter) : ManaOrb.ForMana(mana, OrbDiameter);

    /// <summary>玉の後ろに、プール上限までの空枠（角型枠）を足す。上限0で玉もなければ行は「—」になる。</summary>
    private static IEnumerable<Control> WithEmptySlots(IEnumerable<Control> orbs, int count, int maxPoolSize)
    {
        var list = orbs.ToList();
        for (var i = count; i < maxPoolSize; i++)
        {
            list.Add(ManaOrb.EmptySlot(OrbDiameter, carriedFrame: true));
        }

        return list;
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
