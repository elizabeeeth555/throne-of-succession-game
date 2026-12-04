namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 手番の陣営が自ターンを終えるときに、マナプールへ保存するマナを選ぶ状態（M4-BAT-002・M4-UI-001）。
/// 選んだもの（<see cref="Selected"/>）は、そのまま <see cref="Battle.EndTurn"/> に渡せる。戦闘の状態は変えない。
/// 作った後に戦闘の状態が変わったら作り直す。
/// </summary>
public sealed class PoolSaveSelection
{
    private readonly HashSet<ManaId> _selected;

    private PoolSaveSelection(IReadOnlyList<Mana> candidates, int maxCount)
    {
        Candidates = candidates;
        MaxCount = maxCount;
        // 候補が上限以下なら選ぶ余地がないので全部を選んでおき、超えたら未選択から選ばせる。
        // 英雄の上限は2なので、M4-UI-001「1〜2個なら自動選択、3個以上は初期未選択」と一致する。
        _selected = candidates.Count <= maxCount ? [.. candidates.Select(m => m.Id)] : [];
    }

    /// <summary>保存できるマナ：未使用の当ターン抽選分（追加抽選分を含む）。持ち越し分は再保存できないので含めない。使えるマナの並び順。</summary>
    public IReadOnlyList<Mana> Candidates { get; }

    /// <summary>保存できる最大個数（手番の陣営のプール上限）。</summary>
    public int MaxCount { get; }

    /// <summary>選ぶ必要があるか。候補がない、またはプール上限が0なら、選ばずに（何も保存せずに）自ターンを終える。</summary>
    public bool IsNeeded => Candidates.Count > 0 && MaxCount > 0;

    /// <summary>選んでいるマナ（候補の並び順）。</summary>
    public IReadOnlyList<ManaId> Selected => Array.AsReadOnly(Candidates.Select(m => m.Id).Where(_selected.Contains).ToArray());

    /// <summary>手番の陣営の今の状態から、保存候補と初期の選択を作る。</summary>
    /// <exception cref="InvalidOperationException">決着後の場合。</exception>
    public static PoolSaveSelection Create(Battle battle)
    {
        ArgumentNullException.ThrowIfNull(battle);
        if (battle.IsOver)
        {
            throw new InvalidOperationException("戦闘は決着しています。");
        }

        var active = battle.Active;
        return new PoolSaveSelection(Array.AsReadOnly(active.AvailableMana.Where(m => !m.IsCarried).ToArray()), active.MaxPoolSize);
    }

    /// <summary>候補1個の選択を切り替える。選んでいれば外し、選んでいなければ選ぶ。</summary>
    /// <returns>切り替えたら true。上限まで選んでいて選べなかったら false（選択は変えない）。</returns>
    /// <exception cref="ArgumentException">候補にないマナの場合。</exception>
    public bool Toggle(ManaId id)
    {
        if (!Candidates.Any(m => m.Id == id))
        {
            throw new ArgumentException($"ID {id} のマナは保存候補にありません。", nameof(id));
        }

        if (_selected.Remove(id))
        {
            return true;
        }

        if (_selected.Count >= MaxCount)
        {
            return false;
        }

        _selected.Add(id);
        return true;
    }
}
