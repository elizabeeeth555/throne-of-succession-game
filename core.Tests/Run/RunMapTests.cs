using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using static ThroneOfSuccession.Core.Tests.Run.RunTestSupport;

namespace ThroneOfSuccession.Core.Tests.Run;

// マップの生成と接続（M4-MAP-001）。
public class RunMapTests
{
    private const int Seeds = 200;

    private static readonly MapNodeKind[] NormalEvents = [MapNodeKind.CardAcquisition, MapNodeKind.ManaWorkshop, MapNodeKind.InscriptionWorkshop];

    [Fact]
    public void マップは13マスと王戦で02から04は3枝06から07と10から11は2枝に分かれる()
    {
        var map = Start().Map;

        int[] expectedLanes = [1, 3, 3, 3, 1, 2, 2, 1, 1, 2, 2, 1, 1, 1];
        Assert.Equal(expectedLanes, Enumerable.Range(1, RunMap.KingRow).Select(row => map.Nodes.Count(n => n.Id.Row == row)));
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    [InlineData(3)]
    public void 固定のマスは種の違いによらず同じ種類になる(ulong seed)
    {
        var map = Start(seed).Map;
        MapNodeKind Kind(int row, int lane = 0) => map.Get(new MapNodeId(row, lane)).Kind;

        Assert.Equal(MapNodeKind.NormalBattle, Kind(1));
        Assert.Equal([MapNodeKind.CardAcquisition, MapNodeKind.ManaWorkshop, MapNodeKind.InscriptionWorkshop], new[] { Kind(2, 0), Kind(2, 1), Kind(2, 2) });
        Assert.All(new[] { Kind(4, 0), Kind(4, 1), Kind(4, 2) }, k => Assert.Equal(MapNodeKind.NormalBattle, k));
        Assert.Equal([MapNodeKind.ManaWorkshop, MapNodeKind.InscriptionWorkshop], new[] { Kind(6, 0), Kind(6, 1) });
        Assert.Equal(MapNodeKind.NormalBattle, Kind(8));
        Assert.Equal(MapNodeKind.Merchant, Kind(9));
        Assert.Equal([MapNodeKind.EliteBattle, MapNodeKind.HealingSpring], new[] { Kind(10, 0), Kind(10, 1) });
        Assert.Equal(MapNodeKind.NormalBattle, Kind(12));
        Assert.Equal(MapNodeKind.KingsGate, Kind(13));
        Assert.Equal(MapNodeKind.KingBattle, Kind(RunMap.KingRow));
    }

    [Fact]
    public void 抽選のマスは03と11が通常イベントで05と07が通常戦か通常イベントになり両方とも出る()
    {
        var seen05 = new HashSet<MapNodeKind>();
        var seen03 = new HashSet<MapNodeKind>();
        for (ulong seed = 1; seed <= Seeds; seed++)
        {
            var map = Start(seed).Map;
            foreach (var node in map.Nodes.Where(n => n.Id.Row is 3 or 11))
            {
                Assert.Contains(node.Kind, NormalEvents);
                seen03.Add(node.Kind);
            }

            foreach (var node in map.Nodes.Where(n => n.Id.Row is 5 or 7))
            {
                Assert.True(node.Kind == MapNodeKind.NormalBattle || NormalEvents.Contains(node.Kind), $"{node.Id}：{node.Kind}");
                seen05.Add(node.Kind);
            }
        }

        Assert.Equal(NormalEvents.ToHashSet(), seen03);
        Assert.Equal(NormalEvents.Append(MapNodeKind.NormalBattle).ToHashSet(), seen05);
    }

    [Fact]
    public void どの経路でも通る通常戦は4から6回で4回と6回の経路がどちらも生成される()
    {
        var counts = new HashSet<int>();
        for (ulong seed = 1; seed <= Seeds; seed++)
        {
            var map = Start(seed).Map;
            foreach (var path in Paths(map))
            {
                var battles = path.Count(n => n.Kind == MapNodeKind.NormalBattle);
                Assert.InRange(battles, 4, 6);
                counts.Add(battles);
            }
        }

        Assert.Equal([4, 5, 6], counts.Order());
    }

    [Fact]
    public void どの経路も13マスと王戦を1つずつ通り治癒の泉はエリートを避ける枝にだけある()
    {
        var map = Start().Map;

        var paths = Paths(map).ToList();

        Assert.Equal(3 * 2 * 2, paths.Count);
        Assert.All(paths, path => Assert.Equal(Enumerable.Range(1, RunMap.KingRow), path.Select(n => n.Id.Row)));
        Assert.All(paths, path => Assert.Equal(path.Any(n => n.Kind == MapNodeKind.EliteBattle), !path.Any(n => n.Kind == MapNodeKind.HealingSpring)));
    }

    [Fact]
    public void 分岐の中では選んだ枝の次のマスだけに進み分岐の終わりで合流する()
    {
        var map = Start().Map;
        MapNodeId[] Next(int row, int lane) => [.. map.NextOf(new MapNodeId(row, lane)).Select(n => n.Id)];

        Assert.Equal([new MapNodeId(1, 0)], map.NextOf(null).Select(n => n.Id));
        Assert.Equal([new(2, 0), new(2, 1), new(2, 2)], Next(1, 0));
        Assert.Equal([new MapNodeId(3, 1)], Next(2, 1));
        Assert.Equal([new MapNodeId(4, 2)], Next(3, 2));
        Assert.Equal([new MapNodeId(5, 0)], Next(4, 1));
        Assert.Equal([new(6, 0), new(6, 1)], Next(5, 0));
        Assert.Equal([new MapNodeId(7, 1)], Next(6, 1));
        Assert.Equal([new MapNodeId(8, 0)], Next(7, 0));
        Assert.Equal([new(10, 0), new(10, 1)], Next(9, 0));
        Assert.Equal([new MapNodeId(11, 1)], Next(10, 1));
        Assert.Equal([new MapNodeId(12, 0)], Next(11, 0));
        Assert.Equal([new MapNodeId(RunMap.KingRow, 0)], Next(13, 0));
        Assert.Empty(Next(RunMap.KingRow, 0));
    }

    [Fact]
    public void エリート戦の敵は生成時に候補から決まり王戦の敵は王になる()
    {
        var elites = new HashSet<EnemyId>();
        for (ulong seed = 1; seed <= Seeds; seed++)
        {
            var map = Start(seed).Map;
            var elite = map.Get(new MapNodeId(10, 0)).Enemy;
            Assert.NotNull(elite);
            elites.Add(elite.Value);
            Assert.Equal(King, map.Get(new MapNodeId(RunMap.KingRow, 0)).Enemy);
            Assert.All(map.Nodes.Where(n => n.Kind is not (MapNodeKind.EliteBattle or MapNodeKind.KingBattle)), n => Assert.Null(n.Enemy));
        }

        Assert.Equal(new HashSet<EnemyId> { EliteA, EliteB }, elites);
    }

    [Fact]
    public void マップにない位置は取得できない()
    {
        var map = Start().Map;

        Assert.Throws<KeyNotFoundException>(() => map.Get(new MapNodeId(5, 1)));
        Assert.Throws<KeyNotFoundException>(() => map.NextOf(new MapNodeId(0, 0)));
    }

    /// <summary>01から王戦までのすべての経路。</summary>
    private static IEnumerable<IReadOnlyList<MapNode>> Paths(RunMap map)
    {
        IEnumerable<IReadOnlyList<MapNode>> From(MapNodeId? current, IReadOnlyList<MapNode> path)
        {
            var next = map.NextOf(current);
            if (next.Count == 0)
            {
                yield return path;
                yield break;
            }

            foreach (var node in next)
            {
                foreach (var full in From(node.Id, [.. path, node]))
                {
                    yield return full;
                }
            }
        }

        return From(null, []);
    }
}
