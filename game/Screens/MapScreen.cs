using Godot;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Run;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// 簡易のマップ画面（M4-MAP-001）：マスと接続線、現在地、選べる次のマス、通過したマスと閉じたマスを表示し、選んだマスへ入る。
/// 移動できるか・枝が閉じたかはランの状態（<see cref="RunState.Choices"/>・<see cref="RunState.IsClosed"/>）に聞き、ここでは表示と入力だけを扱う。
/// 霧・ズーム・ドラッグ・王情報の閲覧（M4-MAP-002）は扱わない。
/// ランの段階に応じて、マスに入った後の案内（戦闘の開始・戦闘以外のマスの通過・王門への到達・ランの終わり）を上に重ねて出す。
/// </summary>
public partial class MapScreen : Control
{
    private const float NodeWidth = 78;
    private const float NodeHeight = 54;
    private const float FirstColumnX = 74;
    private const float ColumnStep = 92;
    private const float MapCenterY = 330;

    private static readonly Color LineOpen = new("#687484");
    private static readonly Color LineClosed = new("#3a4350");

    private RunState _run = null!;
    private Action<MapNodeId> _enter = _ => { };
    private Action _startBattle = () => { };
    private Action _passEvent = () => { };
    private Action _leave = () => { };
    private bool _acted;

    private enum NodeState
    {
        /// <summary>通過したマス（現在地を除く）。</summary>
        Visited,

        /// <summary>現在地。</summary>
        Current,

        /// <summary>今選べる次のマス。</summary>
        Choice,

        /// <summary>選ばなかった枝のマスなど、もう入れないマス。</summary>
        Closed,

        /// <summary>この先で入れるマス。</summary>
        Ahead,
    }

    /// <param name="run">表示するラン。</param>
    /// <param name="enter">次のマスを選んで入ると決めたときに、そのマスで呼ぶ。</param>
    /// <param name="startBattle">戦闘のマスに入った後、戦闘を始めるときに呼ぶ。</param>
    /// <param name="passEvent">戦闘以外のマスに入った後、通過するときに呼ぶ。</param>
    /// <param name="leave">王門に到達した後やランが終わった後、流派の選択へ戻るときに呼ぶ。</param>
    public static MapScreen Create(RunState run, Action<MapNodeId> enter, Action startBattle, Action passEvent, Action leave)
    {
        var screen = new MapScreen { _run = run, _enter = enter, _startBattle = startBattle, _passEvent = passEvent, _leave = leave };
        screen.SetAnchorsPreset(LayoutPreset.FullRect);
        screen.Build();
        return screen;
    }

    public override void _Draw()
    {
        foreach (var node in _run.Map.Nodes)
        {
            foreach (var next in _run.Map.NextOf(node.Id))
            {
                var (color, width) = LineStyle(node.Id, next.Id);
                DrawLine(Center(node.Id), Center(next.Id), color, width, antialiased: true);
            }
        }
    }

    private void Build()
    {
        BuildHeader();
        foreach (var node in _run.Map.Nodes)
        {
            AddNode(node);
        }

        BuildLegend();
        BuildHeroPanel();
        BuildOverlay();
    }

    private void BuildHeader()
    {
        var header = Widgets.Column(2).Place(24, 14, 400, 70);
        header.AddChild(Widgets.Label("THRONE OF SUCCESSION", 10, Palette.Gold));
        header.AddChild(Widgets.Label("マップ", 25));
        AddChild(header);

        var row = _run.Current?.Row ?? 0;
        var progress = row == 0 ? "出発前" : row > RunMap.LastRow ? "王戦" : $"{row:00} / {RunMap.LastRow}";
        var progressLabel = Widgets.Label($"進行 {progress}", 18, Palette.GoldLight).Place(483, 30, 400, 30);
        progressLabel.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(progressLabel);

        var gold = Widgets.Label($"所持金 {_run.Gold}", 15).Place(1142, 34, 200, 24);
        gold.HorizontalAlignment = HorizontalAlignment.Right;
        AddChild(gold);
    }

    private void AddNode(MapNode node)
    {
        var state = StateOf(node.Id);
        var center = Center(node.Id);
        var button = Widgets.Button(NodeText(node), fontSize: 12)
            .Place(center.X - (NodeWidth / 2), center.Y - (NodeHeight / 2), NodeWidth, NodeHeight);
        var (background, border, borderWidth) = state switch
        {
            NodeState.Current => (new Color("#3a3324"), Palette.GoldLight, 3),
            NodeState.Choice => (Palette.PrimaryBg, Palette.GoldLight, 2),
            NodeState.Visited => (new Color("#2a3140"), Palette.DialogBorder, 1),
            NodeState.Closed => (new Color("#1e2530"), LineClosed, 1),
            _ => (Palette.ButtonBg, Palette.ButtonBorder, 1),
        };
        var box = Widgets.Box(background, border, borderWidth, 6);
        var hover = (StyleBoxFlat)box.Duplicate();
        hover.BorderColor = Palette.GoldLight;
        button.AddThemeStyleboxOverride("normal", box);
        button.AddThemeStyleboxOverride("hover", hover);
        button.AddThemeStyleboxOverride("pressed", hover);
        button.AddThemeStyleboxOverride("disabled", box);
        var textColor = state switch
        {
            NodeState.Closed => Palette.Muted with { A = 0.45f },
            NodeState.Visited => Palette.Muted,
            NodeState.Choice or NodeState.Current => Palette.PrimaryText,
            _ => Palette.Text,
        };
        button.AddThemeColorOverride("font_disabled_color", textColor);
        button.AddThemeColorOverride("font_color", textColor);
        button.AddThemeColorOverride("font_hover_color", textColor);
        button.Disabled = state != NodeState.Choice;
        if (state == NodeState.Choice)
        {
            button.Pressed += () => OpenDetail(node);
        }

        AddChild(button);

        // エリートの敵は入場前に確認できる（M4-MAP-001・M4-ENEMY-002）。
        if (node.Kind == MapNodeKind.EliteBattle && node.Enemy is { } elite)
        {
            var name = Widgets.Label(EnemyRoster.NameOf(elite), 11, state == NodeState.Closed ? Palette.Muted with { A = 0.45f } : Palette.EnemyHp)
                .Place(center.X - 60, center.Y + (NodeHeight / 2) + 2, 120, 16);
            name.HorizontalAlignment = HorizontalAlignment.Center;
            AddChild(name);
        }

        if (state == NodeState.Current)
        {
            var here = Widgets.Label("現在地", 11, Palette.GoldLight).Place(center.X - 40, center.Y - (NodeHeight / 2) - 18, 80, 16);
            here.HorizontalAlignment = HorizontalAlignment.Center;
            AddChild(here);
        }
    }

    private void BuildLegend()
    {
        var text = _run.Phase == RunPhase.Map ? "光っているマスから次に進むマスを選ぶ" : "";
        var legend = Widgets.Label(text, 13, Palette.Muted).Place(0, 520, 1366, 20);
        legend.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(legend);
    }

    private void BuildHeroPanel()
    {
        var panel = Widgets.Panel(Widgets.Box(Palette.PanelBg, Palette.PanelBorder, radius: 8, margin: 14)).Place(24, 580, 1318, 160);
        var column = Widgets.Column(6);
        var title = Widgets.Row(16);
        title.AddChild(Widgets.Label($"英雄（{GameText.Style(_run.Hero.Style)}）", 16));
        title.AddChild(Widgets.Label($"HP {_run.Hp} / {RunState.MaxHp}", 15));
        title.AddChild(Widgets.Bar(_run.Hp, RunState.MaxHp, Palette.HeroHp, 200));
        column.AddChild(title);
        var deck = string.Join("・", _run.Deck.Select(c => CardCatalog.Get(c.Card).Name + (c.IsUpgraded ? "＋" : "")));
        column.AddChild(Widgets.Label($"デッキ　{deck}", 13, Palette.Muted));
        var bag = string.Join("・", _run.Bag.GroupBy(m => m.Color).OrderBy(g => g.Key).Select(g => $"{GameText.Color(g.Key)}{g.Count()}"));
        column.AddChild(Widgets.Label($"袋　{bag}", 13, Palette.Muted));
        column.AddChild(Widgets.Label($"撃破 {_run.Defeated}", 13, Palette.Muted));
        panel.AddChild(column);
        AddChild(panel);
    }

    /// <summary>ランの段階に応じた案内を重ねる。次のマスを選ぶ段階では何も重ねない。</summary>
    private void BuildOverlay()
    {
        switch (_run.Phase)
        {
            case RunPhase.Battle:
                AddBattleNotice();
                break;
            case RunPhase.Event when _run.Current is { } current && _run.Map.Get(current).Kind == MapNodeKind.KingsGate:
                AddArrivalNotice();
                break;
            case RunPhase.Event:
                AddEventNotice();
                break;
            case RunPhase.Ended:
                AddEndNotice();
                break;
        }
    }

    /// <summary>選べるマスの詳細。入るかやめるかを選ぶ。</summary>
    private void OpenDetail(MapNode node)
    {
        if (_acted)
        {
            return;
        }

        var modal = Modal.Create(420);
        modal.AddCenteredLabel($"{RowText(node.Id.Row)}　{GameText.NodeKind(node.Kind)}", 22, Palette.Gold);
        if (node.Kind == MapNodeKind.EliteBattle && node.Enemy is { } elite)
        {
            modal.AddCenteredLabel($"敵：{EnemyRoster.NameOf(elite)}", 15, Palette.Text);
        }

        var (cancel, confirm) = modal.AddActions("やめる", "このマスへ進む");
        cancel.Pressed += () =>
        {
            RemoveChild(modal);
            modal.QueueFree();
        };
        // 二重に押されても1回だけ進む。
        confirm.Pressed += () =>
        {
            if (_acted)
            {
                return;
            }

            _acted = true;
            cancel.Disabled = true;
            confirm.Disabled = true;
            _enter(node.Id);
        };
        AddChild(modal);
    }

    private void AddBattleNotice()
    {
        var encounter = _run.CurrentEncounter!;
        var node = _run.Map.Get(encounter.Node);
        var enemy = encounter.Enemy!.Value;
        var modal = Modal.Create(440);
        modal.AddCenteredLabel($"{RowText(node.Id.Row)}　{GameText.NodeKind(node.Kind)}", 22, Palette.Gold);
        modal.AddCenteredLabel($"{EnemyRoster.NameOf(enemy)}が立ちはだかる", 16, Palette.Text);
        if (EnemyCatalog.ForBattle(enemy).IsSubstitute)
        {
            modal.AddCenteredLabel($"この敵の行動は準備中のため、{EnemyCatalog.SootBladeSentry.Name}の行動で戦う", 12, Palette.Muted);
        }

        AddSingleAction(modal, "戦闘を始める", _startBattle);
        AddChild(modal);
    }

    private void AddEventNotice()
    {
        var node = _run.Map.Get(_run.Current!.Value);
        var modal = Modal.Create(420);
        modal.AddCenteredLabel($"{RowText(node.Id.Row)}　{GameText.NodeKind(node.Kind)}", 22, Palette.Gold);
        modal.AddCenteredLabel("準備中", 16, Palette.Muted);
        AddSingleAction(modal, "通過する", _passEvent);
        AddChild(modal);
    }

    private void AddArrivalNotice()
    {
        var modal = Modal.Create(460);
        modal.AddCenteredLabel($"{RowText(RunMap.LastRow)}　{GameText.NodeKind(MapNodeKind.KingsGate)}", 22, Palette.Gold);
        modal.AddCenteredLabel("王門の支度場に到達した", 16, Palette.Text);
        modal.AddCenteredLabel("王戦は準備中", 13, Palette.Muted);
        AddSingleAction(modal, "流派の選択へ戻る", _leave);
        AddChild(modal);
    }

    private void AddEndNotice()
    {
        var modal = Modal.Create(420);
        var (title, color) = _run.Outcome switch
        {
            RunOutcome.Victory => ("勝利", Palette.Gold),
            RunOutcome.Retired => ("ランをやめた", Palette.Muted),
            _ => ("敗北", Palette.Error),
        };
        modal.AddCenteredLabel(title, 32, color);
        modal.AddCenteredLabel($"撃破 {_run.Defeated}", 14, Palette.Text);
        AddSingleAction(modal, "流派の選択へ戻る", _leave);
        AddChild(modal);
    }

    /// <summary>案内に1つだけのボタンを足す。二重に押されても1回だけ呼ぶ。</summary>
    private void AddSingleAction(Modal modal, string text, Action action)
    {
        var button = Widgets.Button(text, primary: true);
        button.CustomMinimumSize = new Vector2(0, 40);
        button.Pressed += () =>
        {
            if (_acted)
            {
                return;
            }

            _acted = true;
            button.Disabled = true;
            action();
        };
        modal.Content.AddChild(button);
    }

    private NodeState StateOf(MapNodeId id)
    {
        if (_run.Current == id)
        {
            return NodeState.Current;
        }

        if (_run.Route.Contains(id))
        {
            return NodeState.Visited;
        }

        if (_run.Choices.Any(n => n.Id == id))
        {
            return NodeState.Choice;
        }

        return _run.IsClosed(id) ? NodeState.Closed : NodeState.Ahead;
    }

    /// <summary>接続線の色と太さ：通った線は金、今選べる線は明るく、閉じたマスへの線は暗く。</summary>
    private (Color Color, float Width) LineStyle(MapNodeId from, MapNodeId to)
    {
        var fromIndex = IndexOf(_run.Route, from);
        if (fromIndex >= 0 && fromIndex + 1 < _run.Route.Count && _run.Route[fromIndex + 1] == to)
        {
            return (Palette.Gold, 4);
        }

        if (_run.IsClosed(from) || _run.IsClosed(to) || (fromIndex >= 0 && _run.Current != from))
        {
            return (LineClosed, 2);
        }

        return _run.Current == from && StateOf(to) == NodeState.Choice ? (Palette.GoldLight, 3) : (LineOpen, 2);
    }

    private static int IndexOf(IReadOnlyList<MapNodeId> route, MapNodeId id)
    {
        for (var i = 0; i < route.Count; i++)
        {
            if (route[i] == id)
            {
                return i;
            }
        }

        return -1;
    }

    /// <summary>マスの中心。行ごとに横へ並べ、同じ行の枝は縦に中央をそろえて並べる。</summary>
    private Vector2 Center(MapNodeId id)
    {
        var lanes = _run.Map.Nodes.Count(n => n.Id.Row == id.Row);
        var laneGap = lanes == 3 ? 120f : 140f;
        var y = MapCenterY + ((id.Lane - ((lanes - 1) / 2f)) * laneGap);
        return new Vector2(FirstColumnX + ((id.Row - 1) * ColumnStep), y);
    }

    private static string RowText(int row) => row > RunMap.LastRow ? "王戦" : $"{row:00}";

    /// <summary>マスに書く文字：番号と種類（王戦は「王戦」だけ）。</summary>
    private static string NodeText(MapNode node) => node.Id.Row > RunMap.LastRow ? RowText(node.Id.Row) : $"{RowText(node.Id.Row)}\n{GameText.NodeKind(node.Kind)}";
}
