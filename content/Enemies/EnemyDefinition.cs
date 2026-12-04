using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Content.Enemies;

/// <summary>
/// 敵1種類の定義。戦闘での条件（HP・使えるもの・袋・抽選数・プール上限）と、行動の選び方を持つ。
/// </summary>
public sealed class EnemyDefinition
{
    /// <param name="name">表示・記録用の名前。</param>
    /// <param name="setup">戦闘開始時の条件。値の検証は戦闘の開始時（<see cref="Battle"/>）に行う。</param>
    /// <param name="strategy">行動の選び方。</param>
    public EnemyDefinition(string name, CombatantSetup setup, IEnemyStrategy strategy)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        ArgumentNullException.ThrowIfNull(setup);
        ArgumentNullException.ThrowIfNull(strategy);
        Name = name;
        Setup = setup;
        Strategy = strategy;
    }

    public string Name { get; }

    /// <summary>戦闘開始時の条件。<see cref="Battle"/> の敵の陣営に渡す。</summary>
    public CombatantSetup Setup { get; }

    public IEnemyStrategy Strategy { get; }
}
