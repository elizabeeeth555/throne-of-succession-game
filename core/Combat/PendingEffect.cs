namespace ThroneOfSuccession.Core.Combat;

/// <summary>待機効果の期限。SPECに出てくる時点だけを持つ。</summary>
public enum PendingEffectExpiry
{
    /// <summary>持ち主の次の自ターン開始で失効する（その自ターン開始のフック〈<see cref="PendingEffect.OnOwnerTurnStarted"/>〉は受け取る）。</summary>
    OwnerNextTurnStart,

    /// <summary>直後の相手ターンの終了で失効する（持ち主の自ターンに付けたなら、その次の相手ターンの終了）。</summary>
    NextOpponentTurnEnd,

    /// <summary>
    /// 持ち主の次の自ターンの終了で失効する（持ち主の自ターンに付けたなら、その自ターンは越えて、次の自ターンの終了）。
    /// 付けた自ターンの終了では失効しない。
    /// </summary>
    OwnerNextTurnEnd,
}

/// <summary>待機効果が修正する、出す値の種類。</summary>
public enum OutgoingValueKind
{
    /// <summary>相手に与えるダメージ。</summary>
    Damage,

    /// <summary>自分が得るバリア。</summary>
    Barrier,
}

/// <summary>
/// 待機効果の持ち主が出す値1件（修正の前）。待機効果はこれを見て修正するかを決める。
/// </summary>
/// <param name="Kind">ダメージかバリアか。</param>
/// <param name="BaseAmount">効果が確定した基礎値（M4-BAT-004「カード固有の基礎値」）。</param>
/// <param name="Body">値を出したカード・固有行動の使用。カード・固有行動の本体によらない値では null。</param>
/// <param name="Damage">ダメージの文脈。バリアでは null。</param>
public readonly record struct OutgoingValue(OutgoingValueKind Kind, int BaseAmount, Usage? Body, DamageContext? Damage);

/// <summary>
/// 待機効果1つによる、出す値の修正。値の修正と「この待機効果を消費するか」は別々に返す（修正しなくても消費する効果、修正しても消費しない効果がある）。
/// 消費する場合は、修正した値を適用した直後に取り除く。
/// 計算の順番は M4-BAT-004「倍率強化を先に計算し加算型を後に適用」：基礎値に倍率をかけ（端数は切り捨て）、その後で加算を足す。
/// </summary>
/// <param name="Addition">加算の段で足す量。</param>
/// <param name="Consume">この値を出したことで消費するか。</param>
/// <param name="MultiplierPercent">倍率の段でかける倍率（百分率。150 なら1.5倍）。倍率で修正しないなら null。</param>
public readonly record struct OutgoingModification(int Addition, bool Consume, int? MultiplierPercent = null)
{
    /// <summary>修正も消費もしない。</summary>
    public static OutgoingModification None => default;
}

/// <summary>
/// 待機効果（M4-BAT-004）。持ち主の陣営（<see cref="Combatant.PendingEffects"/>）に付き、期限（<see cref="Expiry"/>）か消費で取り除かれる。
/// 状態を変えたものは新しい値として作り直す、複製できるデータにする（中身を後から書き換えない）。
/// 具体的な待機効果は戦闘の共通土台には置かず、呼び出し側（カタログ・テスト）が派生型を定義する。
/// フックはSPECが必要とする時点だけに絞り、既定ではどれも何もしない。
/// 1回の使用の解決中に付いた待機効果は、その使用自身（値の修正・使用による消費・受けたダメージ）には反応しない（「次のカード」は付けたカードを含まない）。
/// </summary>
public abstract record PendingEffect
{
    /// <summary>
    /// 識別キー。同じ持ち主には同じキーの待機効果を1つだけ付ける（M4-BAT-004「同名の待機効果」）。
    /// 2段目の待機効果（元の待機効果から引き継がれる効果）は、元とは別のキーにする。
    /// </summary>
    public abstract PendingEffectKey Key { get; }

    public abstract PendingEffectExpiry Expiry { get; }

    /// <summary>付けたときに解決中だった使用の通し番号（解決中でなければ、その時点の最後の番号）。付けた使用自身に反応させないために使う。</summary>
    internal int AddedInPlay { get; init; }

    /// <summary>
    /// 持ち主が出す値（ダメージ・バリア）を修正するか。倍率の段でかけ、加算の段で足す（M4-BAT-004）。状態は変えない。
    /// </summary>
    public virtual OutgoingModification ModifyOutgoing(OutgoingValue value) => OutgoingModification.None;

    /// <summary>持ち主がカード・固有行動を使い、その本体を解決し終えたときに、この使用で消費するか。状態は変えない。</summary>
    public virtual bool IsConsumedBy(Usage usage) => false;

    /// <summary>
    /// 持ち主がダメージを受けた。決着しなかったダメージだけを、文脈と結果つきで受け取る（勝敗が確定した時点で以降の処理をしない。M4-BAT-004）。
    /// </summary>
    public virtual void OnDamageTaken(DamageContext context, DamageResult result, PendingEffectContext effectContext)
    {
    }

    /// <summary>
    /// 次の自ターン開始のフックで追加で引くと確定している個数（既定は0）。
    /// 順列表示の「次回抽選個体」の強調数に足す（M4-BAT-002）。自ターン開始で失効する待機効果（<see cref="PendingEffectExpiry.OwnerNextTurnStart"/>）だけが数えられる。
    /// </summary>
    public virtual int ScheduledExtraDraws => 0;

    /// <summary>持ち主の自ターンが始まった。通常の抽選の後に呼ぶ。</summary>
    public virtual void OnOwnerTurnStarted(PendingEffectContext effectContext)
    {
    }
}

/// <summary>
/// 待機効果を付けるカード・固有行動の効果が、付ける待機効果について宣言する（M4-BAT-004「同名の待機効果」）。
/// 同名の待機効果が残っている間の扱いは、この宣言をもとに共通の合法性の判定1か所で決める。
/// </summary>
public interface IPendingEffectSource : ICardEffect
{
    /// <summary>本体の解決で付ける待機効果のキー。解決で付けられるのは、このキーの待機効果だけ。</summary>
    PendingEffectKey PendingEffectKey { get; }

    /// <summary>
    /// 即時効果（ダメージ・バリア・抽選など）を持つか。持たない（待機効果だけの）カードは、同名の待機効果が残っている間は使えない。
    /// 持つカードは使え、即時効果だけを解決する（待機効果は付けない）。
    /// </summary>
    bool HasImmediateEffect { get; }
}
