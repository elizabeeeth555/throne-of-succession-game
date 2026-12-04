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

    /// <summary>
    /// 本体の解決で待機効果を付けられるか。同名の待機効果が残っている間は false で、即時効果だけを解決する（M4-BAT-004）。
    /// 合法性の判定（<see cref="PlayLegality"/>）が、効果の宣言（<see cref="IPendingEffectSource"/>）と使う陣営の待機効果から決める。
    /// </summary>
    public bool CanAttachPendingEffect { get; internal init; } = true;
}
