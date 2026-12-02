namespace ThroneOfSuccession.Core.Combat;

/// <summary>実マナの色。赤＝攻撃、青＝防御、黄＝特殊。</summary>
public enum ManaColor
{
    Red,
    Blue,
    Yellow,
}

/// <summary>カードに印字されたコストの1枠。色枠は同色の実マナ1個、任意枠はどの色の実マナでも1個で満たす。</summary>
public enum CostSlot
{
    Red,
    Blue,
    Yellow,
    Any,
}

/// <summary>
/// 袋から引いた実マナ1個。<see cref="Id"/> は戦闘内で一意で、同じ色でも個体を区別する。
/// </summary>
/// <param name="IsCarried">前の自ターンにマナプールへ保存して持ち越した個体なら true。持ち越し分は再保存できない。</param>
public sealed record Mana(ManaId Id, ManaColor Color, bool IsCarried);
