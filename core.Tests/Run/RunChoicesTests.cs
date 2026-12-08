using ThroneOfSuccession.Core.Run;
using static ThroneOfSuccession.Core.Tests.Run.RunTestSupport;

namespace ThroneOfSuccession.Core.Tests.Run;

// マップ画面に出す、選べる次のマスと閉じたマス（M4-MAP-001「現在地から接続された次マスのみ移動できる。選ばなかった枝は閉鎖し、後戻り不可」）。
public class RunChoicesTests
{
    private static MapNodeId Id(int row, int lane = 0) => new(row, lane);

    [Fact]
    public void 開始直後に選べるのは01だけでどのマスも閉じていない()
    {
        var run = Start();

        Assert.Equal([Id(1)], run.Choices.Select(n => n.Id));
        Assert.All(run.Map.Nodes, n => Assert.False(run.IsClosed(n.Id)));
    }

    [Fact]
    public void マスに入っている間は選べるマスがなく終えると次のマスを選べる()
    {
        var run = Start();
        MoveNext(run);

        Assert.Empty(run.Choices);

        Clear(run);

        Assert.Equal([Id(2, 0), Id(2, 1), Id(2, 2)], run.Choices.Select(n => n.Id));
    }

    [Fact]
    public void 分岐で枝を選ぶと他の枝は閉じ通過したマスは閉じていない()
    {
        var run = Start();
        MoveNext(run);
        Clear(run);
        MoveNext(run, lane: 1);

        Assert.False(run.IsClosed(Id(1)));
        Assert.False(run.IsClosed(Id(2, 1)));
        Assert.True(run.IsClosed(Id(2, 0)));
        Assert.True(run.IsClosed(Id(2, 2)));
        Assert.True(run.IsClosed(Id(3, 0)));
        Assert.False(run.IsClosed(Id(3, 1)));
        Assert.True(run.IsClosed(Id(4, 2)));
        Assert.False(run.IsClosed(Id(5)));
        Assert.False(run.IsClosed(Id(RunMap.KingRow)));
    }

    [Fact]
    public void 合流の後は選べる枝が開き前の分岐の選ばなかった枝は閉じたまま()
    {
        var run = Start();
        for (var row = 1; row <= 5; row++)
        {
            MoveNext(run);
            Clear(run);
        }

        Assert.Equal([Id(6, 0), Id(6, 1)], run.Choices.Select(n => n.Id));
        Assert.False(run.IsClosed(Id(6, 1)));
        Assert.True(run.IsClosed(Id(3, 2)));
    }

    [Fact]
    public void 到達できるかは接続をたどって判断する()
    {
        var map = Start().Map;

        Assert.True(map.CanReach(null, Id(1)));
        Assert.True(map.CanReach(null, Id(RunMap.KingRow)));
        Assert.True(map.CanReach(Id(2, 0), Id(4, 0)));
        Assert.False(map.CanReach(Id(2, 0), Id(4, 1)));
        Assert.False(map.CanReach(Id(4, 0), Id(2, 0)));
        Assert.False(map.CanReach(Id(4, 0), Id(4, 0)));
        Assert.False(map.CanReach(Id(RunMap.KingRow), Id(1)));
        Assert.Throws<KeyNotFoundException>(() => map.CanReach(null, Id(2, 5)));
    }
}
