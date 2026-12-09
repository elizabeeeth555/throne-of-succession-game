using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 戦闘1回の進め役（M4-BAT-001 交互ターン、M4-UI-001「不正な多重入力で二重解決させない」「戦闘ログ閲覧入口」）
public class BattleSessionTests
{
    private const ulong Seed = 12345;

    private static readonly EnemyAction EnemyRedDamage6 =
        new(new EnemyActionId("test_enemy.red_damage6"), CardKind.Attack, [CostSlot.Red], new DamageAndBarrierEffect(6, 0));

    private static readonly ManaColor[] AllRed = [.. Enumerable.Repeat(ManaColor.Red, 9)];

    /// <summary>英雄はテスト用の手札で、袋が赤だけなので毎ターン赤3個を引く。</summary>
    private static CombatantSetup Hero(IReadOnlyList<Playable>? hand = null, int hp = CombatTestSupport.Hp) =>
        new(hp, hand ?? Hand(), AllRed, CombatTestSupport.DrawCount, CombatTestSupport.MaxPoolSize);

    /// <summary>敵は赤1で6ダメージの固有行動だけを持ち、袋が赤だけなので毎ターン赤1個を引いて1回使う。</summary>
    private static CombatantSetup Enemy(int hp = CombatTestSupport.Hp) =>
        new(hp, [EnemyRedDamage6], [ManaColor.Red], DrawCount: 1, MaxPoolSize: 0);

    private static BattleSession Create(CombatantSetup? hero = null, CombatantSetup? enemy = null, IEnemyStrategy? strategy = null) =>
        new(hero ?? Hero(), enemy ?? Enemy(), strategy ?? new FirstLegalStrategy(), Seed);

    private static PlayRequest RedCard(BattleSession session) =>
        new(Red1Damage6.Id, [session.Battle.Hero.AvailableMana.First(m => m.Color == ManaColor.Red).Id]);

    [Fact]
    public void 種から戦闘を始め英雄の1ターン目の開始を記録する()
    {
        var session = Create();

        Assert.Equal(Seed, session.Seed);
        Assert.Equal(1, session.Turn);
        Assert.Equal(Side.Hero, session.Battle.ActiveSide);
        var started = Assert.IsType<TurnStartedEntry>(Assert.Single(session.Log));
        Assert.Equal(Side.Hero, started.Side);
        Assert.Equal(1, started.Turn);
        Assert.Empty(started.Carried);
        Assert.Equal(session.Battle.Hero.AvailableMana, started.Drawn);
    }

    [Fact]
    public void 同じ種なら同じマナを引く()
    {
        var mixed = new CombatantSetup(CombatTestSupport.Hp, Hand(), CombatTestSupport.StandardBag, CombatTestSupport.DrawCount, CombatTestSupport.MaxPoolSize);

        var first = new BattleSession(mixed, Enemy(), new FirstLegalStrategy(), Seed);
        var second = new BattleSession(mixed, Enemy(), new FirstLegalStrategy(), Seed);

        Assert.Equal(first.Battle.Hero.AvailableMana, second.Battle.Hero.AvailableMana);
    }

    /// <summary>使うたびにバリア1を得る特性。</summary>
    private sealed class BarrierOnPlayTrait : ICombatantTrait
    {
        public void OnAfterPlay(Usage usage, TraitContext context) => context.GainBarrier(1);
    }

    [Fact]
    public void 使用の後に特性が誘発したら使用の記録の次に誘発を記録する()
    {
        var trait = new BarrierOnPlayTrait();
        var session = Create(hero: Hero() with { Traits = [trait] });

        Assert.True(session.TryPlayHero(RedCard(session)));

        var entries = session.Log.Skip(1).ToArray();
        Assert.IsType<PlayedEntry>(entries[0]);
        Assert.Equal(new TraitTriggeredEntry(Side.Hero, trait), entries[1]);
        Assert.Contains(new VitalsChangedEntry(Side.Hero, CombatTestSupport.Hp, CombatTestSupport.Hp, 0, 1), entries);
    }

    [Fact]
    public void 英雄がカードを使うと使用と支払いとHPの増減を記録する()
    {
        var session = Create();
        var request = RedCard(session);
        var paid = session.Battle.Hero.AvailableMana.Single(m => m.Id == request.Payment[0]);

        Assert.True(session.TryPlayHero(request));

        Assert.Equal(CombatTestSupport.Hp - 6, session.Battle.Enemy.Hp);
        var entries = session.Log.Skip(1).ToArray();
        var played = Assert.IsType<PlayedEntry>(entries[0]);
        Assert.Equal(Side.Hero, played.Side);
        Assert.Same(Red1Damage6, played.Used);
        Assert.Equal([paid], played.Paid);
        Assert.Equal(new VitalsChangedEntry(Side.Enemy, CombatTestSupport.Hp, CombatTestSupport.Hp - 6, 0, 0), entries[1]);
        Assert.Equal(2, entries.Length);
    }

    [Fact]
    public void 同じ使用を2回渡しても2回目は何もせずfalse()
    {
        var session = Create();
        var request = RedCard(session);
        Assert.True(session.TryPlayHero(request));
        var before = CombatTestSupport.Snapshot(session.Battle);
        var logCount = session.Log.Count;

        Assert.False(session.TryPlayHero(request));

        Assert.Equal(before, CombatTestSupport.Snapshot(session.Battle));
        Assert.Equal(logCount, session.Log.Count);
    }

    [Fact]
    public void 不正な使用は何もせずfalse()
    {
        var session = Create();
        var before = CombatTestSupport.Snapshot(session.Battle);

        // 青のカードを赤で払う。
        Assert.False(session.TryPlayHero(new(Blue1Barrier6.Id, [session.Battle.Hero.AvailableMana[0].Id])));

        Assert.Equal(before, CombatTestSupport.Snapshot(session.Battle));
        Assert.Single(session.Log);
    }

    [Fact]
    public void 敵の手番に敵の合法な使用を渡しても何もせずfalse()
    {
        var session = Create();
        Assert.True(session.TryEndHeroTurn([]));
        // 敵の手番では、敵の固有行動の要求は戦闘として合法なので、手番の確かめがなければ解決されてしまう。
        var option = PaymentOptions.For(session.Battle, EnemyRedDamage6.Id)[0];
        var before = CombatTestSupport.Snapshot(session.Battle);
        var logCount = session.Log.Count;

        Assert.False(session.TryPlayHero(new(EnemyRedDamage6.Id, option.Payment)));

        Assert.Equal(before, CombatTestSupport.Snapshot(session.Battle));
        Assert.Equal(logCount, session.Log.Count);
    }

    [Fact]
    public void 英雄が自ターンを終えると保存したマナと敵のターン開始を記録する()
    {
        var session = Create();
        var saved = session.Battle.Hero.AvailableMana.Take(2).ToArray();

        Assert.True(session.TryEndHeroTurn([.. saved.Select(m => m.Id)]));

        Assert.Equal(Side.Enemy, session.Battle.ActiveSide);
        Assert.Equal(1, session.Turn);
        var entries = session.Log.Skip(1).ToArray();
        var savedEntry = Assert.IsType<ManaSavedEntry>(entries[0]);
        Assert.Equal(Side.Hero, savedEntry.Side);
        Assert.Equal(saved, savedEntry.Saved);
        var started = Assert.IsType<TurnStartedEntry>(entries[1]);
        Assert.Equal(Side.Enemy, started.Side);
        Assert.Equal(1, started.Turn);
        Assert.Equal(session.Battle.Enemy.AvailableMana, started.Drawn);
    }

    [Fact]
    public void 自ターンを終える操作を2回渡しても2回目は何もせずfalse()
    {
        var session = Create();
        Assert.True(session.TryEndHeroTurn([]));
        var before = CombatTestSupport.Snapshot(session.Battle);
        var logCount = session.Log.Count;

        // 2回目は敵の手番なので、敵のターンを終えてしまわない。
        Assert.False(session.TryEndHeroTurn([]));

        Assert.Equal(before, CombatTestSupport.Snapshot(session.Battle));
        Assert.Equal(logCount, session.Log.Count);
    }

    [Fact]
    public void 不正な保存の指定は何もせずfalse()
    {
        var session = Create();
        var ids = session.Battle.Hero.AvailableMana.Select(m => m.Id).ToArray();
        var before = CombatTestSupport.Snapshot(session.Battle);

        // プール上限（2）を超える。
        Assert.False(session.TryEndHeroTurn(ids));
        // 同じマナの重複。
        Assert.False(session.TryEndHeroTurn([ids[0], ids[0]]));
        // 使えるマナにない。
        Assert.False(session.TryEndHeroTurn([new ManaId(999)]));

        Assert.Equal(before, CombatTestSupport.Snapshot(session.Battle));
        Assert.Single(session.Log);
    }

    [Fact]
    public void 持ち越したマナの再保存は何もせずfalse()
    {
        var session = Create();
        session.TryEndHeroTurn([session.Battle.Hero.AvailableMana[0].Id]);
        while (session.Battle.ActiveSide == Side.Enemy)
        {
            session.StepEnemy();
        }

        var carried = session.Battle.Hero.AvailableMana.Single(m => m.IsCarried);

        Assert.False(session.TryEndHeroTurn([carried.Id]));
        Assert.Equal(Side.Hero, session.Battle.ActiveSide);
    }

    [Fact]
    public void 敵ターンを1つずつ進め英雄の自ターンに戻ったらターン数を進める()
    {
        var session = Create();
        session.TryEndHeroTurn([session.Battle.Hero.AvailableMana[0].Id]);

        var played = Assert.IsType<EnemyPlayed>(session.StepEnemy());
        Assert.Same(EnemyRedDamage6, played.Record.Used);
        Assert.Equal(Side.Enemy, session.Battle.ActiveSide);
        Assert.Equal(1, session.Turn);

        Assert.IsType<EnemyTurnEnded>(session.StepEnemy());
        Assert.Equal(Side.Hero, session.Battle.ActiveSide);
        Assert.Equal(2, session.Turn);

        var started = Assert.IsType<TurnStartedEntry>(session.Log.Last(e => e is TurnStartedEntry));
        Assert.Equal(Side.Hero, started.Side);
        Assert.Equal(2, started.Turn);
        Assert.Equal(session.Battle.Hero.AvailableMana.Where(m => m.IsCarried), started.Carried);
        Assert.Equal(session.Battle.Hero.AvailableMana.Where(m => !m.IsCarried), started.Drawn);
    }

    [Fact]
    public void 敵の使用は英雄の使用と同じ形で記録する()
    {
        var session = Create();
        session.TryEndHeroTurn([]);
        var logCount = session.Log.Count;

        session.StepEnemy();

        var entries = session.Log.Skip(logCount).ToArray();
        var played = Assert.IsType<PlayedEntry>(entries[0]);
        Assert.Equal(Side.Enemy, played.Side);
        Assert.Same(EnemyRedDamage6, played.Used);
        Assert.Equal(new VitalsChangedEntry(Side.Hero, CombatTestSupport.Hp, CombatTestSupport.Hp - 6, 0, 0), entries[1]);
    }

    [Fact]
    public void 使用の記録に本体の直接ダメージの結果を持つ()
    {
        // 赤1でバリア4だけを得る（直接ダメージを与えない）カード。敵の6ダメージのうち4をバリアが吸収し、2がHPに通る。
        var barrier4 = new CardInstance(
            new(10),
            new CardDefinition(new("test_red1_barrier4"), "赤1・バリア4", CardKind.Defense, CardStyle.Common, [CostSlot.Red], new ActionEffect(c => c.GainBarrier(4))),
            isUpgraded: false);
        var session = Create(hero: Hero(hand: [barrier4, Red1Damage6]));
        session.TryPlayHero(new(barrier4.Id, [session.Battle.Hero.AvailableMana[0].Id]));
        session.TryEndHeroTurn([]);
        var logCount = session.Log.Count;

        session.StepEnemy();

        // 直接ダメージのない使用の結果は空。
        var heroPlayed = Assert.Single(session.Log.Take(logCount).OfType<PlayedEntry>());
        Assert.Same(barrier4, heroPlayed.Used);
        Assert.Empty(heroPlayed.BodyDamage);
        var enemyPlayed = Assert.IsType<PlayedEntry>(session.Log[logCount]);
        Assert.Equal(Side.Enemy, enemyPlayed.Side);
        Assert.Equal([new DamageResult(BarrierDamage: 4, HpDamage: 2, Nullified: 0)], enemyPlayed.BodyDamage);
    }

    [Fact]
    public void 英雄の手番では敵ターンを進めない()
    {
        var session = Create();

        Assert.Throws<InvalidOperationException>(() => session.StepEnemy());
        Assert.Single(session.Log);
    }

    [Fact]
    public void 敵の使用回数の上限の例外は状態を変えずに呼び出し側へ伝える()
    {
        var free = new EnemyAction(new EnemyActionId("test_enemy.free"), CardKind.Support, [], new DamageAndBarrierEffect(0, 0));
        var session = Create(enemy: new(CombatTestSupport.Hp, [free], [ManaColor.Red], DrawCount: 1, MaxPoolSize: 0), strategy: new AlwaysStrategy(new(free.Id, [])));
        session.TryEndHeroTurn([]);
        for (var i = 0; i < EnemyTurn.MaxPlaysPerTurn; i++)
        {
            session.StepEnemy();
        }

        var before = CombatTestSupport.Snapshot(session.Battle);
        var logCount = session.Log.Count;

        Assert.Throws<InvalidOperationException>(() => session.StepEnemy());
        Assert.Equal(before, CombatTestSupport.Snapshot(session.Battle));
        Assert.Equal(logCount, session.Log.Count);
    }

    [Fact]
    public void 待機効果の付与と消滅とバリアの失効を記録する()
    {
        // 赤1でバリア8を得て、持ち主の次の自ターン開始で失効する待機効果を付けるカード。
        var source = new CardInstance(
            new(10),
            new CardDefinition(new("test_red1_pending"), "赤1・待機効果", CardKind.Support, CardStyle.Common, [CostSlot.Red], new PendingSourceEffect("test_pending", 8, () => new TestPending("test_pending"))),
            isUpgraded: false);
        var session = Create(hero: Hero(hand: [source, Red2Damage14]));

        session.TryPlayHero(new(source.Id, [session.Battle.Hero.AvailableMana[0].Id]));

        var effect = Assert.Single(session.Battle.Hero.PendingEffects);
        Assert.Contains(new VitalsChangedEntry(Side.Hero, CombatTestSupport.Hp, CombatTestSupport.Hp, 0, 8), session.Log);
        var added = Assert.IsType<PendingEffectAddedEntry>(session.Log[^1]);
        Assert.Equal(Side.Hero, added.Owner);
        Assert.Same(effect, added.Effect);

        session.TryEndHeroTurn([]);
        session.StepEnemy();
        var logCount = session.Log.Count;
        session.StepEnemy();

        // 英雄の自ターン開始で、旧バリア（敵の6ダメージを吸収した残りの2）と待機効果が消える。
        var entries = session.Log.Skip(logCount).ToArray();
        Assert.Equal(Side.Hero, Assert.Single(entries.OfType<TurnStartedEntry>()).Side);
        Assert.Contains(new VitalsChangedEntry(Side.Hero, CombatTestSupport.Hp, CombatTestSupport.Hp, 2, 0), entries);
        var removed = Assert.Single(entries.OfType<PendingEffectRemovedEntry>());
        Assert.Equal(Side.Hero, removed.Owner);
        Assert.Same(effect, removed.Effect);
    }

    [Fact]
    public void 決着を記録し決着後の操作はfalse()
    {
        var session = Create(enemy: Enemy(hp: 6));

        Assert.True(session.TryPlayHero(RedCard(session)));

        Assert.Equal(Side.Hero, session.Battle.Winner);
        Assert.Equal(new BattleEndedEntry(Side.Hero), session.Log[^1]);
        Assert.False(session.TryPlayHero(new(Red2Damage14.Id, [.. session.Battle.Hero.AvailableMana.Take(2).Select(m => m.Id)])));
        Assert.False(session.TryEndHeroTurn([]));
        Assert.Throws<InvalidOperationException>(() => session.StepEnemy());
    }

    /// <summary>使えるものの並び順で先のものを、合法な支払いの列挙の先頭で使う選び方。</summary>
    private sealed class FirstLegalStrategy : IEnemyStrategy
    {
        public PlayRequest? ChooseNextPlay(Battle battle) =>
            battle.Active.Playables
                .Select(p => (p, Options: PaymentOptions.For(battle, p.Key)))
                .Where(x => x.Options.Count > 0)
                .Select(x => new PlayRequest(x.p.Key, x.Options[0].Payment))
                .FirstOrDefault();

        public IReadOnlyList<ManaId> ChoosePoolSaves(Battle battle) => [];
    }

    /// <summary>いつも同じものを使い続ける（止まらない）選び方。</summary>
    private sealed class AlwaysStrategy(PlayRequest request) : IEnemyStrategy
    {
        public PlayRequest? ChooseNextPlay(Battle battle) => request;

        public IReadOnlyList<ManaId> ChoosePoolSaves(Battle battle) => [];
    }
}
