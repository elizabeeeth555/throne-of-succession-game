namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 解決の途中で状態を変えるための操作の共通部分。<see cref="Battle"/> が解決（カード・固有行動の本体、待機効果のフック）のたびに用意し、
/// 効果はこれを通してだけ状態を変える。
/// 有効なのは解決の間だけ。効果が保持して後で使うと、勝敗の判定を通らずに状態が変わってしまうため、解決が終わったら無効にする。
/// 解決の途中で勝敗が決まったら、以降の操作は状態を変えない（M4-BAT-004「勝敗が確定した時点で以降の処理をしない」）。
/// この2つの確認は、状態を変えるすべての操作が <see cref="TryBeginOperation"/> を通ることで1か所にまとめる。
/// </summary>
public abstract class ResolutionContext
{
    private bool _isClosed;

    private protected ResolutionContext(Battle battle, Side actor)
    {
        Battle = battle;
        Actor = actor;
    }

    /// <summary>操作する陣営（カード・固有行動を使う陣営、または待機効果の持ち主）。</summary>
    public Side Actor { get; }

    private protected Battle Battle { get; }

    /// <summary>
    /// 操作する陣営が袋から1個追加で引く。当ターン抽選と同じ扱いで、使え、保存もできる。既に勝敗が決まっていれば何もしない。
    /// </summary>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合、操作する陣営が手番でない場合。</exception>
    public void DrawMana()
    {
        if (!TryBeginOperation())
        {
            return;
        }

        Battle.DrawMana(Actor);
    }

    /// <summary>解決の終了時に呼び、以後の操作を拒否する。</summary>
    internal void Close() => _isClosed = true;

    /// <summary>
    /// 状態を変える操作の前に必ず呼ぶ。解決が終わっていれば例外、既に勝敗が決まっていれば false（何もしない）。
    /// </summary>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合。</exception>
    private protected bool TryBeginOperation()
    {
        if (_isClosed)
        {
            throw new InvalidOperationException("効果の解決は終わっています。");
        }

        return !Battle.IsOver;
    }
}

/// <summary>
/// カード・固有行動の本体の解決で状態を変えるための操作。有効なのは <see cref="ICardEffect.Resolve"/> の間だけ。
/// </summary>
public sealed class EffectContext : ResolutionContext
{
    private readonly Usage _usage;

    internal EffectContext(Battle battle, Usage usage)
        : base(battle, usage.UserSide)
    {
        _usage = usage;
    }

    /// <summary>
    /// 使う陣営から相手にダメージを与える。勝敗はダメージを適用するたびに判定される。
    /// 発生源の軸（直接か独立か）と軽減の軸（通常かバリア無視か）は別々に指定する。
    /// 本体のダメージは直接で、普通は通常ダメージとしてバリアが先に吸収する（M4-BAT-001/003/004）。
    /// 使う陣営の待機効果が、基礎値を修正することがある（<see cref="PendingEffect.ModifyOutgoing"/>）。
    /// 直接ダメージの結果は、使う陣営のターン内の履歴（<see cref="PlayRecord.BodyDamage"/>）に記録する。独立のダメージは記録しない。
    /// </summary>
    /// <param name="amount">固有の基礎値。</param>
    /// <param name="origin">直接か独立か。</param>
    /// <param name="mitigation">軽減の種類。</param>
    /// <param name="piercing">通常ダメージのうち、バリアに吸収されずにHPへ通す最大量（<see cref="DamageContext.Piercing"/>）。</param>
    /// <returns>適用した結果。既に勝敗が決まっていて適用しなかった場合は、すべて0。</returns>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合。</exception>
    public DamageResult DealDamage(int amount, DamageOrigin origin, DamageMitigation mitigation, int piercing = 0)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        var context = new DamageContext(_usage.UserSide, _usage.Used, origin, mitigation, piercing);
        if (!TryBeginOperation())
        {
            return default;
        }

        return Battle.ApplyDamage(Battle.Other(_usage.UserSide), amount, context, _usage);
    }

    /// <summary>
    /// 使う陣営がバリアを得る。使う陣営の待機効果が、基礎値を修正することがある（<see cref="PendingEffect.ModifyOutgoing"/>）。
    /// 得た量はターン内の履歴の合計にも足す。既に勝敗が決まっていれば何もしない。
    /// </summary>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合。</exception>
    public void GainBarrier(int amount)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        if (!TryBeginOperation())
        {
            return;
        }

        Battle.GainBarrier(_usage.UserSide, amount, _usage);
    }

    /// <summary>
    /// 使う陣営に待機効果を付ける。同名の待機効果が残っていて付けられない使用（<see cref="Usage.CanAttachPendingEffect"/>）では付けず、
    /// それを使用の失敗にはしない（即時効果だけを解決する。M4-BAT-004）。既に勝敗が決まっていれば何もしない。
    /// </summary>
    /// <returns>付けたら true。</returns>
    /// <exception cref="InvalidOperationException">
    /// 解決が終わった後に呼んだ場合、効果が待機効果を宣言していない（<see cref="IPendingEffectSource"/> でない）か、宣言と別のキーの待機効果を付けようとした場合。
    /// </exception>
    public bool AddPendingEffect(PendingEffect effect)
    {
        ArgumentNullException.ThrowIfNull(effect);
        // 同名の扱いは宣言したキーで判定するので、宣言と違うキーを付けさせない。
        if (_usage.Used.Effect is not IPendingEffectSource source || source.PendingEffectKey != effect.Key)
        {
            throw new InvalidOperationException($"待機効果 {effect.Key} は、この効果が宣言した待機効果ではありません。");
        }

        if (!TryBeginOperation() || !_usage.CanAttachPendingEffect)
        {
            return false;
        }

        return Battle.TryAddPendingEffect(_usage.UserSide, effect);
    }
}

/// <summary>
/// 待機効果のフック（<see cref="PendingEffect.OnDamageTaken"/>・<see cref="PendingEffect.OnOwnerTurnStarted"/>）で状態を変えるための操作。
/// 有効なのはフックの間だけ。
/// </summary>
public sealed class PendingEffectContext : ResolutionContext
{
    private readonly PendingEffect _effect;

    internal PendingEffectContext(Battle battle, Side owner, PendingEffect effect)
        : base(battle, owner)
    {
        _effect = effect;
    }

    /// <summary>このフックを受けた待機効果を消費して取り除く。既に勝敗が決まっていれば何もしない。</summary>
    /// <exception cref="InvalidOperationException">フックが終わった後に呼んだ場合。</exception>
    public void Consume()
    {
        if (!TryBeginOperation())
        {
            return;
        }

        Battle.RemovePendingEffect(Actor, _effect);
    }

    /// <summary>
    /// 持ち主に待機効果を付ける（元の待機効果から次の段に引き継がれる、別のキーの効果。M4-BAT-004）。
    /// 同じキーの待機効果が残っていれば付けない（重ならない）。既に勝敗が決まっていれば何もしない。
    /// </summary>
    /// <returns>付けたら true。</returns>
    /// <exception cref="InvalidOperationException">フックが終わった後に呼んだ場合。</exception>
    public bool AddPendingEffect(PendingEffect effect)
    {
        ArgumentNullException.ThrowIfNull(effect);
        if (!TryBeginOperation())
        {
            return false;
        }

        return Battle.TryAddPendingEffect(Actor, effect);
    }
}
