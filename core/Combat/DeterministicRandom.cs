namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// <see cref="DeterministicRandom"/> の内部状態。この値から戻すと、取り出した時点と同じ並びの乱数を返す（M4-RUN-004「乱数状態の復元」）。
/// 4つすべてが0の状態はアルゴリズム上ありえない（0しか返さなくなる）ので受け付けない。
/// </summary>
public readonly record struct RandomState(ulong S0, ulong S1, ulong S2, ulong S3)
{
    internal bool IsValid => (S0 | S1 | S2 | S3) != 0;
}

/// <summary>
/// 状態を取り出し・戻せる乱数（xoshiro256**）。<see cref="Random"/> の派生なので、<see cref="Battle"/> の受け口はそのまま使える。
/// 同じ種（または同じ状態）からは、どの環境・どの版の.NETでも同じ並びを返す。<see cref="Random"/> の既定の実装は版によって並びが変わりうるので使わない。
/// 戦闘で使うのは、この型で上書きしたメソッドだけにする（上書きしていない基底の機能が返す並びは、.NETの版で変わりうる）。
/// </summary>
/// <remarks>
/// 基底クラスの乱数の状態は取り出せないので、公開されている仮想メンバーはすべて上書きし、どの呼び方でもこの型の状態だけを進める。
/// 範囲つきの整数は偏りが出ないよう、棄却つきの乗算で範囲に収める。
/// </remarks>
public sealed class DeterministicRandom : Random
{
    private ulong _s0;
    private ulong _s1;
    private ulong _s2;
    private ulong _s3;

    /// <summary>種から作る。種は SplitMix64 で4つの状態に広げる（xoshiro の作者が勧める初期化）。</summary>
    public DeterministicRandom(ulong seed)
    {
        var x = seed;
        _s0 = SplitMix64(ref x);
        _s1 = SplitMix64(ref x);
        _s2 = SplitMix64(ref x);
        _s3 = SplitMix64(ref x);
    }

    /// <summary>取り出した状態から作る。</summary>
    /// <exception cref="ArgumentException">すべてが0の状態の場合。</exception>
    public DeterministicRandom(RandomState state)
    {
        Restore(state);
    }

    /// <summary>今の状態を取り出す。乱数は進めない。</summary>
    public RandomState GetState() => new(_s0, _s1, _s2, _s3);

    /// <summary>取り出した状態に戻す。</summary>
    /// <exception cref="ArgumentException">すべてが0の状態の場合。</exception>
    public void Restore(RandomState state)
    {
        if (!state.IsValid)
        {
            throw new ArgumentException("すべてが0の状態には戻せません。", nameof(state));
        }

        (_s0, _s1, _s2, _s3) = (state.S0, state.S1, state.S2, state.S3);
    }

    /// <summary>0以上 <see cref="int.MaxValue"/> 未満。</summary>
    public override int Next()
    {
        while (true)
        {
            var value = NextUInt64() >> 33;
            if (value != int.MaxValue)
            {
                return (int)value;
            }
        }
    }

    /// <summary>0以上 <paramref name="maxValue"/> 未満。<paramref name="maxValue"/> が0か1なら乱数を進めずに0を返す。</summary>
    public override int Next(int maxValue)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(maxValue);
        return maxValue > 1 ? (int)NextUInt32((uint)maxValue) : 0;
    }

    /// <summary><paramref name="minValue"/> 以上 <paramref name="maxValue"/> 未満。幅が0か1なら乱数を進めずに <paramref name="minValue"/> を返す。</summary>
    public override int Next(int minValue, int maxValue)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(minValue, maxValue);
        var range = (uint)(maxValue - minValue);
        return range > 1 ? (int)(NextUInt32(range) + (uint)minValue) : minValue;
    }

    /// <summary>0以上 <see cref="long.MaxValue"/> 未満。</summary>
    public override long NextInt64()
    {
        while (true)
        {
            var value = NextUInt64() >> 1;
            if (value != long.MaxValue)
            {
                return (long)value;
            }
        }
    }

    /// <summary>0以上 <paramref name="maxValue"/> 未満。</summary>
    public override long NextInt64(long maxValue)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(maxValue);
        return maxValue > 1 ? (long)NextUInt64((ulong)maxValue) : 0;
    }

    /// <summary><paramref name="minValue"/> 以上 <paramref name="maxValue"/> 未満。</summary>
    public override long NextInt64(long minValue, long maxValue)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(minValue, maxValue);
        var range = (ulong)(maxValue - minValue);
        return range > 1 ? (long)(NextUInt64(range) + (ulong)minValue) : minValue;
    }

    /// <summary>0.0以上1.0未満（53ビットの精度）。</summary>
    public override double NextDouble() => (NextUInt64() >> 11) * (1.0 / (1UL << 53));

    /// <summary>0.0以上1.0未満（24ビットの精度）。</summary>
    public override float NextSingle() => (NextUInt64() >> 40) * (1.0f / (1U << 24));

    public override void NextBytes(byte[] buffer)
    {
        ArgumentNullException.ThrowIfNull(buffer);
        NextBytes(buffer.AsSpan());
    }

    public override void NextBytes(Span<byte> buffer)
    {
        while (buffer.Length > 0)
        {
            var value = NextUInt64();
            var count = Math.Min(buffer.Length, sizeof(ulong));
            for (var i = 0; i < count; i++)
            {
                buffer[i] = (byte)(value >> (8 * i));
            }

            buffer = buffer[count..];
        }
    }

    protected override double Sample() => NextDouble();

    /// <summary>xoshiro256** の1ステップ。</summary>
    private ulong NextUInt64()
    {
        var result = ulong.RotateLeft(_s1 * 5, 7) * 9;
        var t = _s1 << 17;
        _s2 ^= _s0;
        _s3 ^= _s1;
        _s1 ^= _s2;
        _s0 ^= _s3;
        _s2 ^= t;
        _s3 = ulong.RotateLeft(_s3, 45);
        return result;
    }

    // 0以上 range 未満（range は2以上）。乗算の上位を使い、偏りの出る下位の範囲だけ引き直す（Lemire の方法）。
    private uint NextUInt32(uint range)
    {
        var product = (ulong)(uint)(NextUInt64() >> 32) * range;
        var low = (uint)product;
        if (low < range)
        {
            var threshold = (0u - range) % range;
            while (low < threshold)
            {
                product = (ulong)(uint)(NextUInt64() >> 32) * range;
                low = (uint)product;
            }
        }

        return (uint)(product >> 32);
    }

    private ulong NextUInt64(ulong range)
    {
        var high = Math.BigMul(NextUInt64(), range, out var low);
        if (low < range)
        {
            var threshold = (0UL - range) % range;
            while (low < threshold)
            {
                high = Math.BigMul(NextUInt64(), range, out low);
            }
        }

        return high;
    }

    private static ulong SplitMix64(ref ulong x)
    {
        x += 0x9E3779B97F4A7C15UL;
        var z = x;
        z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
        z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
        return z ^ (z >> 31);
    }
}
