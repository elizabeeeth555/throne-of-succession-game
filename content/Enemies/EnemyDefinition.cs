using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Enemies;

/// <summary>
/// 敵1種類の定義。戦闘での条件（HP・使えるもの・袋・抽選数・プール上限）と、行動の選び方を持つ。
/// </summary>
public sealed class EnemyDefinition
{
    /// <param name="id">表示名とは別の不変のID。固有行動のIDの前半と同じにする。</param>
    /// <param name="name">表示・記録用の名前。</param>
    /// <param name="setup">戦闘開始時の条件。値の検証は戦闘の開始時（<see cref="Battle"/>）に行う。</param>
    /// <param name="strategy">行動の選び方。</param>
    /// <exception cref="ArgumentException">IDの指定がない、または固有行動のIDの前半がIDと違う場合。</exception>
    public EnemyDefinition(EnemyId id, string name, CombatantSetup setup, IEnemyStrategy strategy)
    {
        if (id == default)
        {
            throw new ArgumentException("敵のIDが指定されていません。", nameof(id));
        }

        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        ArgumentNullException.ThrowIfNull(setup);
        ArgumentNullException.ThrowIfNull(strategy);
        if (setup.Playables?.OfType<EnemyAction>().FirstOrDefault(a => !a.Id.BelongsTo(id)) is { } foreign)
        {
            throw new ArgumentException($"固有行動 {foreign.Id} のIDの前半が敵のID {id} と違います。", nameof(setup));
        }

        Id = id;
        Name = name;
        Setup = setup;
        Strategy = strategy;
    }

    /// <summary>表示名とは別の不変のID。画面の素材を引くときなどに使う。</summary>
    public EnemyId Id { get; }

    public string Name { get; }

    /// <summary>戦闘開始時の条件。<see cref="Battle"/> の敵の陣営に渡す。</summary>
    public CombatantSetup Setup { get; }

    public IEnemyStrategy Strategy { get; }
}
