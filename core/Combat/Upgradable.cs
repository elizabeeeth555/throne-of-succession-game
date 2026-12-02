namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 強化で変わる値の組（通常, 強化後）。SPECが強化後を絶対値で書いているので、差分ではなく両方の値を持つ。
/// </summary>
public readonly record struct Upgradable<T>(T Normal, T Upgraded)
{
    public T Get(bool upgraded) => upgraded ? Upgraded : Normal;

    // カタログで (4, 6) のように書けるようにする。
    public static implicit operator Upgradable<T>((T Normal, T Upgraded) value) => new(value.Normal, value.Upgraded);
}
