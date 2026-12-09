using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;

namespace ThroneOfSuccession.Content.Heroes;

/// <summary>
/// 英雄の流派ごとの初期構成（M4-RUN-001）：初期デッキと初期刻印。あわせて、英雄の名前・容姿の抽選のもとを持つ。
/// HP・袋・抽選数・プール上限はランの状態（<see cref="RunState"/>）が持ち、戦闘の条件は <see cref="RunState.CreateHeroSetup"/> で作る。
/// </summary>
public static class HeroLoadout
{
    /// <summary>刻印の条件「同調」（M4-INS-001）。色は刻印ごとに持つ。</summary>
    public static InscriptionConditionId Attunement { get; } = new("attunement");

    /// <summary>力の初期刻印の効果：即時通常ダメージ1（M4-RUN-001）。</summary>
    public static InscriptionEffectId StarterDamage { get; } = new("starter_damage");

    /// <summary>護の初期刻印の効果：バリア1（M4-RUN-001）。</summary>
    public static InscriptionEffectId StarterBarrier { get; } = new("starter_barrier");

    /// <summary>技の初期刻印の効果：次カードの正のダメージ／バリア1加算（M4-RUN-001）。</summary>
    public static InscriptionEffectId StarterNextCardBonus { get; } = new("starter_next_card_bonus");

    /// <summary>
    /// 流派の初期構成。デッキは基本攻撃2枚・基本防御1枚・基本補助1枚＋流派のカード1枚（力＝強撃、護＝受け流し、技＝分岐術）の編成順、
    /// 刻印は同調（流派の色）＋流派の専用弱効果（M4-RUN-001）。
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">流派が力・護・技でない場合（共通は英雄の流派ではない）。</exception>
    public static StarterKit Kit(CardStyle style)
    {
        var (styleCard, color, effect) = style switch
        {
            CardStyle.Power => (CardCatalog.PowerStrike, ManaColor.Red, StarterDamage),
            CardStyle.Guard => (CardCatalog.Parry, ManaColor.Blue, StarterBarrier),
            CardStyle.Technique => (CardCatalog.BranchArt, ManaColor.Yellow, StarterNextCardBonus),
            _ => throw new ArgumentOutOfRangeException(nameof(style), style, "英雄の流派は力・護・技のいずれかです。"),
        };

        CardDefinition[] deck = [CardCatalog.BasicAttack, CardCatalog.BasicAttack, CardCatalog.BasicDefense, CardCatalog.BasicSupport, styleCard];
        return new StarterKit([.. deck.Select(d => d.Id)], new Inscription(Attunement, color, effect));
    }

    /// <summary>
    /// 英雄の名前・容姿の抽選のもと（M4-RUN-001。候補の生成は <see cref="HeroSelection.Generate"/>）。
    /// SPECに候補の一覧はないので、最小限の仮の一覧を置く。容姿は立ち絵の素材を引くキーで、素材はまだない（仮表示）。
    /// </summary>
    public static HeroLooks Looks { get; } = new(
        ["ヴェルク", "エルナ", "シオン", "カイル", "ミラ", "トウマ", "セラ", "リオ"],
        ["hero_a", "hero_b", "hero_c", "hero_d", "hero_e", "hero_f"]);
}
