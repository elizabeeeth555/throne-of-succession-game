namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// ダメージの計算と適用。勝敗の判定はしない（<see cref="Battle"/> が適用のたびに1か所で行う）。
/// </summary>
internal static class DamageResolver
{
    /// <summary>
    /// 受ける陣営の今のバリア・HPに対して、ダメージ1件の結果を計算する。状態は変えない。
    /// 計算の順番：基礎値 → 倍率 → 加算 → 無効化 → 吸収・貫通 → HP（M4-BAT-004）。
    /// </summary>
    /// <param name="target">受ける陣営。</param>
    /// <param name="baseAmount">効果が確定した基礎値。</param>
    /// <param name="context">ダメージの文脈。</param>
    public static DamageResult Calculate(Combatant target, int baseAmount, DamageContext context)
    {
        ArgumentNullException.ThrowIfNull(target);
        ArgumentOutOfRangeException.ThrowIfNegative(baseAmount);
        ArgumentNullException.ThrowIfNull(context);

        // 基礎値：カード固有の値は効果が確定して渡す。
        var amount = baseAmount;

        // 倍率（切り捨て）→ 加算：出すダメージを修正する効果を入れるときに、この順でここに置く。今は修正しない。

        // 無効化：受けるダメージを無効にする効果を入れるときに、ここに置く。今は無効化しない。
        var nullified = 0;
        amount -= nullified;

        // 吸収・貫通：バリア無視なら全量、通常なら貫通量（無効化の後の量まで）をバリアに吸収させない。
        var passing = context.Mitigation == DamageMitigation.IgnoreBarrier ? amount : Math.Min(context.Piercing, amount);
        var barrierDamage = Math.Min(target.Barrier, amount - passing);

        // HP：吸収されなかった残り。HPを0未満にしない。
        var hpDamage = Math.Min(target.Hp, amount - barrierDamage);

        return new DamageResult(barrierDamage, hpDamage, nullified);
    }

    /// <summary>ダメージ1件を計算して受ける陣営に適用し、結果を返す。</summary>
    public static DamageResult Apply(Combatant target, int baseAmount, DamageContext context)
    {
        var result = Calculate(target, baseAmount, context);
        target.ApplyDamage(result);
        return result;
    }
}
