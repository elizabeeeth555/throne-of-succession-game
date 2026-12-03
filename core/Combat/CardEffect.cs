namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カード固有の選択の基底。選択を受け付けるカードの効果が派生型を定義し、<see cref="ICardEffect.FindError"/> で自分で検証する。
/// </summary>
public abstract record CardChoice;

/// <summary>
/// 効果が提示するランダムな候補1つの基底。候補を出すカードの効果が派生型を定義する。
/// 提示した候補と確定のときに作り直した候補を比べるので、値で比べられる型（値だけを持つ record）にする。
/// </summary>
public abstract record CardCandidate;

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

/// <summary>
/// ランダムな候補を提示してから選ばせるカードの効果（M4-BAT-004「ランダム候補はモーダル開閉だけで引き直せない」）。
/// 候補は、合法性の判定・提示では戦闘の乱数の状態を写した別の乱数で作り、戦闘の乱数を進めない。
/// 使用を確定したときは、支払いの確定の直前に戦闘の乱数で作り直す。同じ状態から同じ順に消費するので、提示と同じ候補になる。
/// </summary>
public interface ICandidateEffect : ICardEffect
{
    /// <summary>
    /// 候補を作る。乱数は <paramref name="random"/> だけから引き、状態は変えない。
    /// 同じ状態・同じ乱数の状態からは同じ候補を返す。カード固有の選択（<see cref="CardPlay.Choice"/>）によって候補を変えない。
    /// </summary>
    IReadOnlyList<CardCandidate> CreateCandidates(CardPlay play, Random random);
}

/// <summary>カード1回の使用の内容。合法性の判定と解決の両方に渡す。</summary>
/// <param name="User">カードを使う陣営（手番の陣営）。</param>
/// <param name="Opponent">相手の陣営。</param>
/// <param name="Card">使う個体。</param>
/// <param name="Paid">支払う実マナ（印字コストの左から右の順）。</param>
/// <param name="Choice">カード固有の選択。なければ null。</param>
public sealed record CardPlay(Combatant User, Combatant Opponent, CardInstance Card, IReadOnlyList<Mana> Paid, CardChoice? Choice)
{
    /// <summary>
    /// 効果が提示した候補（<see cref="ICandidateEffect"/>）。選択はこの中から選ぶ。候補を出さないカードでは空。
    /// </summary>
    public IReadOnlyList<CardCandidate> Candidates { get; init; } = [];
}

/// <summary>
/// カード効果の解決で状態を変えるための操作。<see cref="Battle"/> が解決のたびに用意し、効果はこれを通してだけ状態を変える。
/// 有効なのは <see cref="ICardEffect.Resolve"/> の間だけ。効果が保持して後で使うと、勝敗の判定を通らずに状態が変わってしまうため、解決が終わったら無効にする。
/// 解決の途中で勝敗が決まったら、以降の操作は状態を変えない（M4-BAT-004「勝敗が確定した時点で以降の処理をしない」）。
/// </summary>
public sealed class EffectContext
{
    private readonly Battle _battle;
    private readonly CardPlay _play;
    private readonly Side _userSide;
    private bool _isClosed;

    internal EffectContext(Battle battle, CardPlay play)
    {
        _battle = battle;
        _play = play;
        _userSide = battle.ActiveSide;
    }

    /// <summary>
    /// このカードを使う陣営から相手にダメージを与える。勝敗はダメージを適用するたびに判定される。
    /// 発生源の軸（直接か独立か）と軽減の軸（通常かバリア無視か）は別々に指定する。
    /// カード本体のダメージは直接で、普通は通常ダメージとしてバリアが先に吸収する（M4-BAT-001/003/004）。
    /// 直接ダメージの結果は、使う陣営のターン内の履歴（<see cref="CardPlayRecord.BodyDamage"/>）に記録する。独立のダメージは記録しない。
    /// </summary>
    /// <param name="amount">カード固有の基礎値。</param>
    /// <param name="origin">直接か独立か。</param>
    /// <param name="mitigation">軽減の種類。</param>
    /// <param name="piercing">通常ダメージのうち、バリアに吸収されずにHPへ通す最大量（<see cref="DamageContext.Piercing"/>）。</param>
    /// <returns>適用した結果。既に勝敗が決まっていて適用しなかった場合は、すべて0。</returns>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合。</exception>
    public DamageResult DealDamage(int amount, DamageOrigin origin, DamageMitigation mitigation, int piercing = 0)
    {
        ThrowIfClosed();
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        var context = new DamageContext(_userSide, _play.Card, origin, mitigation, piercing);
        if (_battle.IsOver)
        {
            return default;
        }

        return _battle.ApplyDamage(Battle.Other(_userSide), amount, context, recordAsBodyDamage: origin == DamageOrigin.Direct);
    }

    /// <summary>カードを使う陣営がバリアを得る。得た量はターン内の履歴の合計にも足す。既に勝敗が決まっていれば何もしない。</summary>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合。</exception>
    public void GainBarrier(int amount)
    {
        ThrowIfClosed();
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        if (_battle.IsOver)
        {
            return;
        }

        _play.User.GainBarrier(amount);
        _play.User.TurnRecord.AddBarrierGained(amount);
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
