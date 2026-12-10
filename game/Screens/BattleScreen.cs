using Godot;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Game.Media;
using ThroneOfSuccession.Game.Text;
using ThroneOfSuccession.Game.Ui;
using Side = ThroneOfSuccession.Core.Combat.Side;

namespace ThroneOfSuccession.Game.Screens;

/// <summary>
/// 英雄と敵1体の戦闘画面（M4-UI-001 の一部）。戦闘の進め役（<see cref="BattleSession"/>）を1つ持ち、操作のたびに表示を状態から描き直す。
/// ルールの判断（使えるか・どの支払いが合法か・保存できるか・敵が何をするか）は core に聞き、ここでは表示と入力だけを扱う。
/// 配置は承認済みモック（戦闘）の 1366×768 の座標に合わせ、刻印は出さない。
/// </summary>
public partial class BattleScreen : Control
{
    /// <summary>敵の行動1つごとの間合い（秒）。敵の行動を1つずつ見せるため。</summary>
    private const double EnemyStepSeconds = 0.7;

    private BattleSession _session = null!;
    private EnemyDefinition _enemy = null!;
    private CardStyle _style;
    private int _heroMaxHp;
    private Control _board = null!;
    private SoundPlayer _sound = null!;
    private Modal? _modal;
    private LogDialog? _logDialog;
    private DevPanel? _devPanel;
    private Action<Battle> _finished = _ => { };
    private Action _abandon = () => { };
    private Action _suspend = () => { };
    private bool _battleEndNotified;
    private bool _left;
    private bool _renderQueued;
    private bool _enemyRunning;
    private string? _enemyError;

    /// <param name="hero">英雄の戦闘開始時の条件（ランの今のHP・デッキ・恒久袋から作ったもの）。</param>
    /// <param name="heroMaxHp">英雄の最大HP（HPのバーの表示に使う）。</param>
    /// <param name="style">英雄の流派。</param>
    /// <param name="enemy">戦う敵。</param>
    /// <param name="seed">戦闘の乱数の種。</param>
    /// <param name="finished">決着の表示から先へ進むときに、決着した戦闘で呼ぶ。</param>
    /// <param name="abandon">ランをやめる（リタイア）と決めたときに呼ぶ：ラン中メニューのリタイア、または敵の進行でエラーが出て戦闘を続けられないときの「ランをやめる」。</param>
    /// <param name="suspend">ラン中メニューで中断を確定したときに呼ぶ（戦闘の途中は保存しないので、再開は戦闘開始前から）。</param>
    public static BattleScreen Create(
        CombatantSetup hero,
        int heroMaxHp,
        CardStyle style,
        EnemyDefinition enemy,
        ulong seed,
        Action<Battle> finished,
        Action abandon,
        Action suspend)
    {
        var screen = new BattleScreen
        {
            _session = new BattleSession(hero, enemy.Setup, enemy.Strategy, seed),
            _enemy = enemy,
            _style = style,
            _heroMaxHp = heroMaxHp,
            _finished = finished,
            _abandon = abandon,
            _suspend = suspend,
        };
        screen.SetAnchorsPreset(LayoutPreset.FullRect);
        screen._board = new Control { MouseFilter = MouseFilterEnum.Ignore };
        screen._board.SetAnchorsPreset(LayoutPreset.FullRect);
        screen.AddChild(screen._board);
        screen._sound = new SoundPlayer();
        screen.AddChild(screen._sound);
        // 開発用パネルは開発ビルド（エディタからの実行・デバッグ書き出し）でだけ作る。
        if (OS.IsDebugBuild())
        {
            screen._devPanel = DevPanel.Create();
            screen.AddChild(screen._devPanel);
        }

        screen.Render();
        return screen;
    }

    private Battle Battle => _session.Battle;

    /// <summary>
    /// 英雄の操作（カード・ターン終了）を受け付けるか。画面の上に別の画面が開いている間・敵ターンの進行中・敵の進行のエラー後・決着後・英雄の手番でない間は受け付けない。
    /// 進め役の側でも手番と合法性を確かめるので、ここをすり抜けた二重の入力も二重には解決されない。
    /// </summary>
    private bool AcceptsHeroInput =>
        _modal is null && _logDialog is null && !_enemyRunning && _enemyError is null && !Battle.IsOver && Battle.ActiveSide == Side.Hero;

    public override void _Ready() => _sound.PlayBgm(AssetIds.BattleBgm);

    public override void _UnhandledInput(InputEvent @event)
    {
        if (_devPanel is not null && @event is InputEventKey { Pressed: true, Echo: false, Keycode: Key.F3 })
        {
            _devPanel.Visible = !_devPanel.Visible;
            GetViewport().SetInputAsHandled();
        }
    }

    /// <summary>描き直しを次のフレームの頭に1回だけ行う（押されたボタンを、その処理中に解放しない）。</summary>
    private void QueueRender()
    {
        if (_renderQueued)
        {
            return;
        }

        _renderQueued = true;
        Callable.From(() =>
        {
            _renderQueued = false;
            if (IsInstanceValid(this))
            {
                Render();
            }
        }).CallDeferred();
    }

    private void Render()
    {
        Widgets.ClearChildren(_board);
        RenderHeader();
        RenderEnemy();
        RenderEnemyMana();
        RenderPendingEffects();
        RenderManaTray();
        RenderBag();
        RenderHero();
        RenderHand();
        RenderEndTurn();
        RenderLogButton();
        RenderMenuButton();
        RenderEnemyError();
        RenderResult();
        _devPanel?.Refresh(_session, SideName);
    }

    private void RenderHeader()
    {
        var header = Widgets.Column(2).Place(24, 14, 260, 80);
        header.AddChild(Widgets.Label("THRONE OF SUCCESSION", 10, Palette.Gold));
        header.AddChild(Widgets.Label($"ターン {_session.Turn}", 25));
        header.AddChild(Widgets.Label($"乱数の種 {_session.Seed}", 11, Palette.Muted));
        _board.AddChild(header);

        var (text, color) = Battle.Winner switch
        {
            Side.Hero => ("勝利", Palette.Gold),
            Side.Enemy => ("敗北", Palette.Error),
            _ => Battle.ActiveSide == Side.Hero ? ("あなたの手番", Palette.BarrierText) : ("敵の手番", Palette.EnemyHp),
        };
        var indicator = Widgets.Panel(Widgets.Box(Palette.PanelBg, Palette.PanelBorder)).Place(1221, 496, 121, 30);
        var label = Widgets.Label(text, 13, color);
        label.HorizontalAlignment = HorizontalAlignment.Center;
        label.VerticalAlignment = VerticalAlignment.Center;
        indicator.AddChild(label);
        _board.AddChild(indicator);
    }

    private void RenderEnemy()
    {
        var enemy = Battle.Enemy;
        var top = Widgets.Column(2).Place(323, 18, 720, 80);
        var title = Widgets.Row(10);
        var name = Widgets.Label(_enemy.Name, 21);
        name.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        title.AddChild(name);
        title.AddChild(Widgets.Label($"HP {enemy.Hp} / {_enemy.Setup.Hp}", 15));
        top.AddChild(title);
        top.AddChild(Widgets.Bar(enemy.Hp, _enemy.Setup.Hp, Palette.EnemyHp, 720));
        var barrier = Widgets.Label($"バリア {enemy.Barrier}", 14, Palette.BarrierText);
        barrier.HorizontalAlignment = HorizontalAlignment.Right;
        top.AddChild(barrier);
        _board.AddChild(top);

        // 使えるもの（コストの玉＋名前と効果の文）。モックの公開行動の並びに合わせ、中央に寄せる。
        // 王の手札のカードは名前を添え、敵の手番の間は使用済みを暗くする（固有行動は何度でも使えるので暗くならない。
        // 英雄の手番の間、敵の使用済みは前の敵ターンのものなので出さない）。
        const float width = 164;
        const float gap = 10;
        var playables = enemy.Playables;
        var left = 683 - (playables.Count * width + (playables.Count - 1) * gap) / 2;
        for (var i = 0; i < playables.Count; i++)
        {
            var playable = playables[i];
            var box = Widgets.Panel(Widgets.Box(Palette.PanelBg, Palette.PanelBorder, margin: 8)).Place(left + i * (width + gap), 104, width, 56);
            if (Battle.ActiveSide == Side.Enemy && enemy.IsUsed(playable.Key))
            {
                box.Modulate = new Color(1, 1, 1, 0.4f);
            }

            var row = Widgets.Row(6);
            var text = Widgets.Column(0);
            text.SizeFlagsHorizontal = SizeFlags.ExpandFill;
            text.SizeFlagsVertical = SizeFlags.ShrinkCenter;
            if (playable is CardInstance card)
            {
                text.AddChild(Widgets.Label(card.Name, 13));
                text.AddChild(Widgets.WrappedLabel(PlayableText.Describe(card), 10, Palette.Muted));
            }
            else
            {
                text.AddChild(Widgets.Label(PlayableText.Describe(playable), 13));
            }

            row.AddChild(text);
            foreach (var slot in playable.Cost)
            {
                var orb = ManaOrb.ForSlot(slot, 15);
                orb.SizeFlagsVertical = SizeFlags.ShrinkCenter;
                row.AddChild(orb);
            }

            box.AddChild(row);
            _board.AddChild(box);
        }

        RenderEnemyTraits();

        var portrait = ArtView.Create(AssetIds.Portrait(_enemy.Id), $"{_enemy.Name}\n（立ち絵）").Place(566, 168, 234, 296);
        _board.AddChild(portrait);
    }

    /// <summary>
    /// 敵の特性（王の号令など）と、その今の状態。状態は敵の手番の間だけ出す（英雄の手番の間、敵の履歴は前の敵ターンのもの）。
    /// </summary>
    private void RenderEnemyTraits()
    {
        var enemy = Battle.Enemy;
        if (enemy.Traits.Count == 0)
        {
            return;
        }

        var panel = Widgets.Panel(Widgets.Box(new Color("#121a24c4"), new Color("#7b6c48"), radius: 7, margin: 10)).Place(323, 172, 230, 96);
        var column = Widgets.Column(3);
        foreach (var trait in enemy.Traits)
        {
            column.AddChild(Widgets.Label($"特性「{TraitText.Name(trait)}」", 13, Palette.Gold));
            column.AddChild(Widgets.WrappedLabel(TraitText.Describe(trait), 11));
            if (!Battle.IsOver && Battle.ActiveSide == Side.Enemy && TraitText.State(trait, enemy) is { } state)
            {
                column.AddChild(Widgets.Label($"状態：{state}", 11, Palette.BarrierText));
            }
        }

        panel.AddChild(column);
        _board.AddChild(panel);
    }

    /// <summary>右上の敵マナ欄（当ターン・持越・抽選順）。待機効果パネルの上、敵HPバーより右に置く。</summary>
    private void RenderEnemyMana() => _board.AddChild(EnemyManaPanel.Create(_session).Place(1124, 12, 218, EnemyManaPanelHeight));

    private const float EnemyManaPanelHeight = 218;

    private void RenderPendingEffects()
    {
        var panel = Widgets.Panel(Widgets.Box(new Color("#121a24c4"), new Color("#465363"), radius: 7, margin: 10)).Place(1124, 12 + EnemyManaPanelHeight + 6, 218, 132);
        var column = Widgets.Column(4);
        column.AddChild(Widgets.Label("待機効果", 13, Palette.Gold));
        foreach (var (side, title) in new[] { (Side.Hero, "英雄"), (Side.Enemy, _enemy.Name) })
        {
            column.AddChild(Widgets.Label(title, 11, Palette.Muted));
            var effects = Battle.Get(side).PendingEffects;
            if (effects.Count == 0)
            {
                column.AddChild(Widgets.Label("　なし", 12, Palette.Muted));
            }

            foreach (var effect in effects)
            {
                column.AddChild(Widgets.WrappedLabel($"　{PendingEffectText.Describe(effect)}", 12));
            }
        }

        panel.AddChild(column);
        _board.AddChild(panel);
    }

    /// <summary>使えるマナ（持ち越し分は角型枠）とプール。英雄の手番でなければ、使えるマナは空。</summary>
    private void RenderManaTray()
    {
        var hero = Battle.Hero;
        var center = new CenterContainer { MouseFilter = MouseFilterEnum.Ignore }.Place(0, 472, 1366, 62);
        var tray = Widgets.Panel(Widgets.Box(new Color("#1b2634ee"), new Color("#7b6c48"), radius: 8, margin: 6));
        var row = Widgets.Row(16);

        var available = Widgets.Column(3);
        available.AddChild(Widgets.Label("使えるマナ", 11, Palette.Muted));
        var orbs = Widgets.Row(5);
        foreach (var mana in hero.AvailableMana)
        {
            orbs.AddChild(ManaOrb.ForMana(mana, 28));
        }

        if (hero.AvailableMana.Count == 0)
        {
            orbs.AddChild(Widgets.Label("—", 14, Palette.Muted));
        }

        available.AddChild(orbs);
        row.AddChild(available);
        row.AddChild(new VSeparator());

        // プールは自ターンを終えるときに保存したマナ。次の自ターン開始で持ち越し分として使えるマナに移る。
        var pool = Widgets.Column(3);
        pool.AddChild(Widgets.Label("プール", 11, Palette.Muted));
        var slots = Widgets.Row(5);
        foreach (var mana in hero.Pool)
        {
            slots.AddChild(ManaOrb.ForMana(mana with { IsCarried = true }, 23));
        }

        for (var i = hero.Pool.Count; i < hero.MaxPoolSize; i++)
        {
            slots.AddChild(ManaOrb.EmptySlot(23, carriedFrame: true));
        }

        pool.AddChild(slots);
        row.AddChild(pool);

        tray.AddChild(row);
        center.AddChild(tray);
        _board.AddChild(center);
    }

    /// <summary>英雄の袋：色ごとの残数（引き済みは中抜き）と合計。将来の順は出さない（M4-BAT-002）。</summary>
    private void RenderBag()
    {
        var bag = Battle.Hero.Bag;
        var panel = Widgets.Panel(Widgets.Box(new Color("#101823b8"), new Color("#3a4558"), radius: 8, margin: 8)).Place(24, 472, 200, 124);
        var column = Widgets.Column(6);
        var header = Widgets.Row();
        var title = Widgets.Label("袋", 11, Palette.Muted);
        title.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        header.AddChild(title);
        header.AddChild(Widgets.Label($"{bag.RemainingCount} / {bag.RefillComposition.Count}", 13, Palette.Muted));
        column.AddChild(header);

        foreach (var color in new[] { ManaColor.Red, ManaColor.Blue, ManaColor.Yellow })
        {
            var total = bag.RefillComposition.Count(c => c == color);
            var remaining = bag.CountOf(color);
            var row = Widgets.Row();
            var orbs = Widgets.Row(5);
            orbs.SizeFlagsHorizontal = SizeFlags.ExpandFill;
            for (var i = 0; i < total; i++)
            {
                orbs.AddChild(ManaOrb.ForBag(color, 20, drawn: i >= remaining));
            }

            row.AddChild(orbs);
            row.AddChild(Widgets.Label(remaining.ToString(), 13, Palette.Muted));
            column.AddChild(row);
        }

        panel.AddChild(column);
        _board.AddChild(panel);
    }

    private void RenderHero()
    {
        var hero = Battle.Hero;
        var row = Widgets.Row(9).Place(24, 636, 260, 70);
        var avatar = ArtView.Placeholder("肖像");
        avatar.CustomMinimumSize = new Vector2(42, 42);
        avatar.SizeFlagsVertical = SizeFlags.ShrinkBegin;
        row.AddChild(avatar);

        var info = Widgets.Column(3);
        info.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        var title = Widgets.Row();
        var name = Widgets.Label($"英雄（{GameText.Style(_style)}）", 14);
        name.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        title.AddChild(name);
        title.AddChild(Widgets.Label($"HP {hero.Hp} / {_heroMaxHp}", 12, Palette.Muted));
        info.AddChild(title);
        info.AddChild(Widgets.Bar(hero.Hp, _heroMaxHp, Palette.HeroHp, 200));
        info.AddChild(Widgets.Label($"バリア {hero.Barrier}", 13, Palette.BarrierText));
        row.AddChild(info);
        _board.AddChild(row);
    }

    private void RenderHand()
    {
        var hero = Battle.Hero;
        for (var i = 0; i < hero.Playables.Count; i++)
        {
            var card = (CardInstance)hero.Playables[i];
            // 使えるかは合法な支払いがあるか（使用済み・同名の待機効果・マナの不足は core が判定する）。
            var playable = AcceptsHeroInput && PaymentOptions.For(Battle, card.Key).Count > 0;
            var view = CardView.Create(card, hero.IsUsed(card.Key), playable).Place(362 + i * 134, 542, 126, 189);
            view.Pressed += () => OpenPlayDialog(card);
            _board.AddChild(view);
        }
    }

    private void RenderEndTurn()
    {
        var button = Widgets.Button("ターン終了 →", primary: true, fontSize: 16).Place(1142, 683, 200, 49);
        button.Disabled = !AcceptsHeroInput;
        button.Pressed += OnEndTurnPressed;
        _board.AddChild(button);
    }

    private void OpenPlayDialog(CardInstance card)
    {
        if (!AcceptsHeroInput)
        {
            return;
        }

        var options = PaymentOptions.For(Battle, card.Key);
        if (options.Count == 0)
        {
            return;
        }

        OpenModal(PlayDialog.Create(card, new PaymentSelection(card.Key, options), onUse: PlayHero, onCancel: CloseModal));
    }

    private void PlayHero(PlayRequest request)
    {
        CloseModal();
        if (_session.TryPlayHero(request))
        {
            _sound.PlaySe(AssetIds.CardPlayedSe);
        }
        else
        {
            // 画面の作った要求が受け付けられないのは、画面と状態がずれたとき。状態は変わっていないので描き直すだけにする。
            GD.PushWarning($"カードを使えませんでした：{request}");
        }

        OnStateChanged();
    }

    private void OnEndTurnPressed()
    {
        if (!AcceptsHeroInput)
        {
            return;
        }

        var selection = PoolSaveSelection.Create(Battle);
        if (!selection.IsNeeded)
        {
            EndHeroTurn([]);
            return;
        }

        OpenModal(SaveDialog.Create(selection, onConfirm: EndHeroTurn, onCancel: CloseModal));
    }

    private void EndHeroTurn(IReadOnlyList<ManaId> saved)
    {
        CloseModal();
        if (_session.TryEndHeroTurn(saved))
        {
            _sound.PlaySe(AssetIds.TurnEndedSe);
        }
        else
        {
            GD.PushWarning($"ターンを終えられませんでした：保存 {string.Join(",", saved)}");
        }

        OnStateChanged();
    }

    /// <summary>戦闘の状態が変わった後の共通の処理。決着したら知らせ、敵の手番になったら敵ターンを進める。</summary>
    private void OnStateChanged()
    {
        QueueRender();
        if (Battle.IsOver && !_battleEndNotified)
        {
            _battleEndNotified = true;
            _sound.PlaySe(AssetIds.BattleEndedSe);
        }

        if (!Battle.IsOver && Battle.ActiveSide == Side.Enemy && !_enemyRunning && _enemyError is null)
        {
            RunEnemyTurn();
        }
    }

    /// <summary>
    /// 敵ターンを、間合いを取りながら1つずつ進める（敵が何をするかは進め役と敵の選び方が決める）。進行中は英雄の入力を止める。
    /// 進行で例外が出たら（使用回数の上限など）黙って止めず、エラーを表示してログと開発用パネルは見られるままにする。
    /// </summary>
    private async void RunEnemyTurn()
    {
        _enemyRunning = true;
        QueueRender();
        try
        {
            while (!Battle.IsOver && Battle.ActiveSide == Side.Enemy)
            {
                await ToSignal(GetTree().CreateTimer(EnemyStepSeconds), SceneTreeTimer.SignalName.Timeout);
                // 待つ間に画面が閉じられた（ランをやめたなど）なら、もう進めない。
                if (!IsInstanceValid(this) || !IsInsideTree())
                {
                    return;
                }

                if (_session.StepEnemy() is EnemyPlayed)
                {
                    _sound.PlaySe(AssetIds.EnemyActedSe);
                }

                QueueRender();
            }
        }
        catch (Exception e)
        {
            // async void の例外は呼び出し元に届かないので、ここで表示と調査用のログに分けて残す。
            _enemyError = e.Message;
            GD.PushError($"敵の進行でエラー：{e}");
        }

        _enemyRunning = false;
        OnStateChanged();
    }

    private string SideName(Side side) => side == Side.Hero ? "英雄" : _enemy.Name;

    /// <summary>戦闘ログの入口。敵ターンの進行中・エラー後・決着後も開ける。</summary>
    private void RenderLogButton()
    {
        var button = Widgets.Button("戦闘ログ", fontSize: 12).Place(1257, 413, 85, 33);
        button.Pressed += OpenLog;
        _board.AddChild(button);
    }

    /// <summary>
    /// ラン中メニューのボタン。英雄の操作を受け付ける間か、敵の進行のエラーで止まっている間だけ開ける
    /// （敵ターンの進行中・決着後・別の画面を開いている間は開かない）。
    /// </summary>
    private void RenderMenuButton()
    {
        var button = Widgets.Button("メニュー", fontSize: 12).Place(1257, 372, 85, 33);
        button.Disabled = !(AcceptsHeroInput || (_enemyError is not null && _modal is null && _logDialog is null)) || _left;
        button.Pressed += OpenMenu;
        _board.AddChild(button);
    }

    private void OpenMenu()
    {
        if (_modal is not null || _left)
        {
            return;
        }

        OpenModal(RunMenu.Create(onResume: CloseModal, onSuspend: () => Leave(_suspend), onRetire: () => Leave(_abandon)));
    }

    private void OpenRetireConfirm()
    {
        if (_modal is not null || _left)
        {
            return;
        }

        OpenModal(RunMenu.CreateRetireConfirm(onCancel: CloseModal, onRetire: () => Leave(_abandon)));
    }

    private void OpenLog()
    {
        if (_logDialog is not null)
        {
            return;
        }

        _logDialog = LogDialog.Create(_session.Log, SideName, onClose: CloseLog);
        AddChild(_logDialog);
        QueueRender();
    }

    private void CloseLog()
    {
        if (_logDialog is null)
        {
            return;
        }

        _logDialog.Hide();
        _logDialog.QueueFree();
        _logDialog = null;
        QueueRender();
    }

    /// <summary>決着の表示。暗幕で戦闘の画面を止め、先へ進む（勝てばマップへ、負ければランの終わりへ）かログを選べる。</summary>
    private void RenderResult()
    {
        if (Battle.Winner is not { } winner)
        {
            return;
        }

        var result = Modal.Create(380);
        var won = winner == Side.Hero;
        result.AddCenteredLabel(won ? "勝利" : "敗北", 36, won ? Palette.Gold : Palette.Error);
        result.AddCenteredLabel(won ? $"{_enemy.Name}を倒した" : $"{_enemy.Name}に倒された", 14, Palette.Text);
        result.AddCenteredLabel($"ターン {_session.Turn}　乱数の種 {_session.Seed}", 12, Palette.Muted);
        var next = Widgets.Button(won ? "マップへ戻る" : "ランを終える", primary: true);
        next.CustomMinimumSize = new Vector2(0, 40);
        // 結果の反映と画面の切り替えは1回だけにする（二重に押されても、描き直した後に押されても2回反映しない）。
        next.Pressed += () =>
        {
            next.Disabled = true;
            Leave(() => _finished(Battle));
        };
        result.Content.AddChild(next);
        var log = Widgets.Button("戦闘ログを見る", fontSize: 13);
        log.Pressed += OpenLog;
        result.Content.AddChild(log);
        _board.AddChild(result);
    }

    private void RenderEnemyError()
    {
        if (_enemyError is null)
        {
            return;
        }

        var banner = Widgets.Panel(Widgets.Box(new Color("#3a1f22f0"), Palette.Error, radius: 6, margin: 10)).Place(383, 404, 600, 60);
        var row = Widgets.Row(12);
        var message = Widgets.WrappedLabel($"敵の進行でエラー：{_enemyError}", 13, Palette.Error);
        message.SizeFlagsHorizontal = SizeFlags.ExpandFill;
        row.AddChild(message);
        var back = Widgets.Button("ランをやめる", fontSize: 13);
        // 実質リタイア（結果はリタイア扱い・保存は消える）なので、ラン中メニューのリタイアと同じ確認を通す。
        back.Pressed += OpenRetireConfirm;
        row.AddChild(back);
        banner.AddChild(row);
        _board.AddChild(banner);
    }

    /// <summary>戦闘の画面から出る通知（決着の反映・ランをやめる）を、この画面で1回だけ行う。</summary>
    private void Leave(Action notify)
    {
        if (_left)
        {
            return;
        }

        _left = true;
        notify();
    }

    private void OpenModal(Modal modal)
    {
        _modal = modal;
        AddChild(modal);
        QueueRender();
    }

    /// <summary>開いている画面を閉じる。押されたボタンの処理中でも安全なよう、解放はフレームの終わりに任せ、すぐ隠して入力を止める。</summary>
    private void CloseModal()
    {
        if (_modal is null)
        {
            return;
        }

        _modal.Hide();
        _modal.QueueFree();
        _modal = null;
        QueueRender();
    }
}
