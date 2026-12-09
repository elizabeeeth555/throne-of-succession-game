using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Run;

/// <summary>
/// 英雄の名前・容姿の抽選のもと（M4-RUN-001）。容姿は素材を引くキーで、性能には影響しない。
/// 3人の候補が同じ名前・同じ容姿にならないよう、どちらも候補の人数以上の異なる値を持つ。
/// </summary>
public sealed record HeroLooks
{
    /// <exception cref="ArgumentException">名前・容姿のどちらかが空白を含む、重複する、または候補の人数より少ない場合。</exception>
    public HeroLooks(IReadOnlyList<string> names, IReadOnlyList<string> appearances)
    {
        ArgumentNullException.ThrowIfNull(names);
        ArgumentNullException.ThrowIfNull(appearances);
        Check(names, nameof(names));
        Check(appearances, nameof(appearances));
        Names = [.. names];
        Appearances = [.. appearances];
    }

    public IReadOnlyList<string> Names { get; }

    public IReadOnlyList<string> Appearances { get; }

    private static void Check(IReadOnlyList<string> values, string name)
    {
        if (values.Any(string.IsNullOrWhiteSpace))
        {
            throw new ArgumentException("空の値があります。", name);
        }

        if (values.Distinct().Count() != values.Count)
        {
            throw new ArgumentException("同じ値が重複しています。", name);
        }

        if (values.Count < HeroSelection.Styles.Count)
        {
            throw new ArgumentException($"候補の人数（{HeroSelection.Styles.Count}）以上の値が必要です。", name);
        }
    }
}

/// <summary>
/// 英雄選択（M4-RUN-001）：力・護・技の各1人の候補と、今の選択。
/// 候補の名前・容姿は作った時点で一度だけ抽選して固定し、選択を変えても引き直さない。
/// 同じ候補をもう一度選ぶと解除、別の候補を選ぶと選択が移る。未選択では確定できない。
/// </summary>
public sealed class HeroSelection
{
    private HeroSelection(IReadOnlyList<Hero> candidates)
    {
        Candidates = candidates;
    }

    /// <summary>候補の流派（表示順）。</summary>
    public static IReadOnlyList<CardStyle> Styles { get; } = [CardStyle.Power, CardStyle.Guard, CardStyle.Technique];

    /// <summary>候補（<see cref="Styles"/> の順に各流派1人）。</summary>
    public IReadOnlyList<Hero> Candidates { get; }

    /// <summary>選んでいる候補。未選択なら null。</summary>
    public Hero? Selected { get; private set; }

    /// <summary>確定（冒険の開始）できるか。</summary>
    public bool CanConfirm => Selected is not null;

    /// <summary>
    /// 候補を作る。名前・容姿はそれぞれ <paramref name="looks"/> から重複なしに抽選する。
    /// </summary>
    /// <param name="looks">名前・容姿の抽選のもと。</param>
    /// <param name="seed">抽選の種。同じ種なら同じ候補になる。</param>
    public static HeroSelection Generate(HeroLooks looks, ulong seed)
    {
        ArgumentNullException.ThrowIfNull(looks);
        var random = new DeterministicRandom(seed);
        var names = Draw(looks.Names, Styles.Count, random);
        var appearances = Draw(looks.Appearances, Styles.Count, random);
        return new HeroSelection([.. Styles.Select((style, i) => new Hero(style, names[i], appearances[i]))]);
    }

    /// <summary>
    /// 流派の候補を選ぶ。選んでいる候補と同じなら解除し、別の候補なら選択を移す。
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">流派が力・護・技でない場合。</exception>
    public void Toggle(CardStyle style)
    {
        var candidate = Candidates.FirstOrDefault(c => c.Style == style)
            ?? throw new ArgumentOutOfRangeException(nameof(style), style, "英雄の流派は力・護・技のいずれかです。");
        Selected = Selected == candidate ? null : candidate;
    }

    /// <summary>選んでいる候補で確定する。</summary>
    /// <exception cref="InvalidOperationException">未選択の場合。</exception>
    public Hero Confirm() => Selected ?? throw new InvalidOperationException("英雄を選んでいません。");

    /// <summary>重複なしに <paramref name="count"/> 個を選ぶ（先頭から部分的にシャッフルする）。</summary>
    private static string[] Draw(IReadOnlyList<string> values, int count, DeterministicRandom random)
    {
        var pool = values.ToArray();
        for (var i = 0; i < count; i++)
        {
            var j = random.Next(i, pool.Length);
            (pool[i], pool[j]) = (pool[j], pool[i]);
        }

        return pool[..count];
    }
}
