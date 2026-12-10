namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 非復元で引くマナ袋。空になったら補充用構成で詰め直す。
/// 既定では中身の並び順を持たず、引くたびに残りから乱数で1個選ぶ（色ごとの残量だけが意味を持つ。英雄の袋）。
/// 順列を公開する袋（<see cref="IsSequenceRevealed"/>。敵の袋。M4-BAT-002）は、袋の構成をシャッフルした順列を先に確定させ、先頭から引く。
/// 次回の通常抽選に現袋が足りなくなった時点で予約袋をシャッフル生成し、その順列も公開する（予約袋は再シャッフルしない）。
/// </summary>
public sealed class ManaBag
{
    private readonly ManaColor[] _refillComposition;
    private readonly List<ManaColor> _contents;

    // 順列を公開する袋だけが使う。_contents は先頭が次に引く個体の順列、_reserve は生成済みの予約袋（未生成なら null）。
    private readonly int _normalDrawCount;
    private List<ManaColor>? _reserve;

    /// <param name="refillComposition">戦闘開始時の中身であり、空になったときに補充する構成。</param>
    public ManaBag(IEnumerable<ManaColor> refillComposition)
    {
        ArgumentNullException.ThrowIfNull(refillComposition);
        _refillComposition = [.. refillComposition];
        if (_refillComposition.Length == 0)
        {
            // 空の構成では補充しても引けず、抽選数を満たせない。
            throw new ArgumentException("マナ袋の構成が空です。", nameof(refillComposition));
        }

        _contents = [.. _refillComposition];
        // 内部の配列をキャストで書き換えられないよう、読み取り専用のビューで公開する。
        RefillComposition = Array.AsReadOnly(_refillComposition);
    }

    /// <summary>途中の状態の袋を作る。</summary>
    /// <param name="refillComposition">空になったときに補充する構成。</param>
    /// <param name="contents">今残っている中身（空でもよい）。</param>
    internal ManaBag(IEnumerable<ManaColor> refillComposition, IEnumerable<ManaColor> contents)
        : this(refillComposition)
    {
        ArgumentNullException.ThrowIfNull(contents);
        _contents.Clear();
        _contents.AddRange(contents);
    }

    private ManaBag(IEnumerable<ManaColor> refillComposition, IEnumerable<ManaColor> contents, int normalDrawCount, IEnumerable<ManaColor>? reserve)
        : this(refillComposition, contents)
    {
        IsSequenceRevealed = true;
        _normalDrawCount = normalDrawCount;
        _reserve = reserve is null ? null : [.. reserve];
    }

    /// <summary>
    /// 順列を公開する袋を作る。補充用構成をシャッフルした順列を確定させ、次回の通常抽選に足りなければ予約袋も生成する。
    /// 乱数が同じ状態なら同じ順列になる。
    /// </summary>
    /// <param name="refillComposition">戦闘開始時の中身であり、補充用構成。</param>
    /// <param name="normalDrawCount">通常抽選の個数（予約袋を生成する基準）。</param>
    /// <param name="random">順列のシャッフルに使う乱数。</param>
    internal static ManaBag CreateShuffled(IEnumerable<ManaColor> refillComposition, int normalDrawCount, Random random)
    {
        ArgumentNullException.ThrowIfNull(random);
        var bag = CreateOrdered(refillComposition, normalDrawCount, refillComposition);
        bag._contents.Clear();
        bag._contents.AddRange(Shuffled(bag._refillComposition, random));
        bag.EnsureReserve(random);
        return bag;
    }

    /// <summary>順列を公開する袋を、決めた順列の中身（先頭が次に引く個体）で作る。予約袋はまだない。</summary>
    internal static ManaBag CreateOrdered(IEnumerable<ManaColor> refillComposition, int normalDrawCount, IEnumerable<ManaColor> contents) =>
        new(refillComposition, contents, normalDrawCount, reserve: null);

    /// <summary>補充用構成も中身も同じ別の袋を作る。</summary>
    internal ManaBag Copy() => IsSequenceRevealed
        ? new(_refillComposition, _contents, _normalDrawCount, _reserve)
        : new(_refillComposition, _contents);

    /// <summary>順列を公開する袋か（敵の袋）。英雄の袋は公開しない。</summary>
    public bool IsSequenceRevealed { get; }

    /// <summary>
    /// これから引く順の公開順列（先頭が次に引く個体）。現袋の残りに、生成済みの予約袋が続く。
    /// 予約袋が未生成なら、現袋の残りだけ（その先は未定）。順列を公開しない袋は空。
    /// </summary>
    public IReadOnlyList<ManaColor> UpcomingSequence =>
        IsSequenceRevealed ? Array.AsReadOnly([.. _contents, .. _reserve ?? []]) : [];

    /// <summary>袋に残っているマナの個数。</summary>
    public int RemainingCount => _contents.Count;

    /// <summary>補充用構成。</summary>
    public IReadOnlyList<ManaColor> RefillComposition { get; }

    /// <summary>袋に残っている指定色の個数。</summary>
    public int CountOf(ManaColor color) => _contents.Count(c => c == color);

    /// <summary>
    /// 1個引く。袋が空なら先に補充用構成で詰め直すので、残りを引き切ってから不足分を補充袋から引く順になる。
    /// </summary>
    internal ManaColor Draw(Random random)
    {
        if (IsSequenceRevealed)
        {
            return DrawFromSequence(random);
        }

        if (_contents.Count == 0)
        {
            _contents.AddRange(_refillComposition);
        }

        var index = random.Next(_contents.Count);
        var color = _contents[index];
        _contents.RemoveAt(index);
        return color;
    }

    /// <summary>
    /// 順列の先頭から1個引く。現袋が空なら生成済みの予約袋へ切り替える（予約袋がなければ補充用構成から新袋を生成する）。
    /// 引いた後、次回の通常抽選に現袋が足りなければ予約袋を生成する。
    /// </summary>
    private ManaColor DrawFromSequence(Random random)
    {
        if (_contents.Count == 0)
        {
            if (_reserve is not null)
            {
                _contents.AddRange(_reserve);
                _reserve = null;
            }
            else
            {
                _contents.AddRange(Shuffled(_refillComposition, random));
            }
        }

        var color = _contents[0];
        _contents.RemoveAt(0);
        EnsureReserve(random);
        return color;
    }

    private void EnsureReserve(Random random)
    {
        if (_reserve is null && _contents.Count < _normalDrawCount)
        {
            _reserve = Shuffled(_refillComposition, random);
        }
    }

    // Fisher–Yates。乱数の消費は要素数-1回（範囲が1以下のときは進まない）。
    private static List<ManaColor> Shuffled(IEnumerable<ManaColor> source, Random random)
    {
        var list = source.ToList();
        for (var i = list.Count - 1; i > 0; i--)
        {
            var j = random.Next(i + 1);
            (list[i], list[j]) = (list[j], list[i]);
        }

        return list;
    }
}
