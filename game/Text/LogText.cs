using ThroneOfSuccession.Content.Text;
using ThroneOfSuccession.Core.Combat;
using Side = ThroneOfSuccession.Core.Combat.Side;

namespace ThroneOfSuccession.Game.Text;

/// <summary>戦闘ログの記録（<see cref="BattleLogEntry"/>）を画面に出す文にする。記録の中身は進め役が決め、ここでは整形だけを行う。</summary>
internal static class LogText
{
    /// <param name="entry">記録1件。</param>
    /// <param name="sideName">陣営の表示名。</param>
    /// <returns>文と、ターンの区切り（見出し）か。</returns>
    public static (string Text, bool IsHeading) Format(BattleLogEntry entry, Func<Side, string> sideName) => entry switch
    {
        TurnStartedEntry e => ($"ターン{e.Turn}　{sideName(e.Side)}の手番　引いた：{GameText.ManaList(e.Drawn)}{(e.Carried.Count > 0 ? $"　持越：{GameText.ManaList(e.Carried)}" : "")}", true),
        PlayedEntry e => ($"{sideName(e.Side)}：{PlayableText.Name(e.Used)}（支払い：{GameText.ManaList(e.Paid)}）{Damage(e.BodyDamage)}", false),
        TraitTriggeredEntry e => ($"{sideName(e.Side)}の「{TraitText.Name(e.Trait)}」が発動", false),
        VitalsChangedEntry e => ($"{sideName(e.Side)}　{Vitals(e)}", false),
        PendingEffectAddedEntry e => ($"{sideName(e.Owner)}に待機効果「{PendingEffectText.Describe(e.Effect)}」（{GameText.Expiry(e.Effect.Expiry)}）", false),
        PendingEffectRemovedEntry e => ($"{sideName(e.Owner)}の待機効果「{PendingEffectText.Describe(e.Effect)}」が消えた", false),
        ManaSavedEntry e => ($"{sideName(e.Side)}が自ターンを終えた（保存：{GameText.ManaList(e.Saved)}）", false),
        BattleEndedEntry e => ($"決着：{sideName(e.Winner)}の勝利", true),
        _ => (entry.ToString() ?? "", false),
    };

    private static string Damage(IReadOnlyList<DamageResult> results)
    {
        if (results.Count == 0)
        {
            return "";
        }

        var parts = results.Select(r =>
        {
            var detail = new List<string>();
            if (r.BarrierDamage > 0)
            {
                detail.Add($"バリアで{r.BarrierDamage}吸収");
            }

            detail.Add($"HPに{r.HpDamage}");
            if (r.Nullified > 0)
            {
                detail.Add($"{r.Nullified}無効");
            }

            return string.Join("・", detail);
        });
        return $"　→ {string.Join("／", parts)}";
    }

    private static string Vitals(VitalsChangedEntry e)
    {
        var parts = new List<string>();
        if (e.HpBefore != e.HpAfter)
        {
            parts.Add($"HP {e.HpBefore}→{e.HpAfter}");
        }

        if (e.BarrierBefore != e.BarrierAfter)
        {
            parts.Add($"バリア {e.BarrierBefore}→{e.BarrierAfter}");
        }

        return string.Join("、", parts);
    }
}
