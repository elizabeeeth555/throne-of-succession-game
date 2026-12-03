using System.Diagnostics.CodeAnalysis;

namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カードの使用の合法性の判定。状態も乱数も変えない。英雄と敵で同じ判定を使う。
/// どのカードにも共通の判定と、効果ごとの判定（<see cref="ICardEffect.FindError"/>）の2層にする。
/// </summary>
internal static class PlayLegality
{
    /// <summary>手番の陣営がこの要求でカードを使えるかを判定し、使えるなら使用の内容を返す。</summary>
    public static bool TryValidate(
        Battle battle,
        PlayRequest request,
        [NotNullWhen(true)] out CardPlay? play,
        [NotNullWhen(false)] out string? error)
    {
        ArgumentNullException.ThrowIfNull(request);
        ArgumentNullException.ThrowIfNull(request.Payment);
        play = null;
        if (!TryValidateCommon(battle, request, out var card, out var paid, out error))
        {
            return false;
        }

        var candidate = new CardPlay(battle.Active, battle.Opponent, card, paid, request.Choice);
        error = card.Definition.Effect.FindError(candidate);
        if (error is not null)
        {
            return false;
        }

        play = candidate;
        return true;
    }

    // どのカードにも共通の判定：決着・手札にあるか・使用済み・枠の数・重複・存在・色。
    private static bool TryValidateCommon(
        Battle battle,
        PlayRequest request,
        [NotNullWhen(true)] out CardInstance? card,
        [NotNullWhen(true)] out IReadOnlyList<Mana>? paid,
        [NotNullWhen(false)] out string? error)
    {
        card = null;
        paid = null;
        if (battle.IsOver)
        {
            error = "戦闘は決着しています。";
            return false;
        }

        var active = battle.Active;
        var found = active.FindCard(request.Card);
        if (found is null)
        {
            error = $"個体ID {request.Card} のカードは手札にありません。";
            return false;
        }

        if (active.IsCardUsed(found.Id))
        {
            error = "このカードはこの自ターンに使用済みです。";
            return false;
        }

        var cost = found.Cost;
        var payment = request.Payment;
        if (payment.Count != cost.Count)
        {
            error = $"コスト{cost.Count}枠に対して{payment.Count}個のマナが指定されています。";
            return false;
        }

        // 1個の実マナで複数の枠を満たすことはできない。
        if (payment.Distinct().Count() != payment.Count)
        {
            error = "同じマナを複数の枠に使えません。";
            return false;
        }

        var mana = new Mana[cost.Count];
        for (var i = 0; i < cost.Count; i++)
        {
            var slotMana = active.AvailableMana.SingleOrDefault(m => m.Id == payment[i]);
            if (slotMana is null)
            {
                error = $"使えるマナにID {payment[i]} がありません。";
                return false;
            }

            if (!Satisfies(cost[i], slotMana.Color))
            {
                error = $"コストの{i + 1}枠目（{cost[i]}）を{slotMana.Color}のマナでは満たせません。";
                return false;
            }

            mana[i] = slotMana;
        }

        card = found;
        // 効果が受け取った一覧をキャストで書き換えられないよう、読み取り専用のビューで渡す。
        paid = Array.AsReadOnly(mana);
        error = null;
        return true;
    }

    private static bool Satisfies(CostSlot slot, ManaColor color) => slot switch
    {
        CostSlot.Any => true,
        CostSlot.Red => color == ManaColor.Red,
        CostSlot.Blue => color == ManaColor.Blue,
        CostSlot.Yellow => color == ManaColor.Yellow,
        _ => throw new ArgumentOutOfRangeException(nameof(slot), slot, null),
    };
}
