using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Run;

/// <summary>
/// ランの英雄。流派と、表示に使う名前・容姿（M4-RUN-001）。容姿は素材を引くためのキーで、性能には影響しない。
/// </summary>
public sealed record Hero
{
    /// <exception cref="ArgumentOutOfRangeException">流派が力・護・技でない場合（共通は英雄の流派ではない）。</exception>
    public Hero(CardStyle style, string name, string appearance)
    {
        if (style is not (CardStyle.Power or CardStyle.Guard or CardStyle.Technique))
        {
            throw new ArgumentOutOfRangeException(nameof(style), style, "英雄の流派は力・護・技のいずれかです。");
        }

        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        ArgumentException.ThrowIfNullOrWhiteSpace(appearance);
        Style = style;
        Name = name;
        Appearance = appearance;
    }

    public CardStyle Style { get; }

    public string Name { get; }

    /// <summary>容姿（立ち絵などの素材を引くキー）。</summary>
    public string Appearance { get; }
}

/// <summary>
/// ランで所持するカード1枚（個体）。定義への参照は持たず、種類IDと強化の有無だけで表す（戦闘へ渡すときに定義を引く）。
/// </summary>
public sealed record RunCard(CardInstanceId Id, CardId Card, bool IsUpgraded);

/// <summary>ランの恒久袋のマナ1個（個体）。戦闘はこの色の並びを補充用構成として新しい袋を作る（M4-RUN-002）。</summary>
public sealed record PermanentMana(PermanentManaId Id, ManaColor Color);

/// <summary>
/// 刻印1つ。1つの条件×効果（M4-INS-001）。同調のように色を指定する条件では <paramref name="ConditionColor"/> に色を持つ。
/// 条件の判定と効果の解決は、刻印の効果を実装するときに扱う。
/// </summary>
public sealed record Inscription(InscriptionConditionId Condition, ManaColor? ConditionColor, InscriptionEffectId Effect);

/// <summary>
/// 英雄の流派ごとの初期デッキ（編成順）と初期刻印（M4-RUN-001）。具体的なカード・刻印はゲームの中身から渡す。
/// </summary>
public sealed record StarterKit
{
    /// <summary>戦闘デッキの枚数（M4-DECK-001「戦闘デッキ5枚」）。</summary>
    public const int DeckSize = 5;

    /// <exception cref="ArgumentException">デッキがちょうど <see cref="DeckSize"/> 枚でない、または種類ID・刻印のIDの指定がない場合。</exception>
    public StarterKit(IReadOnlyList<CardId> deck, Inscription inscription)
    {
        ArgumentNullException.ThrowIfNull(deck);
        ArgumentNullException.ThrowIfNull(inscription);
        if (deck.Count != DeckSize)
        {
            throw new ArgumentException($"初期デッキは{DeckSize}枚です（{deck.Count}枚が指定されました）。", nameof(deck));
        }

        if (deck.Any(id => id == default))
        {
            throw new ArgumentException("種類IDが指定されていないカードがあります。", nameof(deck));
        }

        if (inscription.Condition == default || inscription.Effect == default)
        {
            throw new ArgumentException("刻印の条件または効果のIDが指定されていません。", nameof(inscription));
        }

        Deck = Array.AsReadOnly(deck.ToArray());
        Inscription = inscription;
    }

    public IReadOnlyList<CardId> Deck { get; }

    public Inscription Inscription { get; }
}
