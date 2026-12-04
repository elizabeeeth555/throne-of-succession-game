using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>分岐術の枝1つの効果。指定しない値は0。</summary>
/// <param name="Damage">相手に与える直接・通常のダメージ（通常, 強化後）。</param>
/// <param name="Barrier">自分が得るバリア（通常, 強化後）。</param>
/// <param name="ExtraDraw">即時に追加で引く個数（強化で変わらない）。</param>
public sealed record BranchOutcome(Upgradable<int> Damage = default, Upgradable<int> Barrier = default, int ExtraDraw = 0);

/// <summary>
/// 分岐術（M4-CARD-001）：任意枠（2枠目）に実際に払った色で枝を選ぶ。赤・青・黄の枝をそれぞれ持つ。
/// 追加の抽選は当ターン抽選と同じ扱い（使え、保存もできる）。白で払った場合の枝は、白の支払いを入れるときに足す。
/// </summary>
public sealed class BranchArtEffect : ICardEffect
{
    // 印字コスト「黄＋任意」の任意枠。分岐は印字ではなく実際に払った色で判定する（M4-BAT-001）。
    private const int BranchSlotIndex = 1;

    public BranchArtEffect(BranchOutcome red, BranchOutcome blue, BranchOutcome yellow)
    {
        ArgumentNullException.ThrowIfNull(red);
        ArgumentNullException.ThrowIfNull(blue);
        ArgumentNullException.ThrowIfNull(yellow);
        foreach (var outcome in new[] { red, blue, yellow })
        {
            if (outcome.Damage.Normal < 0 || outcome.Damage.Upgraded < 0 || outcome.Barrier.Normal < 0 || outcome.Barrier.Upgraded < 0 || outcome.ExtraDraw < 0)
            {
                throw new ArgumentOutOfRangeException(nameof(outcome), outcome, "負の値は指定できません。");
            }
        }

        Red = red;
        Blue = blue;
        Yellow = yellow;
    }

    /// <summary>任意枠を赤で払った場合。</summary>
    public BranchOutcome Red { get; }

    /// <summary>任意枠を青で払った場合。</summary>
    public BranchOutcome Blue { get; }

    /// <summary>任意枠を黄で払った場合。</summary>
    public BranchOutcome Yellow { get; }

    public string? FindError(Usage usage)
    {
        if (usage.Choice is not null)
        {
            return "選択を受け付けません。";
        }

        return usage.Paid.Count > BranchSlotIndex ? null : "分岐を決める枠の支払いがありません。";
    }

    public void Resolve(Usage usage, EffectContext context)
    {
        var outcome = usage.Paid[BranchSlotIndex].Color switch
        {
            ManaColor.Red => Red,
            ManaColor.Blue => Blue,
            ManaColor.Yellow => Yellow,
            var color => throw new InvalidOperationException($"{color} の枝はありません。"),
        };

        // 0の値は適用しない（与えていないダメージ・バリアを履歴や通知に残さない）。
        var upgraded = usage.Used.IsUpgraded;
        var damage = outcome.Damage.Get(upgraded);
        if (damage > 0)
        {
            context.DealDamage(damage, DamageOrigin.Direct, DamageMitigation.Normal);
        }

        var barrier = outcome.Barrier.Get(upgraded);
        if (barrier > 0)
        {
            context.GainBarrier(barrier);
        }

        for (var i = 0; i < outcome.ExtraDraw; i++)
        {
            context.DrawMana();
        }
    }
}
