using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 状態を取り出し・戻せる乱数（M4-RUN-004「乱数状態の復元」の土台）
public class DeterministicRandomTests
{
    // 生の64ビット出力を、8バイトの NextBytes（下位バイトから順）で読む。
    private static ulong NextRaw(DeterministicRandom random)
    {
        var bytes = new byte[sizeof(ulong)];
        random.NextBytes(bytes);
        return BitConverter.ToUInt64(bytes);
    }

    // 保存した状態から同じ並びを再現するには、アルゴリズムが変わらないことが必要。公表されている xoshiro256** の出力で固定する。
    [Fact]
    public void 状態1234からはxoshiro256スタースターの公表値を返す()
    {
        var random = new DeterministicRandom(new RandomState(1, 2, 3, 4));

        Assert.Equal([11520UL, 0UL, 1509978240UL, 1215971899390074240UL], [NextRaw(random), NextRaw(random), NextRaw(random), NextRaw(random)]);
    }

    // 種の広げ方（SplitMix64）も固定する。値はアルゴリズムを独立に実装して求めた。
    [Fact]
    public void 種は決まった状態に広げる()
    {
        var random = new DeterministicRandom(42);

        Assert.Equal(new RandomState(0xBDD732262FEB6E95, 0x28EFE333B266F103, 0x47526757130F9F52, 0x581CE1FF0E4AE394), random.GetState());
        Assert.Equal([1546998764402558742UL, 6990951692964543102UL, 12544586762248559009UL], [NextRaw(random), NextRaw(random), NextRaw(random)]);
    }

    // 戦闘で使う範囲つきの値（Lemire の写像など）も固定する。写像が変わると、保存した乱数状態から出る列が変わる（M4-RUN-004）。
    // 値は写像まで含めてアルゴリズムを独立に実装して求めた。
    [Fact]
    public void 範囲つきの値は決まった種から決まった値を返す()
    {
        var random = new DeterministicRandom(2026);

        Assert.Equal([1, 0, 2], [random.Next(3), random.Next(3), random.Next(3)]);
        Assert.Equal([3, 3], [random.Next(-5, 5), random.Next(-5, 5)]);
        Assert.Equal([788783176L, 833712840L], [random.NextInt64(1000000007), random.NextInt64(1000000007)]);
        Assert.Equal([0.8288895023929451, 0.8610126326787921], [random.NextDouble(), random.NextDouble()]);
        Assert.Equal(3990821f / (1 << 24), random.NextSingle());
        Assert.Equal(2074388887, random.Next());
        Assert.Equal(-396566059529L, random.NextInt64(-(1L << 40), 1L << 40));
    }

    [Fact]
    public void 同じ種からは同じ並びになり違う種からは違う並びになる()
    {
        var a = new DeterministicRandom(7);
        var b = new DeterministicRandom(7);
        var c = new DeterministicRandom(8);

        var seqA = Enumerable.Range(0, 20).Select(_ => a.Next(1000)).ToArray();
        var seqB = Enumerable.Range(0, 20).Select(_ => b.Next(1000)).ToArray();
        var seqC = Enumerable.Range(0, 20).Select(_ => c.Next(1000)).ToArray();

        Assert.Equal(seqA, seqB);
        Assert.NotEqual(seqA, seqC);
    }

    [Fact]
    public void 状態の取り出しは乱数を進めない()
    {
        var random = new DeterministicRandom(3);
        var before = random.GetState();

        random.GetState();

        Assert.Equal(before, random.GetState());
    }

    [Fact]
    public void 取り出した状態に戻すとその時点からの並びを再現する()
    {
        var random = new DeterministicRandom(5);
        random.Next(10);
        var saved = random.GetState();
        var expected = Enumerable.Range(0, 10).Select(_ => random.Next(100)).ToArray();

        random.Restore(saved);

        Assert.Equal(expected, Enumerable.Range(0, 10).Select(_ => random.Next(100)).ToArray());
    }

    [Fact]
    public void 取り出した状態から作った乱数は元と同じ並びになり元を進めない()
    {
        var original = new DeterministicRandom(11);
        var saved = original.GetState();

        var copy = new DeterministicRandom(saved);
        var fromCopy = Enumerable.Range(0, 10).Select(_ => copy.Next(100)).ToArray();

        Assert.Equal(saved, original.GetState());
        Assert.Equal(fromCopy, Enumerable.Range(0, 10).Select(_ => original.Next(100)).ToArray());
    }

    // どの呼び方でもこの型の状態だけを進めるので、戻せば同じ値になる（基底クラスの取り出せない状態を使わない）。
    [Fact]
    public void どの種類の取り出し方も戻した状態から同じ値になる()
    {
        var random = new DeterministicRandom(13);
        var saved = random.GetState();
        var first = Draw(random);

        random.Restore(saved);

        Assert.Equal(first, Draw(random));
        Assert.NotEqual(saved, random.GetState());

        static string Draw(DeterministicRandom r)
        {
            var bytes = new byte[5];
            r.NextBytes(bytes);
            Span<byte> span = stackalloc byte[3];
            r.NextBytes(span);
            return string.Join(",",
                r.Next(),
                r.Next(50),
                r.Next(-5, 5),
                r.NextInt64(),
                r.NextInt64(1L << 40),
                r.NextInt64(-(1L << 40), 1L << 40),
                r.NextDouble(),
                r.NextSingle(),
                Convert.ToHexString(bytes),
                Convert.ToHexString(span));
        }
    }

    [Fact]
    public void 範囲つきの値は範囲に収まる()
    {
        var random = new DeterministicRandom(17);

        for (var i = 0; i < 1000; i++)
        {
            Assert.InRange(random.Next(3), 0, 2);
            Assert.InRange(random.Next(-2, 2), -2, 1);
            Assert.InRange(random.Next(), 0, int.MaxValue - 1);
            Assert.InRange(random.Next(int.MinValue, int.MaxValue), int.MinValue, int.MaxValue - 1);
            Assert.InRange(random.NextInt64(5), 0, 4);
            Assert.InRange(random.NextInt64(long.MinValue, long.MaxValue), long.MinValue, long.MaxValue - 1);
            Assert.InRange(random.NextDouble(), 0.0, 0.9999999999999999);
            Assert.InRange(random.NextSingle(), 0.0f, 0.99999994f);
        }
    }

    [Fact]
    public void 幅が1以下の範囲は乱数を進めずに下限を返す()
    {
        var random = new DeterministicRandom(19);
        var before = random.GetState();

        Assert.Equal(0, random.Next(0));
        Assert.Equal(0, random.Next(1));
        Assert.Equal(4, random.Next(4, 4));
        Assert.Equal(4, random.Next(4, 5));
        Assert.Equal(0L, random.NextInt64(1));
        Assert.Equal(9L, random.NextInt64(9, 10));
        Assert.Equal(before, random.GetState());
    }

    [Fact]
    public void 範囲の指定が不正なら例外にして乱数を進めない()
    {
        var random = new DeterministicRandom(23);
        var before = random.GetState();

        Assert.Throws<ArgumentOutOfRangeException>(() => random.Next(-1));
        Assert.Throws<ArgumentOutOfRangeException>(() => random.Next(5, 4));
        Assert.Throws<ArgumentOutOfRangeException>(() => random.NextInt64(-1));
        Assert.Throws<ArgumentOutOfRangeException>(() => random.NextInt64(5, 4));
        Assert.Throws<ArgumentNullException>(() => random.NextBytes(null!));
        Assert.Equal(before, random.GetState());
    }

    [Fact]
    public void すべてが0の状態には戻せない()
    {
        var random = new DeterministicRandom(29);
        var before = random.GetState();

        Assert.Throws<ArgumentException>(() => random.Restore(default));
        Assert.Throws<ArgumentException>(() => new DeterministicRandom(default(RandomState)));
        Assert.Equal(before, random.GetState());
    }

    // 色ごとの残量から1個選ぶ抽選（ManaBag）が偏らないことの大まかな確認。3色を等しく引く。
    [Fact]
    public void 範囲つきの整数はおおむね一様になる()
    {
        var random = new DeterministicRandom(31);
        var counts = new int[3];

        for (var i = 0; i < 30000; i++)
        {
            counts[random.Next(3)]++;
        }

        Assert.All(counts, count => Assert.InRange(count, 9500, 10500));
    }
}
