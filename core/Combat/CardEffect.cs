namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カード固有の選択の基底。選択を受け付けるカード（固有行動を含む）の効果が派生型を定義し、<see cref="ICardEffect.FindError"/> で自分で検証する。
/// </summary>
public abstract record CardChoice;

/// <summary>
/// 効果が提示するランダムな候補1つの基底。候補を出すカードの効果が派生型を定義する。
/// 提示した候補と確定のときに作り直した候補を比べるので、値で比べられる型（値だけを持つ record）にする。
/// </summary>
public abstract record CardCandidate;

/// <summary>
/// カード・固有行動の効果。定義と同じく不変で、戦闘中の状態を持たない（状態は陣営の側に置く）。
/// 具体的な効果は戦闘の共通土台には置かず、呼び出し側（カタログ・敵の定義・テスト）が実装する。
/// </summary>
public interface ICardEffect
{
    /// <summary>
    /// 共通の判定（枠の数・重複・存在・使用制限・色）を通った使用について、このカード・固有行動に固有の合法性を判定する。状態は変えない。
    /// 固有の選択の検証もここで行い、選択を受け付けない効果は、選択が付いていたら不正とする。
    /// </summary>
    /// <returns>使えるなら null、使えないならその理由。</returns>
    string? FindError(Usage usage);

    /// <summary>合法と確定して支払いを済ませた使用について、本体の効果を解決する。</summary>
    void Resolve(Usage usage, EffectContext context);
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
    /// 同じ状態・同じ乱数の状態からは同じ候補を返す。固有の選択（<see cref="Usage.Choice"/>）によって候補を変えない。
    /// </summary>
    IReadOnlyList<CardCandidate> CreateCandidates(Usage usage, Random random);
}

/// <summary>
/// 1回の使用（カード・固有行動）の内容。合法性の判定と解決の両方に渡す。
/// 使う陣営は <see cref="UserSide"/> だけで表し、陣営の状態（<see cref="User"/>・<see cref="Opponent"/>）と解決の操作（<see cref="EffectContext"/>）はここから引く。
/// </summary>
public sealed record Usage
{
    private readonly Battle _battle;

    /// <param name="battle">使用する戦闘。</param>
    /// <param name="userSide">使う陣営（手番の陣営）。</param>
    /// <param name="used">使うもの（カードの個体・固有行動）。</param>
    /// <param name="paid">支払う実マナ（印字コストの左から右の順）。</param>
    /// <param name="choice">固有の選択。なければ null。</param>
    internal Usage(Battle battle, Side userSide, Playable used, IReadOnlyList<Mana> paid, CardChoice? choice)
    {
        _battle = battle;
        UserSide = userSide;
        Used = used;
        Paid = paid;
        Choice = choice;
    }

    /// <summary>使う陣営。</summary>
    public Side UserSide { get; }

    /// <summary>使う陣営の状態。</summary>
    public Combatant User => _battle.Get(UserSide);

    /// <summary>相手の陣営の状態。</summary>
    public Combatant Opponent => _battle.Get(Battle.Other(UserSide));

    /// <summary>使うもの（カードの個体・固有行動）。</summary>
    public Playable Used { get; }

    /// <summary>支払う実マナ（印字コストの左から右の順）。</summary>
    public IReadOnlyList<Mana> Paid { get; }

    /// <summary>固有の選択。なければ null。</summary>
    public CardChoice? Choice { get; }

    /// <summary>
    /// 効果が提示した候補（<see cref="ICandidateEffect"/>）。選択はこの中から選ぶ。候補を出さないものでは空。
    /// </summary>
    public IReadOnlyList<CardCandidate> Candidates { get; init; } = [];
}

/// <summary>
/// 効果の解決で状態を変えるための操作。<see cref="Battle"/> が解決のたびに用意し、効果はこれを通してだけ状態を変える。
/// 有効なのは <see cref="ICardEffect.Resolve"/> の間だけ。効果が保持して後で使うと、勝敗の判定を通らずに状態が変わってしまうため、解決が終わったら無効にする。
/// 解決の途中で勝敗が決まったら、以降の操作は状態を変えない（M4-BAT-004「勝敗が確定した時点で以降の処理をしない」）。
/// </summary>
public sealed class EffectContext
{
    private readonly Battle _battle;
    private readonly Usage _usage;
    private bool _isClosed;

    internal EffectContext(Battle battle, Usage usage)
    {
        _battle = battle;
        _usage = usage;
    }

    /// <summary>
    /// 使う陣営から相手にダメージを与える。勝敗はダメージを適用するたびに判定される。
    /// 発生源の軸（直接か独立か）と軽減の軸（通常かバリア無視か）は別々に指定する。
    /// 本体のダメージは直接で、普通は通常ダメージとしてバリアが先に吸収する（M4-BAT-001/003/004）。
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
        ThrowIfClosed();
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        var context = new DamageContext(_usage.UserSide, _usage.Used, origin, mitigation, piercing);
        if (_battle.IsOver)
        {
            return default;
        }

        return _battle.ApplyDamage(Battle.Other(_usage.UserSide), amount, context, recordAsBodyDamage: origin == DamageOrigin.Direct);
    }

    /// <summary>使う陣営がバリアを得る。得た量はターン内の履歴の合計にも足す。既に勝敗が決まっていれば何もしない。</summary>
    /// <exception cref="InvalidOperationException">解決が終わった後に呼んだ場合。</exception>
    public void GainBarrier(int amount)
    {
        ThrowIfClosed();
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        if (_battle.IsOver)
        {
            return;
        }

        var user = _usage.User;
        user.GainBarrier(amount);
        user.TurnRecord.AddBarrierGained(amount);
    }

    /// <summary>解決の終了時に呼び、以後の操作を拒否する。</summary>
    internal void Close() => _isClosed = true;

    private void ThrowIfClosed()
    {
        if (_isClosed)
        {
            throw new InvalidOperationException("効果の解決は終わっています。");
        }
    }
}
