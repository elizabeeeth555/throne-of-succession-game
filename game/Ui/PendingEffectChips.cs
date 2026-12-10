using Godot;
using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Game.Ui;

/// <summary>
/// 待機効果のアイコン（小さなチップ）の並び。HPバーの下に置く（M4-UI-001）。
/// 1つの効果につき1チップで、ホバーのツールチップに効果の名前（<see cref="PendingEffectText.Describe"/>）を出す。
/// 幅に収まらないときは折り返す。効果がなければ空の入れ物（見えない）を返す。
/// </summary>
internal static class PendingEffectChips
{
    private const float ChipSize = 22;

    public static Control Create(IReadOnlyList<PendingEffect> effects)
    {
        var flow = new HFlowContainer { MouseFilter = Control.MouseFilterEnum.Ignore };
        flow.AddThemeConstantOverride("h_separation", 4);
        flow.AddThemeConstantOverride("v_separation", 4);
        flow.SizeFlagsHorizontal = Control.SizeFlags.ExpandFill;
        foreach (var effect in effects)
        {
            flow.AddChild(Chip(effect));
        }

        return flow;
    }

    private static Control Chip(PendingEffect effect)
    {
        var (symbol, color) = Look(effect);
        var chip = Widgets.Panel(Widgets.Box(color with { A = 0.22f }, color, radius: 11));
        chip.MouseFilter = Control.MouseFilterEnum.Stop;
        chip.CustomMinimumSize = new Vector2(ChipSize, ChipSize);
        chip.TooltipText = Describe(effect);
        var label = Widgets.Label(symbol, 12, color);
        label.HorizontalAlignment = HorizontalAlignment.Center;
        label.VerticalAlignment = VerticalAlignment.Center;
        chip.AddChild(label);
        return chip;
    }

    private static string Describe(PendingEffect effect)
    {
        try
        {
            return PendingEffectText.Describe(effect);
        }
        catch (NotSupportedException)
        {
            return "待機効果";
        }
    }

    /// <summary>チップの1文字の記号と色。知らない種類は「？」にして、表示が止まらないようにする。</summary>
    private static (string Symbol, Color Color) Look(PendingEffect effect) => effect switch
    {
        BasicSupportPending => ("補", Palette.Gold),
        AmplifyPending => ("増", Palette.Of(ManaColor.Red)),
        ParryWatchPending => ("受", Palette.BarrierText),
        ParryExtraDrawPending => ("抽", Palette.Of(ManaColor.Yellow)),
        _ => ("？", Palette.Muted),
    };
}
