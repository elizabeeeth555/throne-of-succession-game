namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 非復元で引くマナ袋。空になったら補充用構成で詰め直す。
/// 中身の並び順は持たず、引くたびに残りから乱数で1個選ぶ（色ごとの残量だけが意味を持つ）。
/// </summary>
public sealed class ManaBag
{
    private readonly ManaColor[] _refillComposition;
    private readonly List<ManaColor> _contents;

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

    /// <summary>補充用構成も中身も同じ別の袋を作る。</summary>
    internal ManaBag Copy() => new(_refillComposition, _contents);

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
        if (_contents.Count == 0)
        {
            _contents.AddRange(_refillComposition);
        }

        var index = random.Next(_contents.Count);
        var color = _contents[index];
        _contents.RemoveAt(index);
        return color;
    }
}
