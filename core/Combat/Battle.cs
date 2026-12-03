namespace ThroneOfSuccession.Core.Combat;

/// <summary>陣営。</summary>
public enum Side
{
    Hero,
    Enemy,
}

/// <summary>カード1枚の使用を解決する段（M4-BAT-004）。この順に進め、勝敗が決まったら以降の段に進まない。</summary>
internal enum ResolutionStage
{
    /// <summary>支払い確定。</summary>
    Payment,

    /// <summary>カード本体（直接反撃を含む）。</summary>
    CardBody,

    /// <summary>使用した強化マナを支払い順に解決する。</summary>
    EnhancedMana,

    /// <summary>カード使用後の誘発。</summary>
    AfterPlayTriggers,

    /// <summary>刻印の判定・解決。</summary>
    Inscriptions,
}

/// <summary>
/// 戦闘の共通土台（1対1・交互ターン・マナ袋・支払い・マナプール・解決順の段・勝敗判定・候補の提示と確定・ターン内の履歴）。
/// 具体的なカード・敵は持たず、呼び出し側から渡されたものを解決する。ダメージの計算と適用は <see cref="DamageResolver"/> が行う。
/// 英雄・敵どちらの操作も、手番の陣営に対する同じ操作として呼び出す。
/// </summary>
public sealed class Battle
{
    /// <summary>常時保持する手札の枚数。</summary>
    public const int HandSize = 5;

    /// <summary>自ターン開始時に袋から引く個数。</summary>
    public const int DrawPerTurn = 3;

    /// <summary>自ターン終了時にマナプールへ保存できる最大個数。</summary>
    public const int MaxPoolSize = 2;

    // 乱数は外から渡し、テストで引く順番を固定できるようにする。消費する順番は次のとおりに固定する。
    // ・自ターン開始の抽選：手番が移った陣営の袋から、抽選数ぶん1個ずつ
    // ・カードの使用：候補（ICandidateEffect。支払いの確定の直前）→カード本体の解決の段で、効果の中の抽選などを解決の順に
    //   （支払いは乱数を消費しないので、候補を支払いの前に作っても消費の順番は変わらない）
    // 合法性の判定・候補の提示では進めない（候補は状態を写した別の乱数で作る）。
    private readonly Random _random;
    private int _nextManaId = 1;

    /// <summary>戦闘を開始し、先手の英雄の自ターンを始める（マナを引く）。</summary>
    public Battle(CombatantSetup hero, CombatantSetup enemy, Random random)
    {
        ArgumentNullException.ThrowIfNull(random);
        Hero = new Combatant(hero);
        Enemy = new Combatant(enemy);
        _random = random;

        ActiveSide = Side.Hero;
        StartTurn(Hero);
    }

    /// <summary>
    /// 途中の状態から戦闘を組み立てる（手番の陣営の自ターンの途中から始める）。自ターン開始の処理はしない。
    /// </summary>
    /// <remarks>HPが0の陣営（決着済み）は <see cref="Combatant"/> の組み立てで拒否される。</remarks>
    /// <exception cref="ArgumentException">手番でない陣営に使えるマナがある、手番の陣営にプールがある、マナIDが重複しているなど、ターンの途中としてありえない状態の場合。</exception>
    internal Battle(Combatant hero, Combatant enemy, Side activeSide, Random random)
    {
        ArgumentNullException.ThrowIfNull(hero);
        ArgumentNullException.ThrowIfNull(enemy);
        ArgumentNullException.ThrowIfNull(random);
        if (!Enum.IsDefined(activeSide))
        {
            throw new ArgumentOutOfRangeException(nameof(activeSide), activeSide, null);
        }

        Hero = hero;
        Enemy = enemy;
        _random = random;
        ActiveSide = activeSide;

        // 使えるマナは自ターン中だけ、プールは自ターン開始で使えるマナに移るので、それぞれ片方の陣営にしかない。
        if (Opponent.AvailableMana.Count > 0)
        {
            throw new ArgumentException("手番でない陣営は使えるマナを持てません。");
        }

        if (Active.Pool.Count > 0)
        {
            throw new ArgumentException("手番の陣営はプールを持てません。");
        }

        if (Active.AvailableMana.Count(m => !m.IsCarried) > DrawPerTurn
            || Active.AvailableMana.Count(m => m.IsCarried) > MaxPoolSize
            || Opponent.Pool.Count > MaxPoolSize)
        {
            throw new ArgumentException("使えるマナまたはプールの個数が上限を超えています。");
        }

        var ids = Hero.AvailableMana.Concat(Hero.Pool).Concat(Enemy.AvailableMana).Concat(Enemy.Pool).Select(m => m.Id.Value).ToArray();
        if (ids.Distinct().Count() != ids.Length)
        {
            throw new ArgumentException("マナIDが重複しています。");
        }

        _nextManaId = ids.Length == 0 ? 1 : ids.Max() + 1;
    }

    public Combatant Hero { get; }

    public Combatant Enemy { get; }

    /// <summary>手番の陣営。</summary>
    public Side ActiveSide { get; private set; }

    public Combatant Active => Get(ActiveSide);

    public Combatant Opponent => Get(Other(ActiveSide));

    /// <summary>勝者。決着していなければ null。</summary>
    public Side? Winner { get; private set; }

    public bool IsOver => Winner is not null;

    public Combatant Get(Side side) => side == Side.Hero ? Hero : Enemy;

    /// <summary>解決の段に入る直前に通知する（段の順番と、決着後に進まないことを外から確かめるため）。</summary>
    internal event Action<ResolutionStage>? StageStarting;

    /// <summary>
    /// ダメージ1件を適用し、勝敗を判定して決着しなかったときに、文脈・結果・受けた陣営を通知する（受けたダメージに反応する効果の呼び出し口）。
    /// 受け取る側（待機効果・敵の特性）のインターフェースは、それぞれの仕組みを入れるときに決める。
    /// </summary>
    internal event Action<DamageContext, DamageResult, Side>? DamageTaken;

    /// <summary>手番の陣営がこの要求でカードを使えるか。判定だけで、状態も乱数も変えない。</summary>
    /// <exception cref="InvalidOperationException">候補を出すカードで、乱数が <see cref="DeterministicRandom"/> でない場合。</exception>
    public bool CanPlayCard(PlayRequest request) => PlayLegality.TryValidate(this, request, out _, out _);

    /// <summary>
    /// 候補を出すカード（<see cref="ICandidateEffect"/>）の候補を提示する。状態も乱数も変えないので、何度呼んでも同じ候補になる。
    /// 選択はこの候補から選んで <see cref="PlayCard"/> に渡す。確定のときに同じ候補を作り直して解決する。
    /// </summary>
    /// <param name="request">使う個体と支払い。選択は付けない（選択の検証を含むカード固有の判定は <see cref="CanPlayCard"/> で行う）。</param>
    /// <exception cref="ArgumentException">要求に選択が付いている場合。</exception>
    /// <exception cref="InvalidOperationException">
    /// 決着後、使用済み、支払いが不正など共通の判定で使えない場合、候補を出さないカードの場合、乱数が <see cref="DeterministicRandom"/> でない場合。
    /// </exception>
    public IReadOnlyList<CardCandidate> PreviewCandidates(PlayRequest request)
    {
        ArgumentNullException.ThrowIfNull(request);
        if (request.Choice is not null)
        {
            throw new ArgumentException("候補の提示の要求には選択を付けません。", nameof(request));
        }

        if (!PlayLegality.TryPrepare(this, request, out var play, out var error))
        {
            throw new InvalidOperationException(error);
        }

        if (play.Card.Definition.Effect is not ICandidateEffect)
        {
            throw new InvalidOperationException("このカードは候補を提示しません。");
        }

        return play.Candidates;
    }

    /// <summary>
    /// 手番の陣営がカードを使う。支払い・対象・選択がすべて合法と確定してから状態を変えるので、不正な要求では何も変わらない（M4-BAT-001）。
    /// </summary>
    /// <returns>支払った実マナ（印字コストの左から右の順）。</returns>
    /// <exception cref="InvalidOperationException">決着後、使用済み、支払いや選択が不正など、使えない場合。</exception>
    public IReadOnlyList<Mana> PlayCard(PlayRequest request)
    {
        if (!PlayLegality.TryValidate(this, request, out var play, out var error))
        {
            throw new InvalidOperationException(error);
        }

        ConfirmCandidates(play);

        // 解決順の段（M4-BAT-004）。どの段でも、勝敗が決まった時点で以降の段に進まない。
        // 勝敗はダメージを適用するたびに判定するので、効果が例外で抜けた場合も、それまでに適用したダメージで決まっている。
        // 決着後の使用は合法性の判定で拒否しているので、支払い確定の段には必ず入る。
        EnterStage(ResolutionStage.Payment);
        play.User.Pay(play.Card, play.Paid);

        if (!TryEnterStage(ResolutionStage.CardBody))
        {
            return play.Paid;
        }

        ResolveCardBody(play);

        // 強化マナ（支払い順）・カード使用後の誘発・刻印は、それぞれの仕組みを入れるときに各段で解決する。今は解決するものがない。
        if (!TryEnterStage(ResolutionStage.EnhancedMana) || !TryEnterStage(ResolutionStage.AfterPlayTriggers))
        {
            return play.Paid;
        }

        TryEnterStage(ResolutionStage.Inscriptions);
        return play.Paid;
    }

    /// <summary>
    /// 手番の陣営の自ターンを終える。保存しなかったマナと使わなかった持ち越しマナは消滅し、相手の自ターンが始まる。
    /// </summary>
    /// <param name="poolManaIds">マナプールへ保存する、未使用の当ターン抽選分のID（0〜<see cref="MaxPoolSize"/>個）。</param>
    /// <exception cref="InvalidOperationException">決着後、または保存の指定が不正な場合。</exception>
    public void EndTurn(IReadOnlyList<ManaId> poolManaIds)
    {
        ArgumentNullException.ThrowIfNull(poolManaIds);
        if (IsOver)
        {
            throw new InvalidOperationException("戦闘は決着しています。");
        }

        if (poolManaIds.Count > MaxPoolSize)
        {
            throw new InvalidOperationException($"マナプールに保存できるのは{MaxPoolSize}個までです。");
        }

        if (poolManaIds.Distinct().Count() != poolManaIds.Count)
        {
            throw new InvalidOperationException("同じマナを重複して保存できません。");
        }

        var active = Active;
        var saved = new List<Mana>();
        foreach (var id in poolManaIds)
        {
            var mana = active.AvailableMana.SingleOrDefault(m => m.Id == id)
                ?? throw new InvalidOperationException($"使えるマナにID {id} がありません。");
            if (mana.IsCarried)
            {
                throw new InvalidOperationException("持ち越したマナは再保存できません。");
            }

            saved.Add(mana);
        }

        active.EndTurn(saved);
        ActiveSide = Other(ActiveSide);
        StartTurn(Active);
    }

    /// <summary>
    /// ダメージ1件を計算して適用し、両陣営のHPで勝敗を判定する。決着しなければ受けたダメージを通知する（<see cref="DamageTaken"/>）。
    /// どの発生源のダメージも、ここを通して適用する。
    /// </summary>
    /// <param name="target">受ける陣営。</param>
    /// <param name="amount">基礎値。</param>
    /// <param name="context">ダメージの文脈。</param>
    /// <param name="recordAsBodyDamage">カード本体の直接ダメージとして、与えた陣営のターン内の履歴に記録するか。</param>
    /// <exception cref="InvalidOperationException">決着後に呼んだ場合。</exception>
    internal DamageResult ApplyDamage(Side target, int amount, DamageContext context, bool recordAsBodyDamage = false)
    {
        if (IsOver)
        {
            throw new InvalidOperationException("戦闘は決着しています。");
        }

        var result = DamageResolver.Apply(Get(target), amount, context);
        Winner = DecideWinner(Hero.Hp, Enemy.Hp);

        // 履歴には決着した場合も記録する。通知の受け手が例外で抜けても、適用したダメージが履歴から漏れないよう、通知より先に記録する。
        if (recordAsBodyDamage)
        {
            Get(context.Source).TurnRecord.AddBodyDamage(result);
        }

        // 勝敗が確定したら以降の処理をしない（M4-BAT-004）ので、反応する効果には決着しなかったダメージだけを通知する。
        // 判定の前に反応させると、とどめのダメージへの反撃で相打ちになり、勝者が変わってしまう。
        // 反応がダメージを出す場合も、このメソッドを通して改めて判定される。
        if (!IsOver)
        {
            DamageTaken?.Invoke(context, result, target);
        }

        return result;
    }

    /// <summary>
    /// 両陣営のHPから勝者を決める。英雄のHPが0なら、敵のHPも0（相打ち）でも英雄の敗北（M4-RUN-003）。
    /// </summary>
    /// <returns>勝者。どちらのHPも残っていれば null。</returns>
    internal static Side? DecideWinner(int heroHp, int enemyHp)
    {
        if (heroHp == 0)
        {
            return Side.Enemy;
        }

        return enemyHp == 0 ? Side.Hero : null;
    }

    internal static Side Other(Side side) => side == Side.Hero ? Side.Enemy : Side.Hero;

    /// <summary>決着していなければ段に入ったことを通知して true を返す。</summary>
    private bool TryEnterStage(ResolutionStage stage)
    {
        if (IsOver)
        {
            return false;
        }

        EnterStage(stage);
        return true;
    }

    private void EnterStage(ResolutionStage stage) => StageStarting?.Invoke(stage);

    /// <summary>
    /// 戦闘の乱数の状態を写した別の乱数で候補を作る。戦闘の乱数は進めず、作る途中で例外が起きても変わらない。
    /// </summary>
    /// <exception cref="InvalidOperationException">乱数が <see cref="DeterministicRandom"/> でない場合（状態を写せない）。</exception>
    internal IReadOnlyList<CardCandidate> PeekCandidates(ICandidateEffect effect, CardPlay play)
    {
        if (_random is not DeterministicRandom deterministic)
        {
            throw new InvalidOperationException($"候補を出すカードには、状態を取り出せる乱数（{nameof(DeterministicRandom)}）が必要です。");
        }

        return Array.AsReadOnly(effect.CreateCandidates(play, new DeterministicRandom(deterministic.GetState())).ToArray());
    }

    /// <summary>
    /// 候補を出すカードなら、支払いの確定の前に、提示と同じ状態から同じ順に戦闘の乱数で候補を作り直す（乱数はここで進む）。
    /// すべて合法と確定してから消費する（M4-BAT-001）ので、作り直しが例外で抜けたり提示と一致しなかったりしたら、乱数を戻してから例外にする。
    /// 合法性の判定からここまでに乱数を消費する処理はないので、一致しないのは効果の実装の誤り。
    /// </summary>
    /// <exception cref="InvalidOperationException">作り直した候補が提示と一致しない場合。</exception>
    private void ConfirmCandidates(CardPlay play)
    {
        if (play.Card.Definition.Effect is not ICandidateEffect candidateEffect)
        {
            return;
        }

        // 合法性の判定で候補を作れているので、乱数は状態を取り出せる型。
        var random = (DeterministicRandom)_random;
        var saved = random.GetState();
        try
        {
            var confirmed = candidateEffect.CreateCandidates(play, random);
            if (!confirmed.SequenceEqual(play.Candidates))
            {
                throw new InvalidOperationException("確定のときに作り直した候補が、提示した候補と一致しません。");
            }
        }
        catch
        {
            random.Restore(saved);
            throw;
        }
    }

    private void ResolveCardBody(CardPlay play)
    {
        var context = new EffectContext(this, play);
        try
        {
            play.Card.Definition.Effect.Resolve(play, context);
        }
        finally
        {
            // 例外で抜けた場合も含め、解決の後に効果がこのコンテキストで状態を変えられないようにする。
            context.Close();
        }
    }

    private void StartTurn(Combatant combatant)
    {
        var drawn = new List<Mana>(DrawPerTurn);
        for (var i = 0; i < DrawPerTurn; i++)
        {
            drawn.Add(new Mana(new ManaId(_nextManaId++), combatant.Bag.Draw(_random), IsCarried: false));
        }

        combatant.StartTurn(drawn);
    }
}
