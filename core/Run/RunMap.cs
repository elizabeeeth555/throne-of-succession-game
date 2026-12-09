using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Run;

/// <summary>マスの種類（M4-MAP-001）。イベント・施設の中身はそれぞれの画面・処理が扱う。</summary>
public enum MapNodeKind
{
    NormalBattle,
    EliteBattle,
    KingBattle,

    /// <summary>カード獲得（通常イベント）。</summary>
    CardAcquisition,

    /// <summary>マナ工房（通常イベント）。</summary>
    ManaWorkshop,

    /// <summary>刻印工房（通常イベント）。</summary>
    InscriptionWorkshop,

    /// <summary>行商人。</summary>
    Merchant,

    /// <summary>治癒の泉。</summary>
    HealingSpring,

    /// <summary>王門の支度場。</summary>
    KingsGate,
}

/// <summary>
/// マスの位置。<see cref="Row"/> は01〜13の番号（王戦は <see cref="RunMap.KingRow"/>）、<see cref="Lane"/> は分岐の枝の番号（0から。分岐していない行は0だけ）。
/// </summary>
public readonly record struct MapNodeId(int Row, int Lane)
{
    public override string ToString() => $"{Row:00}-{Lane}";
}

/// <summary>マス1つ。エリート戦・王戦の敵は入場前に確認できるよう生成時に決める。通常戦の敵は入場時に決める（<see cref="RunState.MoveTo"/>）。</summary>
public sealed record MapNode(MapNodeId Id, MapNodeKind Kind, EnemyId? Enemy)
{
    public bool IsBattle => Kind is MapNodeKind.NormalBattle or MapNodeKind.EliteBattle or MapNodeKind.KingBattle;
}

/// <summary>
/// ランのマップ（M4-MAP-001）。ラン開始時に一度生成して固定する。13マス＋王戦で、02〜04（3枝）・06〜07（2枝）・10〜11（2枝）が分岐し、
/// 分岐の中では選んだ枝を進み、分岐の終わり（4→5、7→8、11→12）で合流する。移動は現在地から接続された次のマスだけで、後戻りはない。
/// </summary>
public sealed class RunMap
{
    /// <summary>番号の付くマスの最後（王門の支度場）。</summary>
    public const int LastRow = 13;

    /// <summary>王戦のマスの行。13マスの外で、支度場から進む。</summary>
    public const int KingRow = LastRow + 1;

    private static readonly MapNodeKind[] NormalEvents = [MapNodeKind.CardAcquisition, MapNodeKind.ManaWorkshop, MapNodeKind.InscriptionWorkshop];

    /// <summary>行（01〜王戦）ごとの枝の数。<see cref="Generate"/> の形と合わせる。</summary>
    private static readonly int[] LaneCounts = [1, 3, 3, 3, 1, 2, 2, 1, 1, 2, 2, 1, 1, 1];

    private readonly Dictionary<MapNodeId, MapNode> _byId;

    internal RunMap(IEnumerable<MapNode> nodes)
    {
        ArgumentNullException.ThrowIfNull(nodes);
        Nodes = Array.AsReadOnly(nodes.OrderBy(n => n.Id.Row).ThenBy(n => n.Id.Lane).ToArray());
        _byId = Nodes.ToDictionary(n => n.Id);
    }

    /// <summary>すべてのマス（行→枝の順）。</summary>
    public IReadOnlyList<MapNode> Nodes { get; }

    /// <exception cref="KeyNotFoundException">マップにない位置の場合。</exception>
    public MapNode Get(MapNodeId id) =>
        _byId.TryGetValue(id, out var node) ? node : throw new KeyNotFoundException($"マス {id} はありません。");

    /// <summary>
    /// 現在地から進める次のマス。分岐の中では同じ枝の次のマスだけ、それ以外では次の行のすべての枝（分岐の始まりなら選べる枝すべて）。
    /// </summary>
    /// <param name="current">現在地。ランの開始直後（まだどのマスにも入っていない）は null で、01へ進める。</param>
    public IReadOnlyList<MapNode> NextOf(MapNodeId? current)
    {
        if (current is not { } from)
        {
            return RowNodes(1);
        }

        Get(from); // マップにない位置なら例外にする。
        if (from.Row == KingRow)
        {
            return [];
        }

        var nextRow = from.Row + 1;
        if (BranchOf(from.Row) is { } branch && branch == BranchOf(nextRow))
        {
            return [Get(new MapNodeId(nextRow, from.Lane))];
        }

        return RowNodes(nextRow);
    }

    /// <summary>
    /// <paramref name="from"/> から1回以上の移動で <paramref name="to"/> へ入れるか。選ばなかった枝のマスや、通り過ぎた行のマスへは入れない。
    /// </summary>
    /// <param name="from">起点。ランの開始直後（まだどのマスにも入っていない）は null。</param>
    /// <param name="to">行き先。</param>
    /// <exception cref="KeyNotFoundException">マップにない位置の場合。</exception>
    public bool CanReach(MapNodeId? from, MapNodeId to)
    {
        Get(to); // マップにない位置なら例外にする。
        var frontier = new Queue<MapNode>(NextOf(from));
        var seen = new HashSet<MapNodeId>();
        while (frontier.TryDequeue(out var node))
        {
            if (node.Id == to)
            {
                return true;
            }

            if (seen.Add(node.Id))
            {
                foreach (var next in NextOf(node.Id))
                {
                    frontier.Enqueue(next);
                }
            }
        }

        return false;
    }

    /// <summary>
    /// マップを生成する。乱数は行の昇順・枝の昇順に、抽選のあるマスごとに消費する
    /// （03・11＝通常イベントの種類、05・07＝通常戦か通常イベントか〈イベントならその種類〉、10＝エリートの敵）。
    /// 01・04・08・12が固定の通常戦なので、05・07の抽選と合わせて通過する通常戦は4〜6回になる。
    /// </summary>
    internal static RunMap Generate(EncounterTable encounters, Random random)
    {
        ArgumentNullException.ThrowIfNull(encounters);
        ArgumentNullException.ThrowIfNull(random);

        var nodes = new List<MapNode>();
        void Add(int row, int lane, MapNodeKind kind, EnemyId? enemy = null) => nodes.Add(new MapNode(new MapNodeId(row, lane), kind, enemy));
        MapNodeKind NormalEvent() => NormalEvents[random.Next(NormalEvents.Length)];
        MapNodeKind BattleOrEvent() => random.Next(2) == 0 ? MapNodeKind.NormalBattle : NormalEvent();

        Add(1, 0, MapNodeKind.NormalBattle);

        Add(2, 0, MapNodeKind.CardAcquisition);
        Add(2, 1, MapNodeKind.ManaWorkshop);
        Add(2, 2, MapNodeKind.InscriptionWorkshop);
        for (var lane = 0; lane < 3; lane++)
        {
            Add(3, lane, NormalEvent());
        }

        for (var lane = 0; lane < 3; lane++)
        {
            Add(4, lane, MapNodeKind.NormalBattle);
        }

        Add(5, 0, BattleOrEvent());

        Add(6, 0, MapNodeKind.ManaWorkshop);
        Add(6, 1, MapNodeKind.InscriptionWorkshop);
        for (var lane = 0; lane < 2; lane++)
        {
            Add(7, lane, BattleOrEvent());
        }

        Add(8, 0, MapNodeKind.NormalBattle);
        Add(9, 0, MapNodeKind.Merchant);

        Add(10, 0, MapNodeKind.EliteBattle, encounters.Elites[random.Next(encounters.Elites.Count)]);
        Add(10, 1, MapNodeKind.HealingSpring);
        for (var lane = 0; lane < 2; lane++)
        {
            Add(11, lane, NormalEvent());
        }

        Add(12, 0, MapNodeKind.NormalBattle);
        Add(13, 0, MapNodeKind.KingsGate);
        Add(KingRow, 0, MapNodeKind.KingBattle, encounters.King);

        return new RunMap(nodes);
    }

    /// <summary>
    /// 保存したマスの一覧からマップを戻す（M4-RUN-004）。<see cref="Generate"/> が作りうる形（行ごとの枝の数・各位置のマスの種類・敵の有無と候補）に
    /// 合わない一覧は、壊れた保存データとして受け付けない。
    /// </summary>
    /// <exception cref="InvalidDataException">マップの形として正しくない場合。</exception>
    internal static RunMap Restore(IReadOnlyList<MapNode> nodes, EncounterTable encounters)
    {
        ArgumentNullException.ThrowIfNull(nodes);
        ArgumentNullException.ThrowIfNull(encounters);
        if (nodes.Count != LaneCounts.Sum() || nodes.Select(n => n.Id).Distinct().Count() != nodes.Count)
        {
            throw new InvalidDataException("マスの数が合わないか、同じ位置のマスがあります。");
        }

        foreach (var node in nodes)
        {
            var (row, lane) = (node.Id.Row, node.Id.Lane);
            if (row < 1 || row > KingRow || lane < 0 || lane >= LaneCounts[row - 1])
            {
                throw new InvalidDataException($"マップにない位置のマスがあります：{node.Id}");
            }

            if (!Enum.IsDefined(node.Kind) || !IsAllowedKind(node.Id, node.Kind))
            {
                throw new InvalidDataException($"マス {node.Id} の種類が正しくありません：{node.Kind}");
            }

            var enemyIsValid = node.Kind switch
            {
                MapNodeKind.EliteBattle => node.Enemy is { } elite && encounters.Elites.Contains(elite),
                MapNodeKind.KingBattle => node.Enemy == encounters.King,
                _ => node.Enemy is null,
            };
            if (!enemyIsValid)
            {
                throw new InvalidDataException($"マス {node.Id} の敵が正しくありません。");
            }
        }

        return new RunMap(nodes);
    }

    /// <summary>その位置に置けるマスの種類か。<see cref="Generate"/> の形と合わせる。</summary>
    private static bool IsAllowedKind(MapNodeId id, MapNodeKind kind) => (id.Row, id.Lane) switch
    {
        (1 or 4 or 8 or 12, _) => kind == MapNodeKind.NormalBattle,
        (2, 0) => kind == MapNodeKind.CardAcquisition,
        (2, 1) or (6, 0) => kind == MapNodeKind.ManaWorkshop,
        (2, 2) or (6, 1) => kind == MapNodeKind.InscriptionWorkshop,
        (3 or 11, _) => NormalEvents.Contains(kind),
        (5 or 7, _) => kind == MapNodeKind.NormalBattle || NormalEvents.Contains(kind),
        (9, _) => kind == MapNodeKind.Merchant,
        (10, 0) => kind == MapNodeKind.EliteBattle,
        (10, 1) => kind == MapNodeKind.HealingSpring,
        (LastRow, _) => kind == MapNodeKind.KingsGate,
        (KingRow, _) => kind == MapNodeKind.KingBattle,
        _ => false,
    };

    private IReadOnlyList<MapNode> RowNodes(int row) => Array.AsReadOnly(Nodes.Where(n => n.Id.Row == row).ToArray());

    /// <summary>その行が属する分岐（始まりの行）。分岐していない行は null。</summary>
    private static int? BranchOf(int row) => row switch
    {
        >= 2 and <= 4 => 2,
        >= 6 and <= 7 => 6,
        >= 10 and <= 11 => 10,
        _ => null,
    };
}
