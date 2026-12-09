using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;

namespace ThroneOfSuccession.Game.Text;

/// <summary>画面に出す短い語（流派・種類・色・マナ）。</summary>
internal static class GameText
{
    public static string Style(CardStyle style) => style switch
    {
        CardStyle.Power => "力",
        CardStyle.Guard => "護",
        CardStyle.Technique => "技",
        CardStyle.Common => "共通",
        _ => throw new ArgumentOutOfRangeException(nameof(style), style, null),
    };

    /// <summary>マスの種類（M4-MAP-001）。</summary>
    public static string NodeKind(MapNodeKind kind) => kind switch
    {
        MapNodeKind.NormalBattle => "通常戦",
        MapNodeKind.EliteBattle => "エリート戦",
        MapNodeKind.KingBattle => "王戦",
        MapNodeKind.CardAcquisition => "カード獲得",
        MapNodeKind.ManaWorkshop => "マナ工房",
        MapNodeKind.InscriptionWorkshop => "刻印工房",
        MapNodeKind.Merchant => "行商人",
        MapNodeKind.HealingSpring => "治癒の泉",
        MapNodeKind.KingsGate => "王門の支度場",
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, null),
    };

    /// <summary>マスの番号（例：「08」。王戦のマスは「王戦」）。</summary>
    public static string Row(int row) => row > RunMap.LastRow ? "王戦" : $"{row:00}";

    /// <summary>ランの終わり方（M4-RUN-003。相打ちは敗北として扱い、相打ちであることを添える）。</summary>
    public static string Outcome(RunOutcome outcome) => outcome switch
    {
        RunOutcome.Victory => "勝利",
        RunOutcome.Defeat => "敗北",
        RunOutcome.MutualDefeat => "敗北（相打ち）",
        RunOutcome.Retired => "リタイア",
        _ => throw new ArgumentOutOfRangeException(nameof(outcome), outcome, null),
    };

    /// <summary>プレイ時間（例：「0:12:34」。時間・分・秒で、1秒未満は切り捨て）。</summary>
    public static string PlayTime(TimeSpan time) => $"{(long)time.TotalHours}:{time.Minutes:00}:{time.Seconds:00}";

    public static string Kind(CardKind kind) => kind switch
    {
        CardKind.Attack => "攻撃",
        CardKind.Defense => "防御",
        CardKind.Support => "補助",
        _ => throw new ArgumentOutOfRangeException(nameof(kind), kind, null),
    };

    public static string Color(ManaColor color) => color switch
    {
        ManaColor.Red => "赤",
        ManaColor.Blue => "青",
        ManaColor.Yellow => "黄",
        _ => throw new ArgumentOutOfRangeException(nameof(color), color, null),
    };

    public static string Slot(CostSlot slot) => slot switch
    {
        CostSlot.Red => "赤",
        CostSlot.Blue => "青",
        CostSlot.Yellow => "黄",
        CostSlot.Any => "任意",
        _ => throw new ArgumentOutOfRangeException(nameof(slot), slot, null),
    };

    /// <summary>マナの種類（例：「赤」「赤（持越）」）。</summary>
    public static string Kind(ManaKind kind) => kind.IsCarried ? $"{Color(kind.Color)}（持越）" : Color(kind.Color);

    /// <summary>マナ1個（例：「赤」「赤（持越）」）。</summary>
    public static string Mana(Mana mana) => Kind(ManaKind.Of(mana));

    /// <summary>マナ1個とID（開発用の表示。例：「赤#3」「赤#3持」）。</summary>
    public static string ManaWithId(Mana mana) => $"{Color(mana.Color)}#{mana.Id}{(mana.IsCarried ? "持" : "")}";

    /// <summary>マナの並び（例：「赤・青」）。空なら「なし」。</summary>
    public static string ManaList(IEnumerable<Mana> mana)
    {
        var text = string.Join("・", mana.Select(Mana));
        return text.Length == 0 ? "なし" : text;
    }

    public static string Expiry(PendingEffectExpiry expiry) => expiry switch
    {
        PendingEffectExpiry.OwnerNextTurnStart => "持ち主の次の自ターン開始まで",
        PendingEffectExpiry.NextOpponentTurnEnd => "直後の相手ターン終了まで",
        PendingEffectExpiry.OwnerNextTurnEnd => "持ち主の次の自ターン終了まで",
        _ => throw new ArgumentOutOfRangeException(nameof(expiry), expiry, null),
    };
}
