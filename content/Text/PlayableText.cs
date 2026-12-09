using System.Globalization;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Text;

/// <summary>
/// カード・固有行動の表示用の短い文。文は手書きせず効果のパラメータから作るので、数値を直せば表示もそろう。
/// </summary>
public static class PlayableText
{
    /// <summary>表示名。カードはカードの名前（強化済みなら記号付き）。固有行動は名前を持たないので「赤1：6ダメージ」の形（M4-ENEMY-001の表と同じ形）。</summary>
    /// <exception cref="NotSupportedException">文を作れない効果・使えるものの場合。</exception>
    public static string Name(Playable playable)
    {
        ArgumentNullException.ThrowIfNull(playable);
        return playable switch
        {
            CardInstance card => card.Name,
            EnemyAction action => $"{Cost(action.Cost)}：{Describe(action)}",
            _ => throw new NotSupportedException($"{playable.GetType().Name} の表示名は作れません。"),
        };
    }

    /// <summary>効果の短い文（強化済みなら強化後の数値）。</summary>
    /// <exception cref="NotSupportedException">文を作れない効果の場合。</exception>
    public static string Describe(Playable playable)
    {
        ArgumentNullException.ThrowIfNull(playable);
        var upgraded = playable.IsUpgraded;
        return playable.Effect switch
        {
            FixedEffect e => Values(e.Damage.Get(upgraded), e.Barrier.Get(upgraded), extraDraw: 0),
            NextCardBonusEffect e => $"次のカードのダメージ・バリア+{e.Bonus.Get(upgraded)}",
            AmplifyEffect e => $"次のダメージを{Multiplier(e.MultiplierPercent.Get(upgraded))}倍（切り捨て）。次の自ターン終了まで",
            ParryEffect e => $"バリア{e.Barrier.Get(upgraded)}。次の敵ターンに直接攻撃を吸収したら、次の自ターンに1個追加で引く",
            BranchArtEffect e => $"任意枠が赤：{Branch(e.Red, upgraded)}／青：{Branch(e.Blue, upgraded)}／黄：{Branch(e.Yellow, upgraded)}",
            var effect => throw new NotSupportedException($"{effect.GetType().Name} の効果の文は作れません。"),
        };
    }

    /// <summary>印字コストの文。すべて同じ色なら「赤2」、混ざっていれば印字の順に「黄＋任意」（M4-CARD-001の表と同じ形）。</summary>
    public static string Cost(IReadOnlyList<CostSlot> cost)
    {
        ArgumentNullException.ThrowIfNull(cost);
        if (cost.Count == 0)
        {
            return "なし";
        }

        return cost.Distinct().Count() == 1
            ? $"{SlotName(cost[0])}{cost.Count}"
            : string.Join("＋", cost.Select(SlotName));
    }

    /// <summary>百分率の倍率を「1.5」の形にする。</summary>
    private static string Multiplier(int percent) =>
        (percent / 100m).ToString("0.##", CultureInfo.InvariantCulture);

    private static string Branch(BranchOutcome outcome, bool upgraded) =>
        Values(outcome.Damage.Get(upgraded), outcome.Barrier.Get(upgraded), outcome.ExtraDraw);

    /// <summary>0の値は書かない（効果も0の値は適用しない）。</summary>
    private static string Values(int damage, int barrier, int extraDraw)
    {
        var parts = new List<string>();
        if (damage > 0)
        {
            parts.Add($"{damage}ダメージ");
        }

        if (barrier > 0)
        {
            parts.Add($"バリア{barrier}");
        }

        if (extraDraw > 0)
        {
            parts.Add($"{extraDraw}個引く");
        }

        return string.Join("＋", parts);
    }

    private static string SlotName(CostSlot slot) => slot switch
    {
        CostSlot.Red => "赤",
        CostSlot.Blue => "青",
        CostSlot.Yellow => "黄",
        CostSlot.Any => "任意",
        _ => throw new ArgumentOutOfRangeException(nameof(slot), slot, null),
    };
}
