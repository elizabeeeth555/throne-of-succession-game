namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 支払いの選び方で区別する実マナの種類。同じ種類の個体どうしは、どれで払っても結果が変わらない。
/// 持ち越し分か（再保存できない）で区別し、同じ色でも抽選分と持ち越し分は別の種類にする。
/// </summary>
/// <param name="Color">色。</param>
/// <param name="IsCarried">前の自ターンから持ち越した個体か。</param>
public readonly record struct ManaKind(ManaColor Color, bool IsCarried)
{
    /// <summary>実マナの種類。</summary>
    public static ManaKind Of(Mana mana)
    {
        ArgumentNullException.ThrowIfNull(mana);
        return new(mana.Color, mana.IsCarried);
    }
}

/// <summary>合法な支払い1通り。</summary>
/// <param name="Kinds">印字コストの左から右の各枠に払う実マナの種類。</param>
/// <param name="Payment">各枠に割り当てる実マナのID（<see cref="PlayRequest.Payment"/> にそのまま渡せる）。</param>
public sealed record PaymentOption(IReadOnlyList<ManaKind> Kinds, IReadOnlyList<ManaId> Payment);

/// <summary>
/// 手番の陣営がカード・固有行動に払える合法な支払いの列挙（M4-BAT-001・M4-UI-001）。状態も乱数も変えない。
/// 英雄の画面と敵の行動の選び方で同じ列挙を使う。
/// </summary>
public static class PaymentOptions
{
    /// <summary>
    /// 手番の陣営が <paramref name="playable"/> に払える支払いを、実質同じものを1つにまとめてすべて挙げる。
    /// 実質同じ支払いとは、枠ごとの実マナの種類（<see cref="ManaKind"/>）の並びが同じもの。同じ印字の枠どうしで種類を入れ替えたものも同じとみなす。
    /// まとめた支払いには、使えるマナの並び順で先の個体を割り当てる（結果が決定的になる）。
    /// </summary>
    /// <returns>挙げた支払い（使えるマナの並び順で先の個体を使うものから）。使えない（使えるものにない・使用済み・マナが足りないなど）なら空。</returns>
    public static IReadOnlyList<PaymentOption> For(Battle battle, PlayableId playable)
    {
        ArgumentNullException.ThrowIfNull(battle);
        if (battle.IsOver || battle.Active.FindPlayable(playable) is not { } found)
        {
            return [];
        }

        var available = battle.Active.AvailableMana;
        var cost = found.Cost;
        var options = new List<PaymentOption>();
        var seen = new HashSet<string>();
        foreach (var assignment in Assignments(available, cost, new Mana[cost.Count], new bool[available.Count], 0))
        {
            if (!seen.Add(EquivalenceKey(cost, assignment)))
            {
                continue;
            }

            // 使用済み・同名の待機効果・効果ごとの判定は、合法性の判定1か所に任せる。
            // 合法でない並びは記録済みの鍵に残るが、同じ鍵の並びは種類が同じなので、合法性も同じになる。
            // 個体ごとの性質（強化・白など）を持つマナを入れたら、ManaKind にその性質を足すまで、この除き方は誤る。
            var payment = Array.AsReadOnly(assignment.Select(m => m.Id).ToArray());
            if (battle.CanPlay(new PlayRequest(playable, payment)))
            {
                options.Add(new PaymentOption(Array.AsReadOnly(assignment.Select(ManaKind.Of).ToArray()), payment));
            }
        }

        return options.AsReadOnly();
    }

    /// <summary>
    /// 枠ごとに色の合う異なる個体を割り当てた並びを、使えるマナの並び順（左の枠から順に、先の個体から）にすべて挙げる。
    /// </summary>
    private static IEnumerable<Mana[]> Assignments(IReadOnlyList<Mana> available, IReadOnlyList<CostSlot> cost, Mana[] current, bool[] taken, int slot)
    {
        if (slot == cost.Count)
        {
            yield return (Mana[])current.Clone();
            yield break;
        }

        for (var i = 0; i < available.Count; i++)
        {
            // 色の合う個体だけを割り当てて組み合わせを減らす。最終的な判定は合法性の判定で行う。
            if (taken[i] || !PlayLegality.Satisfies(cost[slot], available[i].Color))
            {
                continue;
            }

            taken[i] = true;
            current[slot] = available[i];
            foreach (var assignment in Assignments(available, cost, current, taken, slot + 1))
            {
                yield return assignment;
            }

            taken[i] = false;
        }
    }

    /// <summary>
    /// 実質同じ支払いを同じ値にする鍵。同じ印字の枠をまとめ、その中の種類を並べ替えてから、印字の順につなぐ。
    /// </summary>
    private static string EquivalenceKey(IReadOnlyList<CostSlot> cost, Mana[] assignment) =>
        string.Join(
            "|",
            Enumerable.Range(0, cost.Count)
                .GroupBy(i => cost[i])
                .OrderBy(g => g.Key)
                .Select(g => $"{g.Key}:{string.Join(",", g.Select(i => ManaKind.Of(assignment[i])).Order(KindComparer.Instance))}"));

    private sealed class KindComparer : IComparer<ManaKind>
    {
        public static KindComparer Instance { get; } = new();

        public int Compare(ManaKind x, ManaKind y)
        {
            var color = x.Color.CompareTo(y.Color);
            return color != 0 ? color : x.IsCarried.CompareTo(y.IsCarried);
        }
    }
}
