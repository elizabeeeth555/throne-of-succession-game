namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カード固有の選択の基底。選択を受け付けるカードの効果が派生型を定義し、<see cref="ICardEffect.FindError"/> で自分で検証する。
/// </summary>
public abstract record CardChoice;

/// <summary>
/// カード効果。定義と同じく不変で、戦闘中の状態を持たない（状態は陣営の側に置く）。
/// 具体的な効果は戦闘の共通土台には置かず、呼び出し側（カタログ・テスト）が実装する。
/// </summary>
public interface ICardEffect
{
    /// <summary>
    /// 共通の判定（枠の数・重複・存在・使用済み・色）を通った使用について、このカード固有の合法性を判定する。状態は変えない。
    /// 固有の選択の検証もここで行い、選択を受け付けない効果は、選択が付いていたら不正とする。
    /// </summary>
    /// <returns>使えるなら null、使えないならその理由。</returns>
    string? FindError(CardPlay play);

    /// <summary>合法と確定して支払いを済ませた使用について、カード本体の効果を解決する。</summary>
    void Resolve(CardPlay play, EffectContext context);
}

/// <summary>カード1回の使用の内容。合法性の判定と解決の両方に渡す。</summary>
/// <param name="User">カードを使う陣営（手番の陣営）。</param>
/// <param name="Opponent">相手の陣営。</param>
/// <param name="Card">使う個体。</param>
/// <param name="Paid">支払う実マナ（印字コストの左から右の順）。</param>
/// <param name="Choice">カード固有の選択。なければ null。</param>
public sealed record CardPlay(Combatant User, Combatant Opponent, CardInstance Card, IReadOnlyList<Mana> Paid, CardChoice? Choice);

/// <summary>
/// カード効果の解決で状態を変えるための操作。<see cref="Battle"/> が解決のたびに用意し、効果はこれを通してだけ状態を変える。
/// 有効なのは <see cref="ICardEffect.Resolve"/> の間だけ。効果が保持して後で使うと、勝敗の判定を通らずに状態が変わってしまうため、解決が終わったら無効にする。
/// </summary>
public sealed class EffectContext
{
    private readonly Combatant _user;
    private readonly Combatant _opponent;
    private bool _isClosed;

    internal EffectContext(Combatant user, Combatant opponent)
    {
        _user = user;
        _opponent = opponent;
    }

    /// <summary>
    /// 相手にカード本体の直接ダメージを与える。強化マナ・刻印など、カードとは独立した発生源のダメージは直接ダメージではない。
    /// 直接か独立かと、バリアで軽減される通常ダメージかバリアを無視するかは別の軸で、このダメージは通常ダメージとしてバリアが先に吸収する（M4-BAT-001/003/004）。
    /// </summary>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合。</exception>
    public void DealDamage(int amount)
    {
        ThrowIfClosed();
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        _opponent.TakeDamage(amount);
    }

    /// <summary>カードを使う陣営がバリアを得る。</summary>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合。</exception>
    public void GainBarrier(int amount)
    {
        ThrowIfClosed();
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        _user.GainBarrier(amount);
    }

    /// <summary>解決の終了時に呼び、以後の操作を拒否する。</summary>
    internal void Close() => _isClosed = true;

    private void ThrowIfClosed()
    {
        if (_isClosed)
        {
            throw new InvalidOperationException("カード効果の解決は終わっています。");
        }
    }
}
