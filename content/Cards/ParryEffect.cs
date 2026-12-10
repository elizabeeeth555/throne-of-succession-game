using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Cards;

/// <summary>
/// 受け流し（M4-CARD-001）：即時効果のバリアを得て、直後の相手ターンの直接攻撃を監視する待機効果（<see cref="ParryWatchPending"/>）を付ける。
/// 監視が残っていても使え、バリアだけを得る（M4-BAT-004）。
/// </summary>
public sealed class ParryEffect : IPendingEffectSource
{
    /// <param name="barrier">即時に得るバリア（通常, 強化後）。</param>
    public ParryEffect(Upgradable<int> barrier)
    {
        if (barrier.Normal <= 0 || barrier.Upgraded <= 0)
        {
            // バリアは即時効果なので、0では「即時効果を持つ」という宣言と食い違う。
            throw new ArgumentOutOfRangeException(nameof(barrier), barrier, "正の値を指定します。");
        }

        Barrier = barrier;
    }

    /// <summary>即時に得るバリア。</summary>
    public Upgradable<int> Barrier { get; }

    public PendingEffectKey PendingEffectKey => PendingEffectKeys.ParryWatch;

    public bool HasImmediateEffect => true;

    public string? FindError(Usage usage) =>
        usage.Choice is null ? null : "選択を受け付けません。";

    public void Resolve(Usage usage, EffectContext context)
    {
        context.GainBarrier(Barrier.Get(usage.Used.IsUpgraded));
        context.AddPendingEffect(new ParryWatchPending());
    }
}

/// <summary>
/// 受け流しの監視：直後の相手ターンに、相手の直接攻撃（固有攻撃を含む。爆弾・強化マナ・刻印などは除く）を1以上吸収したら、
/// 次の自ターンの追加抽選の権利（<see cref="ParryExtraDrawPending"/>）に引き継いで消費する。
/// </summary>
public sealed record ParryWatchPending : PendingEffect
{
    public override PendingEffectKey Key => PendingEffectKeys.ParryWatch;

    public override PendingEffectExpiry Expiry => PendingEffectExpiry.NextOpponentTurnEnd;

    public override void OnDamageTaken(DamageContext context, DamageResult result, PendingEffectContext effectContext)
    {
        // 直接ダメージ（IsDirect）ではなく直接攻撃（IsDirectAttack）を見る。吸収はバリアが削られた量。
        if (context.Source == effectContext.Actor || !context.IsDirectAttack || result.BarrierDamage < 1)
        {
            return;
        }

        effectContext.AddPendingEffect(new ParryExtraDrawPending());
        effectContext.Consume();
    }
}

/// <summary>
/// 受け流しの2段目：次の自ターン開始時、通常の抽選の後に1個追加で引く（当ターン抽選と同じ扱い）。監視とは別のキーで、同名の判定に含めない（M4-BAT-004）。
/// </summary>
public sealed record ParryExtraDrawPending : PendingEffect
{
    public override PendingEffectKey Key => PendingEffectKeys.ParryExtraDraw;

    public override int ScheduledExtraDraws => 1;

    public override PendingEffectExpiry Expiry => PendingEffectExpiry.OwnerNextTurnStart;

    public override void OnOwnerTurnStarted(PendingEffectContext effectContext)
    {
        effectContext.DrawMana();
        effectContext.Consume();
    }
}
