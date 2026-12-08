using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;

namespace ThroneOfSuccession.Core.Tests.Enemies;

// マップの敵の候補表（M4-ENEMY-001「初戦衛兵固定。序盤01〜04は衛兵／呪術師、中盤05〜08は全4種、終盤09〜13は呪術師／守衛／処刑人」、
// M4-ENEMY-002「エリート2種」、M4-ENEMY-003「初代王」）
public class EnemyRosterTests
{
    // 期待値はSPECの文から独立に書く（名前で照合する）。
    private static IEnumerable<string> Names(IEnumerable<EnemyId> ids) => ids.Select(EnemyRoster.NameOf);

    [Fact]
    public void 候補表はSPECの出現条件どおり()
    {
        var table = EnemyRoster.Encounters;

        Assert.Equal("煤刃の衛兵", EnemyRoster.NameOf(table.FirstEnemy));
        Assert.Equal(["煤刃の衛兵", "褪彩の呪術師"], Names(table.Early));
        Assert.Equal(["煤刃の衛兵", "褪彩の呪術師", "灰壁の守衛", "赤錆の処刑人"], Names(table.Middle));
        Assert.Equal(["褪彩の呪術師", "灰壁の守衛", "赤錆の処刑人"], Names(table.Late));
        Assert.Equal(["黒玻璃の近衛", "灰鐘の司祭"], Names(table.Elites));
        Assert.Equal("初代王", EnemyRoster.NameOf(table.King));
    }

    [Fact]
    public void 一覧にない敵の名前は引けない()
    {
        Assert.Throws<KeyNotFoundException>(() => EnemyRoster.NameOf(new EnemyId("unknown_enemy")));
    }

    [Fact]
    public void 戦闘での定義がある敵はその定義で戦う()
    {
        var (definition, isSubstitute) = EnemyCatalog.ForBattle(EnemyRoster.SootBladeSentry);

        Assert.Same(EnemyCatalog.SootBladeSentry, definition);
        Assert.False(isSubstitute);
        Assert.Equal(EnemyRoster.NameOf(definition.Id), definition.Name);
    }

    [Fact]
    public void 戦闘での定義がまだない敵は衛兵の定義で代えて戦う()
    {
        Assert.Null(EnemyCatalog.Find(EnemyRoster.FadedHexer));

        var (definition, isSubstitute) = EnemyCatalog.ForBattle(EnemyRoster.FadedHexer);

        Assert.Same(EnemyCatalog.SootBladeSentry, definition);
        Assert.True(isSubstitute);
    }

    [Fact]
    public void 王は戦闘での定義を持ち代えずに王として戦う()
    {
        var (definition, isSubstitute) = EnemyCatalog.ForBattle(EnemyRoster.Encounters.King);

        Assert.False(isSubstitute);
        Assert.Same(EnemyCatalog.FirstKing, definition);
        Assert.Equal("初代王", definition.Name);
        Assert.Equal(EnemyRoster.NameOf(definition.Id), definition.Name);

        // HPはM4-ENEMY-003の48。
        Assert.Equal(48, definition.Setup.Hp);
    }
}
