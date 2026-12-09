using Godot;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Run;
using ThroneOfSuccession.Game.Media;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// ランの結果画面（M4-RUN-003）：結果・終了地点・英雄（名前・立ち絵・流派・終了時HP）・最終到達マス・撃破数・プレイ時間・
/// 最終デッキ・控え・恒久袋・刻印を文字の一覧で出す。値は終わったランの状態（<see cref="RunState"/>）から読むだけで、戦闘内の一時変化は含まない。
/// 「タイトルへ戻る」「新しいランを始める」は追加確認なしで呼ぶ。中断・再開の操作は置かない。
/// </summary>
public partial class ResultScreen : Control
{
    private RunState _run = null!;
    private Action _toTitle = () => { };
    private Action _newRun = () => { };
    private bool _acted;

    /// <param name="run">終わったラン。</param>
    /// <param name="toTitle">「タイトルへ戻る」を押したときに呼ぶ。</param>
    /// <param name="newRun">「新しいランを始める」を押したときに呼ぶ。</param>
    /// <exception cref="ArgumentException">ランが終わっていない場合。</exception>
    public static ResultScreen Create(RunState run, Action toTitle, Action newRun)
    {
        ArgumentNullException.ThrowIfNull(run);
        if (run.Outcome is null)
        {
            throw new ArgumentException("ランが終わっていません。", nameof(run));
        }

        var screen = new ResultScreen { _run = run, _toTitle = toTitle, _newRun = newRun };
        screen.SetAnchorsPreset(LayoutPreset.FullRect);
        screen.Build();
        return screen;
    }

    private void Build()
    {
        var outcome = _run.Outcome!.Value;
        var header = Widgets.Column(2).Place(24, 14, 400, 70);
        header.AddChild(Widgets.Label("THRONE OF SUCCESSION", 10, Palette.Gold));
        header.AddChild(Widgets.Label("ランの結果", 25));
        AddChild(header);

        var color = outcome switch
        {
            RunOutcome.Victory => Palette.Gold,
            RunOutcome.Retired => Palette.Muted,
            _ => Palette.Error,
        };
        var title = Widgets.Label(GameText.Outcome(outcome), 40, color).Place(0, 70, 1366, 60);
        title.HorizontalAlignment = HorizontalAlignment.Center;
        AddChild(title);

        var hero = _run.Hero;
        AddChild(ArtView.Create(AssetIds.HeroPortrait(hero.Appearance), $"{hero.Name}\n（立ち絵）").Place(120, 160, 234, 296));

        var panel = Widgets.Panel(Widgets.Box(Palette.PanelBg, Palette.PanelBorder, radius: 8, margin: 18)).Place(390, 150, 856, 470);
        var grid = new GridContainer { Columns = 2, MouseFilter = MouseFilterEnum.Ignore };
        grid.AddThemeConstantOverride("h_separation", 24);
        grid.AddThemeConstantOverride("v_separation", 10);
        foreach (var (label, value) in Rows(outcome))
        {
            grid.AddChild(Widgets.Label(label, 14, Palette.Muted));
            var text = Widgets.WrappedLabel(value, 15);
            text.SizeFlagsHorizontal = SizeFlags.ExpandFill;
            grid.AddChild(text);
        }

        panel.AddChild(grid);
        AddChild(panel);

        var toTitle = Widgets.Button("タイトルへ戻る", fontSize: 16).Place(453, 650, 220, 50);
        var newRun = Widgets.Button("新しいランを始める", primary: true, fontSize: 16).Place(693, 650, 220, 50);
        AddAction(toTitle, newRun, _toTitle);
        AddAction(newRun, toTitle, _newRun);
        AddChild(toTitle);
        AddChild(newRun);
    }

    /// <summary>一覧の行（項目名と値）。</summary>
    private IEnumerable<(string Label, string Value)> Rows(RunOutcome outcome)
    {
        var hero = _run.Hero;
        yield return ("結果", GameText.Outcome(outcome));
        yield return ("終了地点", EndPoint());
        yield return ("英雄", $"{hero.Name}（{GameText.Style(hero.Style)}）");
        yield return ("終了時HP", $"{_run.Hp} / {RunState.MaxHp}");
        yield return ("最終到達マス", ReachedRow());
        yield return ("撃破数", $"{_run.Defeated}");
        yield return ("プレイ時間", GameText.PlayTime(_run.PlayTime));
        yield return ("デッキ", Cards(_run.Deck));
        yield return ("控え", Cards(_run.Reserve));
        yield return ("恒久マナ袋", Bag());
        yield return ("刻印", InscriptionText.Describe(_run.Inscription));
    }

    /// <summary>終了地点：マスの番号と種類（戦闘のマスなら敵の名前も）。どのマスにも入っていなければ出発前。</summary>
    private string EndPoint()
    {
        if (_run.Current is not { } current)
        {
            return "出発前";
        }

        var node = _run.Map.Get(current);
        var place = current.Row > RunMap.LastRow ? GameText.NodeKind(node.Kind) : $"{GameText.Row(current.Row)} {GameText.NodeKind(node.Kind)}";
        return _run.CurrentEncounter?.Enemy is { } enemy ? $"{place}（{EnemyRoster.NameOf(enemy)}）" : place;
    }

    /// <summary>最終到達マス：マップ画面の進行と同じ「08 / 13」の形（王戦のマスは「王戦」）。</summary>
    private string ReachedRow() => _run.Current switch
    {
        null => "出発前",
        { Row: > RunMap.LastRow } current => GameText.Row(current.Row),
        { } current => $"{GameText.Row(current.Row)} / {RunMap.LastRow}",
    };

    private static string Cards(IReadOnlyList<RunCard> cards)
    {
        var text = string.Join("・", cards.Select(c => CardCatalog.Get(c.Card).Name + (c.IsUpgraded ? "＋" : "")));
        return text.Length == 0 ? "なし" : text;
    }

    private string Bag()
    {
        var text = string.Join("・", _run.Bag.GroupBy(m => m.Color).OrderBy(g => g.Key).Select(g => $"{GameText.Color(g.Key)}{g.Count()}"));
        return text.Length == 0 ? "なし" : text;
    }

    /// <summary>遷移のボタン。二重に押されても、もう一方と合わせて1回だけ呼ぶ。</summary>
    private void AddAction(Button button, Button other, Action action) =>
        button.Pressed += () =>
        {
            if (_acted)
            {
                return;
            }

            _acted = true;
            button.Disabled = true;
            other.Disabled = true;
            action();
        };
}
