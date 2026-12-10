using System.Diagnostics.CodeAnalysis;

namespace ThroneOfSuccession.Core.Combat;

/// <summary>陣営。</summary>
public enum Side
{
    Hero,
    Enemy,
}

/// <summary>カード・固有行動1回の使用を解決する段（M4-BAT-004）。この順に進め、勝敗が決まったら以降の段に進まない。</summary>
internal enum ResolutionStage
{
    /// <summary>支払い確定。</summary>
    Payment,

    /// <summary>カード本体・固有行動の本体（直接反撃を含む）。</summary>
    CardBody,

    /// <summary>使用した強化マナを支払い順に解決する。</summary>
    EnhancedMana,

    /// <summary>カード使用後の誘発。</summary>
    AfterPlayTriggers,

    /// <summary>刻印の判定・解決。</summary>
    Inscriptions,
}

/// <summary>
/// 戦闘の共通土台（1対1・交互ターン・マナ袋・支払い・マナプール・解決順の段・勝敗判定・候補の提示と確定・ターン内の履歴・待機効果の期限とフックの呼び出し）。
/// 具体的なカード・敵は持たず、呼び出し側から渡されたものを解決する。ダメージの計算と適用は <see cref="DamageResolver"/> が行う。
/// 英雄・敵どちらの操作も、手番の陣営に対する同じ操作として呼び出す。手札のカードも固有行動も同じ操作（<see cref="Play"/>）で使う。
/// 抽選数・プール上限・使えるものは陣営ごとの値（<see cref="CombatantSetup"/>）に従う。
/// </summary>
public sealed class Battle
{
    // 乱数は外から渡し、テストで引く順番を固定できるようにする。消費する順番は次のとおりに固定する。
    // ・戦闘開始時の順列の確定：順列を公開する袋（敵）の構成のシャッフル（予約袋の生成も同じ乱数。現袋が次回の通常抽選に足りなくなった時点）
    // ・自ターン開始の抽選：手番が移った陣営の袋から、その陣営の抽選数ぶん1個ずつ
    // ・カード・固有行動の使用：候補（ICandidateEffect。支払いの確定の直前）→本体の解決の段で、効果の中の抽選などを解決の順に
    //   （支払いは乱数を消費しないので、候補を支払いの前に作っても消費の順番は変わらない）
    // 合法性の判定・候補の提示では進めない（候補は状態を写した別の乱数で作る）。
    private readonly Random _random;
    private int _nextManaId = 1;

    // カード・固有行動の使用の通し番号と、その使用を解決中か。待機効果を付けた使用を覚えておき、その使用自身には反応させない
    // （PendingEffect.AddedInPlay。「次のカード」は付けたカードを含まない）。
    private int _playSerial;
    private bool _isResolvingPlay;

    // 手番の陣営の自ターンが始まった時点の使用の通し番号。これ以下の番号で付いた待機効果は、今の自ターンより前（または自ターン開始の時点）に付いたもの
    // （期限が「持ち主の次の自ターン終了」の待機効果を、付けた自ターンの終了では失効させないために使う）。
    // 途中の状態から組み立てた戦闘では0で、最初から付いている待機効果は今の自ターンより前に付いたものとして扱う。
    private int _turnStartPlaySerial;

    /// <summary>戦闘を開始し、先手の英雄の自ターンを始める（マナを引く）。</summary>
    public Battle(CombatantSetup hero, CombatantSetup enemy, Random random)
    {
        ArgumentNullException.ThrowIfNull(random);
        _random = random;
        // 順列を公開する袋（敵）の順列は、英雄の最初の抽選より前に確定させる。
        Hero = new Combatant(hero, random);
        Enemy = new Combatant(enemy, random);

        ActiveSide = Side.Hero;
        StartTurn(Side.Hero);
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

        if (Active.AvailableMana.Count(m => !m.IsCarried) > Active.DrawCount
            || Active.AvailableMana.Count(m => m.IsCarried) > Active.MaxPoolSize
            || Opponent.Pool.Count > Opponent.MaxPoolSize)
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

    /// <summary>今の状態をそのまま写した戦闘（<see cref="Fork"/>）を作る。</summary>
    private Battle(Battle source, Random random)
    {
        Hero = source.Hero.Copy();
        Enemy = source.Enemy.Copy();
        ActiveSide = source.ActiveSide;
        Winner = source.Winner;
        _random = random;
        _nextManaId = source._nextManaId;
        _playSerial = source._playSerial;
        _turnStartPlaySerial = source._turnStartPlaySerial;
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
    /// 待機効果はこの後に <see cref="PendingEffect.OnDamageTaken"/> で受け取る。敵の特性の受け取り方は、その仕組みを入れるときに決める。
    /// </summary>
    internal event Action<DamageContext, DamageResult, Side>? DamageTaken;

    /// <summary>
    /// 今の状態をそのまま写した別の戦闘を作る。敵の行動の選び方が、共通の状態遷移で仮に使ってみるために使う（M4-ENEMY-003）。
    /// 写した後は、どちらを操作してももう一方は変わらない。この戦闘の乱数は写さず、渡された乱数を使う
    /// （写した戦闘で引くマナ・候補は本当の次回の抽選結果とは別物になり、仮の実行で非公開の未来を覗けない）。
    /// 通知の受け手（イベント）は写さない。
    /// </summary>
    /// <param name="random">写した戦闘で使う乱数。</param>
    internal Battle Fork(Random random)
    {
        ArgumentNullException.ThrowIfNull(random);
        return new Battle(this, random);
    }

    /// <summary>手番の陣営がこの要求でカード・固有行動を使えるか。判定だけで、状態も乱数も変えない。</summary>
    /// <exception cref="InvalidOperationException">候補を出すカードで、乱数が <see cref="DeterministicRandom"/> でない場合。</exception>
    public bool CanPlay(PlayRequest request) => PlayLegality.TryValidate(this, request, out _, out _);

    /// <summary>
    /// 候補を出すカード（<see cref="ICandidateEffect"/>）の候補を提示する。状態も乱数も変えないので、何度呼んでも同じ候補になる。
    /// 選択はこの候補から選んで <see cref="Play"/> に渡す。確定のときに同じ候補を作り直して解決する。
    /// </summary>
    /// <param name="request">使うものと支払い。選択は付けない（選択の検証を含む固有の判定は <see cref="CanPlay"/> で行う）。</param>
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

        if (!PlayLegality.TryPrepare(this, request, out var usage, out var error))
        {
            throw new InvalidOperationException(error);
        }

        if (usage.Used.Effect is not ICandidateEffect)
        {
            throw new InvalidOperationException("このカードは候補を提示しません。");
        }

        return usage.Candidates;
    }

    /// <summary>
    /// 手番の陣営がカード・固有行動を使う。支払い・対象・選択がすべて合法と確定してから状態を変えるので、不正な要求では何も変わらない（M4-BAT-001）。
    /// </summary>
    /// <returns>支払った実マナ（印字コストの左から右の順）。</returns>
    /// <exception cref="InvalidOperationException">決着後、使用済みのカード、支払いや選択が不正など、使えない場合。</exception>
    public IReadOnlyList<Mana> Play(PlayRequest request)
    {
        if (!PlayLegality.TryValidate(this, request, out var usage, out var error))
        {
            throw new InvalidOperationException(error);
        }

        ConfirmCandidates(usage);
        _playSerial++;
        _isResolvingPlay = true;
        try
        {
            ResolveStages(usage);
        }
        finally
        {
            _isResolvingPlay = false;
        }

        return usage.Paid;
    }

    /// <summary>
    /// 手番の陣営の自ターンを終える。保存しなかったマナと使わなかった持ち越しマナは消滅し、相手の自ターンが始まる。
    /// </summary>
    /// <param name="poolManaIds">マナプールへ保存する、未使用の当ターン抽選分のID（0〜手番の陣営のプール上限〈<see cref="Combatant.MaxPoolSize"/>〉個）。</param>
    /// <exception cref="InvalidOperationException">決着後、または保存の指定が不正な場合。</exception>
    public void EndTurn(IReadOnlyList<ManaId> poolManaIds)
    {
        if (!TryValidateEndTurn(poolManaIds, out var saved, out var error))
        {
            throw new InvalidOperationException(error);
        }

        Active.EndTurn(saved);
        // 手番の陣営の待機効果のうち、次の自ターンの終了が期限で、今の自ターンより前に付いたもの（今終えた自ターンが「次の自ターン」）を失効させる。
        Active.RemovePendingEffects(e => e.Expiry == PendingEffectExpiry.OwnerNextTurnEnd && e.AddedInPlay <= _turnStartPlaySerial);
        // 相手の待機効果のうち、直後の相手ターン（今終えた自ターン）の終了が期限のものを失効させる。
        Opponent.RemovePendingEffects(e => e.Expiry == PendingEffectExpiry.NextOpponentTurnEnd);
        ActiveSide = Other(ActiveSide);
        StartTurn(ActiveSide);
    }

    /// <summary>
    /// 手番の陣営がこの保存の指定で自ターンを終えられるかを判定し、終えられるなら保存するマナを返す。判定だけで、状態も乱数も変えない。
    /// </summary>
    /// <param name="poolManaIds">マナプールへ保存するマナのID。</param>
    /// <param name="saved">保存するマナ（指定の順）。</param>
    /// <param name="error">終えられない理由。</param>
    internal bool TryValidateEndTurn(
        IReadOnlyList<ManaId> poolManaIds,
        [NotNullWhen(true)] out IReadOnlyList<Mana>? saved,
        [NotNullWhen(false)] out string? error)
    {
        ArgumentNullException.ThrowIfNull(poolManaIds);
        saved = null;
        if (IsOver)
        {
            error = "戦闘は決着しています。";
            return false;
        }

        var active = Active;
        if (poolManaIds.Count > active.MaxPoolSize)
        {
            error = $"マナプールに保存できるのは{active.MaxPoolSize}個までです。";
            return false;
        }

        if (poolManaIds.Distinct().Count() != poolManaIds.Count)
        {
            error = "同じマナを重複して保存できません。";
            return false;
        }

        var mana = new List<Mana>();
        foreach (var id in poolManaIds)
        {
            var found = active.AvailableMana.SingleOrDefault(m => m.Id == id);
            if (found is null)
            {
                error = $"使えるマナにID {id} がありません。";
                return false;
            }

            if (found.IsCarried)
            {
                error = "持ち越したマナは再保存できません。";
                return false;
            }

            mana.Add(found);
        }

        saved = mana.AsReadOnly();
        error = null;
        return true;
    }

    /// <summary>
    /// ダメージ1件を計算して適用し、両陣営のHPで勝敗を判定する。決着しなければ受けたダメージを通知する（<see cref="DamageTaken"/>）。
    /// どの発生源のダメージも、ここを通して適用する。
    /// </summary>
    /// <param name="target">受ける陣営。</param>
    /// <param name="amount">基礎値。</param>
    /// <param name="context">ダメージの文脈。</param>
    /// <param name="body">ダメージを出したカード・固有行動の本体の使用。本体によらないダメージでは null。</param>
    /// <exception cref="InvalidOperationException">決着後に呼んだ場合。</exception>
    internal DamageResult ApplyDamage(Side target, int amount, DamageContext context, Usage? body = null)
    {
        if (IsOver)
        {
            throw new InvalidOperationException("戦闘は決着しています。");
        }

        // 与える側の待機効果の修正は倍率・加算の段に入り、消費するものは適用した直後に取り除く。
        var modification = CollectModifications(context.Source, new OutgoingValue(OutgoingValueKind.Damage, amount, body, context));
        var result = DamageResolver.Apply(Get(target), amount, context, modification.Total);
        RemovePendingEffects(context.Source, modification.Consumed);
        Winner = DecideWinner(Hero.Hp, Enemy.Hp);

        // 履歴には決着した場合も記録する。通知の受け手が例外で抜けても、適用したダメージが履歴から漏れないよう、通知より先に記録する。
        // 記録するのは本体の直接ダメージだけ（M4-INS-001「連斬」）。
        if (body is not null && context.IsDirect)
        {
            Get(context.Source).TurnRecord.AddBodyDamage(result);
        }

        // 勝敗が確定したら以降の処理をしない（M4-BAT-004）ので、反応する効果には決着しなかったダメージだけを通知する。
        // 判定の前に反応させると、とどめのダメージへの反撃で相打ちになり、勝者が変わってしまう。
        // 反応がダメージを出す場合も、このメソッドを通して改めて判定される。
        if (!IsOver)
        {
            DamageTaken?.Invoke(context, result, target);
            NotifyDamageTaken(target, context, result);
        }

        return result;
    }

    /// <summary>陣営がバリアを得る。得た量はターン内の履歴の合計にも足す。</summary>
    /// <param name="side">得る陣営。</param>
    /// <param name="amount">基礎値。</param>
    /// <param name="body">バリアを出したカード・固有行動の本体の使用。本体によらないバリアでは null。</param>
    internal void GainBarrier(Side side, int amount, Usage? body)
    {
        var modification = CollectModifications(side, new OutgoingValue(OutgoingValueKind.Barrier, amount, body, Damage: null));
        var gained = modification.Total.Apply(amount);
        var combatant = Get(side);
        combatant.GainBarrier(gained);
        combatant.TurnRecord.AddBarrierGained(gained);
        RemovePendingEffects(side, modification.Consumed);
    }

    /// <summary>手番の陣営が袋から1個追加で引き、当ターン抽選分として使えるマナに加える。</summary>
    /// <exception cref="InvalidOperationException">手番でない陣営を指定した場合（使えるマナは自ターン中だけ持つ）。</exception>
    internal void DrawMana(Side side)
    {
        if (side != ActiveSide)
        {
            throw new InvalidOperationException("追加で引けるのは手番の陣営だけです。");
        }

        Active.AddDrawnMana(DrawOne(Active));
    }

    /// <summary>待機効果を付ける。同じキーの待機効果が付いていれば付けずに false を返す。</summary>
    internal bool TryAddPendingEffect(Side owner, PendingEffect effect) =>
        Get(owner).TryAddPendingEffect(effect with { AddedInPlay = _playSerial });

    /// <summary>この待機効果（同じ参照）を取り除く。</summary>
    internal void RemovePendingEffect(Side owner, PendingEffect effect) => Get(owner).RemovePendingEffect(effect);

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
    internal IReadOnlyList<CardCandidate> PeekCandidates(ICandidateEffect effect, Usage usage)
    {
        if (_random is not DeterministicRandom deterministic)
        {
            throw new InvalidOperationException($"候補を出すカードには、状態を取り出せる乱数（{nameof(DeterministicRandom)}）が必要です。");
        }

        return Array.AsReadOnly(effect.CreateCandidates(usage, new DeterministicRandom(deterministic.GetState())).ToArray());
    }

    /// <summary>
    /// 候補を出すカードなら、支払いの確定の前に、提示と同じ状態から同じ順に戦闘の乱数で候補を作り直す（乱数はここで進む）。
    /// すべて合法と確定してから消費する（M4-BAT-001）ので、作り直しが例外で抜けたり提示と一致しなかったりしたら、乱数を戻してから例外にする。
    /// 合法性の判定からここまでに乱数を消費する処理はないので、一致しないのは効果の実装の誤り。
    /// </summary>
    /// <exception cref="InvalidOperationException">作り直した候補が提示と一致しない場合。</exception>
    private void ConfirmCandidates(Usage usage)
    {
        if (usage.Used.Effect is not ICandidateEffect candidateEffect)
        {
            return;
        }

        // 合法性の判定で候補を作れているので、乱数は状態を取り出せる型。
        var random = (DeterministicRandom)_random;
        var saved = random.GetState();
        try
        {
            var confirmed = candidateEffect.CreateCandidates(usage, random);
            if (!confirmed.SequenceEqual(usage.Candidates))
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

    /// <summary>
    /// 解決順の段（M4-BAT-004）。どの段でも、勝敗が決まった時点で以降の段に進まない。
    /// 勝敗はダメージを適用するたびに判定するので、効果が例外で抜けた場合も、それまでに適用したダメージで決まっている。
    /// 決着後の使用は合法性の判定で拒否しているので、支払い確定の段には必ず入る。
    /// </summary>
    private void ResolveStages(Usage usage)
    {
        EnterStage(ResolutionStage.Payment);
        usage.User.Pay(usage.Used, usage.Paid);

        if (!TryEnterStage(ResolutionStage.CardBody))
        {
            return;
        }

        ResolveBody(usage);
        ConsumeByPlay(usage);

        // 強化マナ（支払い順）・刻印は、それぞれの仕組みを入れるときに各段で解決する。今は解決するものがない。
        if (!TryEnterStage(ResolutionStage.EnhancedMana) || !TryEnterStage(ResolutionStage.AfterPlayTriggers))
        {
            return;
        }

        ResolveAfterPlayTriggers(usage);
        TryEnterStage(ResolutionStage.Inscriptions);
    }

    /// <summary>
    /// カード使用後の誘発：使った陣営の特性を持つ順に呼ぶ。途中で決着したら、残りは呼ばない。
    /// 状態を変えた（誘発した）特性は、その使用の記録に残す。
    /// </summary>
    private void ResolveAfterPlayTriggers(Usage usage)
    {
        var user = usage.User;
        foreach (var trait in user.Traits)
        {
            if (IsOver)
            {
                return;
            }

            var context = new TraitContext(this, usage.UserSide);
            try
            {
                trait.OnAfterPlay(usage, context);
            }
            finally
            {
                context.Close();
                if (context.HasOperated)
                {
                    user.TurnRecord.AddTriggeredTrait(trait);
                }
            }
        }
    }

    private void ResolveBody(Usage usage)
    {
        var context = new EffectContext(this, usage);
        try
        {
            usage.Used.Effect.Resolve(usage, context);
        }
        finally
        {
            // 例外で抜けた場合も含め、解決の後に効果がこのコンテキストで状態を変えられないようにする。
            context.Close();
        }
    }

    /// <summary>本体を解決し終えた使用で消費する、使う陣営の待機効果を取り除く（基本補助の「次のカード1枚で消費」など）。決着していれば何もしない。</summary>
    private void ConsumeByPlay(Usage usage)
    {
        if (IsOver)
        {
            return;
        }

        var user = usage.User;
        foreach (var effect in ReactingPendingEffects(user))
        {
            if (effect.IsConsumedBy(usage))
            {
                user.RemovePendingEffect(effect);
            }
        }
    }

    /// <summary>
    /// 陣営の待機効果のうち、今反応させるものを付けた順に写して返す（フックの途中で一覧が変わっても順番に回せるように）。
    /// 使用の解決中なら、その使用で付いたものを除く。
    /// </summary>
    private PendingEffect[] ReactingPendingEffects(Combatant owner) =>
        [.. owner.PendingEffects.Where(e => !_isResolvingPlay || e.AddedInPlay != _playSerial)];

    /// <summary>陣営が出す値1件への、待機効果の修正（倍率と加算の合計）と、この値で消費する待機効果を集める。状態は変えない。</summary>
    /// <exception cref="InvalidOperationException">待機効果が負の加算・負の倍率を返した場合。</exception>
    private (OutgoingTotal Total, PendingEffect[] Consumed) CollectModifications(Side owner, OutgoingValue value)
    {
        var multipliers = new List<int>();
        var addition = 0;
        var consumed = new List<PendingEffect>();
        foreach (var effect in ReactingPendingEffects(Get(owner)))
        {
            var modification = effect.ModifyOutgoing(value);
            if (modification.Addition < 0)
            {
                throw new InvalidOperationException($"待機効果 {effect.Key} が負の加算を返しました。");
            }

            if (modification.MultiplierPercent is { } percent)
            {
                if (percent < 0)
                {
                    throw new InvalidOperationException($"待機効果 {effect.Key} が負の倍率を返しました。");
                }

                multipliers.Add(percent);
            }

            addition += modification.Addition;
            if (modification.Consume)
            {
                consumed.Add(effect);
            }
        }

        return (new OutgoingTotal(multipliers.AsReadOnly(), addition), [.. consumed]);
    }

    private void RemovePendingEffects(Side owner, IReadOnlyList<PendingEffect> effects)
    {
        foreach (var effect in effects)
        {
            RemovePendingEffect(owner, effect);
        }
    }

    /// <summary>受けた陣営の待機効果に、決着しなかったダメージを通知する。途中で決着したら、残りには通知しない。</summary>
    private void NotifyDamageTaken(Side target, DamageContext context, DamageResult result)
    {
        foreach (var effect in ReactingPendingEffects(Get(target)))
        {
            RunHook(target, effect, hookContext => effect.OnDamageTaken(context, result, hookContext));
        }
    }

    /// <summary>
    /// 待機効果のフックを1つ呼ぶ。決着後や、先に呼んだフックで取り除かれた待機効果には呼ばない。
    /// フックの間だけ有効な操作（<see cref="PendingEffectContext"/>）を渡し、例外で抜けた場合も含めて終わったら無効にする。
    /// </summary>
    private void RunHook(Side owner, PendingEffect effect, Action<PendingEffectContext> hook)
    {
        if (IsOver || !Get(owner).ContainsPendingEffect(effect))
        {
            return;
        }

        var context = new PendingEffectContext(this, owner, effect);
        try
        {
            hook(context);
        }
        finally
        {
            context.Close();
        }
    }

    /// <summary>
    /// 自ターン開始の処理：通常の抽選 → 待機効果の自ターン開始のフック（追加抽選など）→ 次の自ターン開始が期限の待機効果の失効。
    /// 乱数は通常の抽選、フックの中の抽選の順に消費する。
    /// </summary>
    private void StartTurn(Side side)
    {
        _turnStartPlaySerial = _playSerial;
        var combatant = Get(side);
        var drawn = new List<Mana>(combatant.DrawCount);
        for (var i = 0; i < combatant.DrawCount; i++)
        {
            drawn.Add(DrawOne(combatant));
        }

        combatant.StartTurn(drawn);

        // 失効させるのは自ターン開始の時点で付いていたものだけ（フックで新たに付いたものは、その次の自ターン開始まで残す）。
        var expiring = combatant.PendingEffects.Where(e => e.Expiry == PendingEffectExpiry.OwnerNextTurnStart).ToArray();
        foreach (var effect in ReactingPendingEffects(combatant))
        {
            RunHook(side, effect, hookContext => effect.OnOwnerTurnStarted(hookContext));
        }

        RemovePendingEffects(side, expiring);
    }

    /// <summary>陣営の袋から1個引き、当ターン抽選分の実マナにする。</summary>
    private Mana DrawOne(Combatant combatant) => new(new ManaId(_nextManaId++), combatant.Bag.Draw(_random), IsCarried: false);
}
