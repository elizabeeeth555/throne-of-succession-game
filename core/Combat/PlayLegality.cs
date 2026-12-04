using System.Diagnostics.CodeAnalysis;

namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// カード・固有行動の使用の合法性の判定。状態も乱数も変えない。英雄と敵で同じ判定を使う。
/// どれにも共通の判定（同名の待機効果を含む）と、効果ごとの判定（<see cref="ICardEffect.FindError"/>）の2層にする。
/// </summary>
internal static class PlayLegality
{
    /// <summary>手番の陣営がこの要求で使えるかを判定し、使えるなら使用の内容を返す。</summary>
    public static bool TryValidate(
        Battle battle,
        PlayRequest request,
        [NotNullWhen(true)] out Usage? usage,
        [NotNullWhen(false)] out string? error)
    {
        if (!TryPrepare(battle, request, out var prepared, out error))
        {
            usage = null;
            return false;
        }

        error = prepared.Used.Effect.FindError(prepared);
        usage = error is null ? prepared : null;
        return usage is not null;
    }

    /// <summary>
    /// 共通の判定だけを行い、使用の内容を組み立てる。候補を出す効果なら候補も作る（戦闘の乱数は進めない）。
    /// 固有の判定（選択の検証を含む）はしないので、選択を決める前の候補の提示に使う。
    /// </summary>
    public static bool TryPrepare(
        Battle battle,
        PlayRequest request,
        [NotNullWhen(true)] out Usage? usage,
        [NotNullWhen(false)] out string? error)
    {
        ArgumentNullException.ThrowIfNull(request);
        ArgumentNullException.ThrowIfNull(request.Payment);
        usage = null;
        if (!TryValidateCommon(battle, request, out var used, out var paid, out error))
        {
            return false;
        }

        if (!TryCheckSameNamePendingEffect(battle.Active, used, out var canAttachPendingEffect, out error))
        {
            return false;
        }

        usage = new Usage(battle, battle.ActiveSide, used, paid, request.Choice) { CanAttachPendingEffect = canAttachPendingEffect };
        if (used.Effect is ICandidateEffect candidateEffect)
        {
            usage = usage with { Candidates = battle.PeekCandidates(candidateEffect, usage) };
        }

        return true;
    }

    // どれにも共通の判定：決着・使えるものにあるか・使用制限・枠の数・重複・存在・色。
    private static bool TryValidateCommon(
        Battle battle,
        PlayRequest request,
        [NotNullWhen(true)] out Playable? used,
        [NotNullWhen(true)] out IReadOnlyList<Mana>? paid,
        [NotNullWhen(false)] out string? error)
    {
        used = null;
        paid = null;
        if (battle.IsOver)
        {
            error = "戦闘は決着しています。";
            return false;
        }

        var active = battle.Active;
        var found = active.FindPlayable(request.Playable);
        if (found is null)
        {
            error = $"{request.Playable} は使えるもの（手札・固有行動）にありません。";
            return false;
        }

        // 固有行動はマナが許す限り反復できるので、使用済みかを見るのは自ターン1回のもの（カード）だけ（M4-BAT-001・M4-ENEMY-001）。
        if (found.UsageLimit == UsageLimit.OncePerTurn && active.IsUsed(found.Key))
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

        used = found;
        // 効果が受け取った一覧をキャストで書き換えられないよう、読み取り専用のビューで渡す。
        paid = Array.AsReadOnly(mana);
        error = null;
        return true;
    }

    /// <summary>
    /// 同名の待機効果（M4-BAT-004）。使う陣営に、効果が宣言したキー（<see cref="IPendingEffectSource.PendingEffectKey"/>）の待機効果が残っている間は、
    /// 待機効果だけのカードは使えない（合法な手に含めない）。即時効果も持つカードは使え、待機効果は付けない（追加・上書き・期限延長をしない）。
    /// 2段目の待機効果は別のキーなので、ここでは数えない。
    /// </summary>
    private static bool TryCheckSameNamePendingEffect(
        Combatant user,
        Playable used,
        out bool canAttachPendingEffect,
        [NotNullWhen(false)] out string? error)
    {
        canAttachPendingEffect = true;
        error = null;
        if (used.Effect is not IPendingEffectSource source || !user.HasPendingEffect(source.PendingEffectKey))
        {
            return true;
        }

        if (!source.HasImmediateEffect)
        {
            error = $"同名の待機効果（{source.PendingEffectKey}）が残っている間は使えません。";
            return false;
        }

        canAttachPendingEffect = false;
        return true;
    }

    /// <summary>この色の実マナ1個で、印字コストの1枠を満たせるか。</summary>
    internal static bool Satisfies(CostSlot slot, ManaColor color) => slot switch
    {
        CostSlot.Any => true,
        CostSlot.Red => color == ManaColor.Red,
        CostSlot.Blue => color == ManaColor.Blue,
        CostSlot.Yellow => color == ManaColor.Yellow,
        _ => throw new ArgumentOutOfRangeException(nameof(slot), slot, null),
    };
}
