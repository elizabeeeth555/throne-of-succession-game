using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Combat;

/// <summary>
/// 共通土台のテスト用の待機効果。キーと期限だけを持ち、フックでは何もしない。性質を足すものは下の派生型で表す。
/// カタログの待機効果（content）から切り離し、共通土台のテストが具体的な効果の変更に引きずられないようにする。
/// </summary>
internal record TestPending(string KeyValue, PendingEffectExpiry ExpiryValue = PendingEffectExpiry.OwnerNextTurnStart) : PendingEffect
{
    public override PendingEffectKey Key => new(KeyValue);

    public override PendingEffectExpiry Expiry => ExpiryValue;
}

/// <summary>持ち主が出す正の値（ダメージ・バリア）に決めた量を足す。<paramref name="Consume"/> なら足した値を出したことで消費する。</summary>
internal sealed record AddingPending(string KeyValue, int Addition, bool Consume) : TestPending(KeyValue)
{
    public override OutgoingModification ModifyOutgoing(OutgoingValue value) =>
        value.BaseAmount > 0 ? new(Addition, Consume) : OutgoingModification.None;
}

/// <summary>持ち主が出す正の値（ダメージ・バリア）に決めた倍率（百分率）をかける。消費はしない。</summary>
internal sealed record MultiplyingPending(string KeyValue, int MultiplierPercent) : TestPending(KeyValue)
{
    public override OutgoingModification ModifyOutgoing(OutgoingValue value) =>
        value.BaseAmount > 0 ? new(Addition: 0, Consume: false, MultiplierPercent) : OutgoingModification.None;
}

/// <summary>持ち主の次の使用で、値の修正によらず消費する。</summary>
internal sealed record ConsumedByPlayPending(string KeyValue) : TestPending(KeyValue)
{
    public override bool IsConsumedBy(Usage usage) => true;
}

/// <summary>受けたダメージの通知を記録する。</summary>
internal sealed record DamageRecordingPending(string KeyValue, List<(DamageContext Context, DamageResult Result)> Log) : TestPending(KeyValue)
{
    public override void OnDamageTaken(DamageContext context, DamageResult result, PendingEffectContext effectContext) =>
        Log.Add((context, result));
}

/// <summary>受けたダメージの通知で、決めた操作をする。</summary>
internal sealed record DamageReactingPending(string KeyValue, Action<PendingEffectContext> React) : TestPending(KeyValue)
{
    public override void OnDamageTaken(DamageContext context, DamageResult result, PendingEffectContext effectContext) =>
        React(effectContext);
}

/// <summary>持ち主の自ターン開始で、決めた操作をする。</summary>
internal sealed record TurnStartPending(string KeyValue, Action<PendingEffectContext> React, PendingEffectExpiry ExpiryValue = PendingEffectExpiry.OwnerNextTurnStart)
    : TestPending(KeyValue, ExpiryValue)
{
    public override void OnOwnerTurnStarted(PendingEffectContext effectContext) => React(effectContext);
}

/// <summary>持ち主の自ターン開始で自分を消費し、同じキー・同じ値の待機効果（自分の複製）を付け直す。</summary>
internal sealed record ReattachingPending(string KeyValue) : TestPending(KeyValue)
{
    public override void OnOwnerTurnStarted(PendingEffectContext effectContext)
    {
        effectContext.Consume();
        effectContext.AddPendingEffect(this with { });
    }
}

/// <summary>
/// 待機効果を付けるテスト用の効果。宣言したキー・即時効果の有無に従い、即時効果（バリア）を解決してから待機効果を付ける。
/// </summary>
/// <param name="key">付ける待機効果のキー（宣言）。</param>
/// <param name="immediateBarrier">即時効果として得るバリア。0なら即時効果を持たない（待機効果だけのカード）。</param>
/// <param name="create">付ける待機効果。</param>
/// <param name="afterAttach">待機効果を付けた後に、同じ本体の中で続けて行う操作。</param>
internal sealed class PendingSourceEffect(
    string key,
    int immediateBarrier,
    Func<PendingEffect> create,
    Action<EffectContext>? afterAttach = null) : IPendingEffectSource
{
    /// <summary>直前の解決で待機効果を付けられたか。</summary>
    public bool? LastAttached { get; private set; }

    public PendingEffectKey PendingEffectKey => new(key);

    public bool HasImmediateEffect => immediateBarrier > 0;

    public string? FindError(Usage usage) => null;

    public void Resolve(Usage usage, EffectContext context)
    {
        if (immediateBarrier > 0)
        {
            context.GainBarrier(immediateBarrier);
        }

        LastAttached = context.AddPendingEffect(create());
        afterAttach?.Invoke(context);
    }
}
