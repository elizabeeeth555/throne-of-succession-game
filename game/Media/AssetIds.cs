using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Game.Media;

/// <summary>
/// 素材を引くID。既存のID（敵ID・カードの種類ID）から作り、表示名はIDにしない。
/// 対応づけ（IDから素材ファイルへ）は <see cref="AssetLibrary"/> に置く。
/// </summary>
public static class AssetIds
{
    /// <summary>効果音：カードを使った。</summary>
    public const string CardPlayedSe = "se.card_played";

    /// <summary>効果音：自ターンを終えた。</summary>
    public const string TurnEndedSe = "se.turn_ended";

    /// <summary>効果音：敵が行動した。</summary>
    public const string EnemyActedSe = "se.enemy_acted";

    /// <summary>効果音：決着した。</summary>
    public const string BattleEndedSe = "se.battle_ended";

    /// <summary>戦闘の曲。</summary>
    public const string BattleBgm = "bgm.battle";

    /// <summary>敵の立ち絵。</summary>
    public static string Portrait(EnemyId enemy) => $"portrait.{enemy.Value}";

    /// <summary>英雄の立ち絵（容姿のキーごと）。</summary>
    public static string HeroPortrait(string appearance) => $"portrait.{appearance}";

    /// <summary>カード絵（種類ごと。強化しても同じ絵）。</summary>
    public static string CardArt(CardId card) => $"card.{card.Value}";
}
