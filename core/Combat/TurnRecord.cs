namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カード1回の使用の記録。変更は新しい値として作り直す（記録の中身を後から書き換えない）。
/// </summary>
/// <param name="Instance">使った個体。</param>
/// <param name="CardId">種類ID。同じカードの別個体・強化版を同じ名前として数えるときに使う（M4-INS-001「連斬」）。</param>
/// <param name="Kind">カードの種類（固定。実際に与えた効果によらない）。</param>
/// <param name="Paid">支払った実マナ（印字コストの左から右の順）。色・持ち越し分か（プール由来）を含む。</param>
/// <param name="BodyDamage">
/// カード本体の解決で適用した直接ダメージの結果（適用した順）。独立のダメージは含めない（M4-INS-001「連斬」は直接ダメージだけを数える）。
/// </param>
public sealed record CardPlayRecord(
    CardInstanceId Instance,
    CardId CardId,
    CardKind Kind,
    IReadOnlyList<Mana> Paid,
    IReadOnlyList<DamageResult> BodyDamage);

/// <summary>
/// 陣営1つの、自ターン内の履歴。持ち主の次の自ターン開始で消す（それまでの相手ターン中は残る）。
/// 刻印の条件など、ターン内の使い方で決まる判定はここから計算し、効果ごとのカウンタは持たない（M4-INS-001）。
/// </summary>
public sealed class TurnRecord
{
    private readonly List<CardPlayRecord> _plays = [];

    internal TurnRecord()
    {
        // キャストで書き換えられないよう、読み取り専用のビューで公開する。
        Plays = _plays.AsReadOnly();
    }

    /// <summary>この自ターンに使ったカード（使った順）。</summary>
    public IReadOnlyList<CardPlayRecord> Plays { get; }

    /// <summary>
    /// この自ターンにバリアを得た合計（M4-INS-001「鉄壁」）。今のバリア残量とは別に持ち、相手に削られても減らない。
    /// </summary>
    public int BarrierGained { get; private set; }

    /// <summary>支払いを確定したカードを記録する。本体のダメージは解決しながら <see cref="AddBodyDamage"/> で足す。</summary>
    internal void AddPlay(CardInstance card, IReadOnlyList<Mana> paid) =>
        _plays.Add(new CardPlayRecord(card.Id, card.Definition.Id, card.Kind, paid, Array.AsReadOnly(Array.Empty<DamageResult>())));

    /// <summary>
    /// 最後に記録したカードの本体の直接ダメージの結果を足す。カード本体は支払いの直後に解決するので、解決中のカードは常に最後の記録になる。
    /// </summary>
    /// <exception cref="InvalidOperationException">カードの記録がない場合。</exception>
    internal void AddBodyDamage(DamageResult result)
    {
        if (_plays.Count == 0)
        {
            throw new InvalidOperationException("本体のダメージを記録するカードがありません。");
        }

        var last = _plays[^1];
        _plays[^1] = last with { BodyDamage = Array.AsReadOnly([.. last.BodyDamage, result]) };
    }

    /// <summary>バリアを得た量を合計に足す。</summary>
    internal void AddBarrierGained(int amount)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(amount);
        BarrierGained += amount;
    }

    internal void Clear()
    {
        _plays.Clear();
        BarrierGained = 0;
    }
}
