using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Heroes;

/// <summary>
/// 英雄の戦闘での条件と初期手札（M4-RUN-001・M4-BAT-001・M4-BAT-002）。
/// </summary>
public static class HeroLoadout
{
    /// <summary>英雄が常時保持する手札の枚数（M4-BAT-001「英雄・王は固定5枚を常時保持」）。</summary>
    public const int HandSize = 5;

    private const int Hp = 40;
    private const int DrawCount = 3;
    private const int MaxPoolSize = 2;

    private static readonly IReadOnlyList<ManaColor> Bag = Array.AsReadOnly(
    [
        ManaColor.Red, ManaColor.Red, ManaColor.Red,
        ManaColor.Blue, ManaColor.Blue, ManaColor.Blue,
        ManaColor.Yellow, ManaColor.Yellow, ManaColor.Yellow,
    ]);

    /// <summary>
    /// 流派の初期手札：基本攻撃2枚・基本防御1枚・基本補助1枚＋流派のカード1枚（力＝強撃、護＝受け流し、技＝分岐術。M4-RUN-001）。
    /// 個体IDはこの順に1〜5。どれも強化していない。
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">流派が力・護・技でない場合（共通は英雄の流派ではない）。</exception>
    public static IReadOnlyList<CardInstance> StarterHand(CardStyle style)
    {
        var styleCard = style switch
        {
            CardStyle.Power => CardCatalog.PowerStrike,
            CardStyle.Guard => CardCatalog.Parry,
            CardStyle.Technique => CardCatalog.BranchArt,
            _ => throw new ArgumentOutOfRangeException(nameof(style), style, "英雄の流派は力・護・技のいずれかです。"),
        };

        CardDefinition[] definitions = [CardCatalog.BasicAttack, CardCatalog.BasicAttack, CardCatalog.BasicDefense, CardCatalog.BasicSupport, styleCard];
        return Array.AsReadOnly(definitions.Select((d, i) => new CardInstance(new CardInstanceId(i + 1), d, isUpgraded: false)).ToArray());
    }

    /// <summary>手札から英雄の戦闘開始時の条件を作る：HP40・袋は赤3青3黄3・抽選3・プール2（M4-RUN-001・M4-BAT-002）。</summary>
    /// <exception cref="ArgumentException">手札がちょうど <see cref="HandSize"/> 枚でない場合。</exception>
    public static CombatantSetup CreateSetup(IReadOnlyList<CardInstance> hand)
    {
        ArgumentNullException.ThrowIfNull(hand);
        if (hand.Count != HandSize)
        {
            throw new ArgumentException($"英雄の手札は{HandSize}枚です（{hand.Count}枚が指定されました）。", nameof(hand));
        }

        return new CombatantSetup(Hp, Array.AsReadOnly<Playable>([.. hand]), Bag, DrawCount, MaxPoolSize);
    }
}
