using Godot;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Game.Ui;

/// <summary>画面の色。値は承認済みモック（戦闘）の色に合わせる。</summary>
internal static class Palette
{
    public static readonly Color Background = new("#1a212d");
    public static readonly Color Text = new("#e3e4e7");
    public static readonly Color Muted = new("#a3adb9");
    public static readonly Color Gold = new("#d3bd86");
    public static readonly Color GoldLight = new("#efd69b");
    public static readonly Color BarrierText = new("#a5c8e6");
    public static readonly Color PanelBg = new("#192230e8");
    public static readonly Color PanelBorder = new("#596473");
    public static readonly Color DialogBg = new("#202936");
    public static readonly Color DialogBorder = new("#a99262");
    public static readonly Color Scrim = new("#070b13b5");
    public static readonly Color BarBg = new("#303743");
    public static readonly Color EnemyHp = new("#c77e75");
    public static readonly Color HeroHp = new("#8eb7ac");
    public static readonly Color PrimaryBg = new("#493e2b");
    public static readonly Color PrimaryText = new("#e9dbb4");
    public static readonly Color ButtonBg = new("#242e3c");
    public static readonly Color ButtonBorder = new("#687484");
    public static readonly Color Error = new("#e08a7e");
    public static readonly Color Placeholder = new("#2a3442");

    private static readonly Color Red = new("#cc7871");
    private static readonly Color Blue = new("#86aedb");
    private static readonly Color Yellow = new("#dbbd68");
    private static readonly Color AnySlot = new("#535f6f");

    public static Color Of(ManaColor color) => color switch
    {
        ManaColor.Red => Red,
        ManaColor.Blue => Blue,
        ManaColor.Yellow => Yellow,
        _ => throw new ArgumentOutOfRangeException(nameof(color), color, null),
    };

    public static Color Of(CostSlot slot) => slot switch
    {
        CostSlot.Red => Red,
        CostSlot.Blue => Blue,
        CostSlot.Yellow => Yellow,
        CostSlot.Any => AnySlot,
        _ => throw new ArgumentOutOfRangeException(nameof(slot), slot, null),
    };

    /// <summary>カードの枠の色（種類ごと。モックの攻撃＝赤系・防御＝青系・補助＝黄系）。</summary>
    public static Color Frame(CardKind kind) => kind switch
    {
        CardKind.Attack => new Color("#825b60"),
        CardKind.Defense => new Color("#557c9b"),
        CardKind.Support => new Color("#93804c"),
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, null),
    };
}
