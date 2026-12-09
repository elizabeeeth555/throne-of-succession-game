namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 1回の使用（カード・固有行動）の記録。変更は新しい値として作り直す（記録の中身を後から書き換えない）。
/// </summary>
/// <param name="Used">
/// 使ったもの（カードの個体・固有行動）。カードなら個体と、その定義の種類ID（同じカードの別個体・強化版を同じ名前として数える。M4-INS-001「連斬」）を引ける。
/// </param>
/// <param name="Paid">支払った実マナ（印字コストの左から右の順）。色・持ち越し分か（プール由来）を含む。</param>
/// <param name="BodyDamage">
/// 本体の解決で適用した直接ダメージの結果（適用した順）。独立のダメージは含めない（M4-INS-001「連斬」は直接ダメージだけを数える）。
/// </param>
public sealed record PlayRecord(
    Playable Used,
    IReadOnlyList<Mana> Paid,
    IReadOnlyList<DamageResult> BodyDamage)
{
    /// <summary>使ったものの種類（固定。実際に与えた効果によらない）。</summary>
    public CardKind Kind => Used.Kind;

    /// <summary>この使用の「カード使用後の誘発」の段で誘発した、使った陣営の特性（誘発した順）。</summary>
    public IReadOnlyList<ICombatantTrait> Triggered { get; init; } = [];
}

/// <summary>
/// 陣営1つの、自ターン内の履歴。持ち主の次の自ターン開始で消す（それまでの相手ターン中は残る）。
/// 刻印の条件など、ターン内の使い方で決まる判定はここから計算し、効果ごとのカウンタは持たない（M4-INS-001）。
/// </summary>
public sealed class TurnRecord
{
    private readonly List<PlayRecord> _plays = [];

    internal TurnRecord()
    {
        // キャストで書き換えられないよう、読み取り専用のビューで公開する。
        Plays = _plays.AsReadOnly();
    }

    /// <summary>この自ターンに使ったもの（使った順）。</summary>
    public IReadOnlyList<PlayRecord> Plays { get; }

    /// <summary>
    /// この自ターンにバリアを得た合計（M4-INS-001「鉄壁」）。今のバリア残量とは別に持ち、相手に削られても減らない。
    /// </summary>
    public int BarrierGained { get; private set; }

    /// <summary>支払いを確定した使用を記録する。本体のダメージは解決しながら <see cref="AddBodyDamage"/> で足す。</summary>
    internal void AddPlay(Playable used, IReadOnlyList<Mana> paid) =>
        _plays.Add(new PlayRecord(used, paid, Array.AsReadOnly(Array.Empty<DamageResult>())));

    /// <summary>
    /// 最後に記録した使用の本体の直接ダメージの結果を足す。本体は支払いの直後に解決するので、解決中の使用は常に最後の記録になる。
    /// </summary>
    /// <exception cref="InvalidOperationException">使用の記録がない場合。</exception>
    internal void AddBodyDamage(DamageResult result)
    {
        if (_plays.Count == 0)
        {
            throw new InvalidOperationException("本体のダメージを記録する使用がありません。");
        }

        var last = _plays[^1];
        _plays[^1] = last with { BodyDamage = Array.AsReadOnly([.. last.BodyDamage, result]) };
    }

    /// <summary>最後に記録した使用の後に誘発した特性を足す。誘発は使用の解決中なので、解決中の使用は常に最後の記録になる。</summary>
    /// <exception cref="InvalidOperationException">使用の記録がない場合。</exception>
    internal void AddTriggeredTrait(ICombatantTrait trait)
    {
        if (_plays.Count == 0)
        {
            throw new InvalidOperationException("誘発を記録する使用がありません。");
        }

        var last = _plays[^1];
        _plays[^1] = last with { Triggered = Array.AsReadOnly([.. last.Triggered, trait]) };
    }

    /// <summary>同じ記録を持つ別の履歴を作る（記録は不変の値なので共有する）。</summary>
    internal TurnRecord Copy()
    {
        var copy = new TurnRecord { BarrierGained = BarrierGained };
        copy._plays.AddRange(_plays);
        return copy;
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
