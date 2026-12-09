namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 陣営の特性。カード・固有行動とは別に陣営が戦闘中ずっと持ち、決まった時点で誘発する（王の号令〈M4-ENEMY-003〉など）。
/// 定義と同じく不変で、戦闘中の状態を持たない。誘発の条件はターン内の履歴（<see cref="TurnRecord"/>）などの陣営の状態から判定する。
/// 具体的な特性は戦闘の共通土台には置かず、呼び出し側（敵の定義・テスト）が実装する。
/// </summary>
public interface ICombatantTrait
{
    /// <summary>
    /// 持ち主がカード・固有行動を使い、本体と強化マナの段を解決し終えた後の「カード使用後の誘発」の段（M4-BAT-004）で呼ぶ。
    /// 使った記録は既に持ち主のターン内の履歴の最後にある。決着していれば呼ばない。
    /// 状態は <paramref name="context"/> を通してだけ変え、変えたら（誘発したら）その使用の記録に残る（<see cref="PlayRecord.Triggered"/>）。
    /// </summary>
    void OnAfterPlay(Usage usage, TraitContext context);
}

/// <summary>
/// 陣営の特性（<see cref="ICombatantTrait"/>）の誘発で状態を変えるための操作。有効なのは誘発の呼び出しの間だけ。
/// </summary>
public sealed class TraitContext : ResolutionContext
{
    internal TraitContext(Battle battle, Side owner)
        : base(battle, owner)
    {
    }

    /// <summary>この呼び出しで状態を変える操作をしたか（特性が誘発したか）。</summary>
    internal bool HasOperated { get; private set; }

    /// <summary>
    /// 特性の持ち主がバリアを得る。カード・固有行動の本体によらない値なので、次のカードへの加算（基本補助・増幅など）は乗らない。
    /// 得た量はターン内の履歴の合計にも足す。既に勝敗が決まっていれば何もしない。
    /// </summary>
    /// <exception cref="InvalidOperationException">呼び出しが終わった後に呼んだ場合。</exception>
    public void GainBarrier(int amount)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        if (!TryBeginOperation())
        {
            return;
        }

        HasOperated = true;
        Battle.GainBarrier(Actor, amount, body: null);
    }
}
