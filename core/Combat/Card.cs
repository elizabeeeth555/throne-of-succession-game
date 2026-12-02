namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 戦闘で使うカード。具体的なカード名・数値はコアに持たず、呼び出し側（試遊段階のデータやテスト）が定義する。
/// </summary>
public sealed class Card
{
    /// <param name="name">表示・記録用の名前。</param>
    /// <param name="cost">印字コスト（左から右の順）。</param>
    /// <param name="damage">相手に与えるダメージ。</param>
    /// <param name="barrier">自分が得るバリア。</param>
    public Card(string name, IEnumerable<CostSlot> cost, int damage, int barrier)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        ArgumentNullException.ThrowIfNull(cost);
        ArgumentOutOfRangeException.ThrowIfNegative(damage);
        ArgumentOutOfRangeException.ThrowIfNegative(barrier);

        Name = name;
        // 内部の配列をキャストで書き換えられないよう、読み取り専用のビューで公開する。
        Cost = Array.AsReadOnly(cost.ToArray());
        Damage = damage;
        Barrier = barrier;
    }

    public string Name { get; }

    /// <summary>印字コスト。支払いはこの順（左から右）に1枠1個の実マナを割り当てる。</summary>
    public IReadOnlyList<CostSlot> Cost { get; }

    public int Damage { get; }

    public int Barrier { get; }
}
