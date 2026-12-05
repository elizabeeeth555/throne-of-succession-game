using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;
using static ThroneOfSuccession.Core.Tests.Combat.TestCards;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 自ターン終了の保存候補（M4-BAT-002「保存対象は未使用の当ターン抽選実マナ（追加抽選含む）のみ」、
// M4-UI-001「0個なら省略、1〜2個なら自動選択、3個以上は初期未選択。個別解除・再選択可、保存0〜2個で確定。前ターン持越は候補外」）
public class PoolSaveSelectionTests
{
    private static Battle HeroTurn(ManaColor[] available, ManaColor[]? carried = null, int maxPoolSize = MaxPoolSize) =>
        new BattleStateBuilder
        {
            Hero = new() { Available = available, Carried = carried ?? [], MaxPoolSize = maxPoolSize },
        }.Build();

    [Fact]
    public void 候補は未使用の当ターン抽選分だけで持ち越し分は含めない()
    {
        var battle = HeroTurn([ManaColor.Red, ManaColor.Blue], carried: [ManaColor.Yellow]);

        var selection = PoolSaveSelection.Create(battle);

        Assert.Equal(battle.Hero.AvailableMana.Where(m => !m.IsCarried), selection.Candidates);
        Assert.Equal(MaxPoolSize, selection.MaxCount);
    }

    [Fact]
    public void 候補がなければ選ぶ必要がない()
    {
        var battle = HeroTurn([ManaColor.Red]);
        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        var selection = PoolSaveSelection.Create(battle);

        Assert.False(selection.IsNeeded);
        Assert.Empty(selection.Candidates);
        Assert.Empty(selection.Selected);
    }

    [Fact]
    public void プール上限が0なら候補があっても選ぶ必要がない()
    {
        var battle = HeroTurn([ManaColor.Red], maxPoolSize: 0);

        var selection = PoolSaveSelection.Create(battle);

        Assert.False(selection.IsNeeded);
        Assert.Empty(selection.Selected);
    }

    [Theory]
    [InlineData(1)]
    [InlineData(2)]
    public void 候補がプール上限以下なら全部を選んで始まる(int count)
    {
        var battle = HeroTurn([.. Enumerable.Repeat(ManaColor.Red, count)]);

        var selection = PoolSaveSelection.Create(battle);

        Assert.True(selection.IsNeeded);
        Assert.Equal(selection.Candidates.Select(m => m.Id), selection.Selected);
    }

    [Fact]
    public void 候補がプール上限を超えたら未選択で始まる()
    {
        var battle = HeroTurn([ManaColor.Red, ManaColor.Blue, ManaColor.Yellow]);

        var selection = PoolSaveSelection.Create(battle);

        Assert.True(selection.IsNeeded);
        Assert.Equal(3, selection.Candidates.Count);
        Assert.Empty(selection.Selected);
    }

    [Fact]
    public void 上限までは選べて上限を超える選択は拒否する()
    {
        var battle = HeroTurn([ManaColor.Red, ManaColor.Blue, ManaColor.Yellow]);
        var ids = battle.Hero.AvailableMana.Select(m => m.Id).ToArray();
        var selection = PoolSaveSelection.Create(battle);

        Assert.True(selection.Toggle(ids[2]));
        Assert.True(selection.Toggle(ids[0]));
        Assert.False(selection.Toggle(ids[1]));

        // 選んだものは候補の並び順で返す。
        Assert.Equal([ids[0], ids[2]], selection.Selected);
    }

    [Fact]
    public void 選んだものを選び直すと外れ別のものを選べる()
    {
        var battle = HeroTurn([ManaColor.Red, ManaColor.Blue]);
        var ids = battle.Hero.AvailableMana.Select(m => m.Id).ToArray();
        var selection = PoolSaveSelection.Create(battle);

        Assert.True(selection.Toggle(ids[0]));

        Assert.Equal([ids[1]], selection.Selected);
        Assert.True(selection.Toggle(ids[0]));
        Assert.Equal([ids[0], ids[1]], selection.Selected);
    }

    [Fact]
    public void 候補にないマナは選べない()
    {
        var battle = HeroTurn([ManaColor.Red], carried: [ManaColor.Blue]);
        var carried = battle.Hero.AvailableMana.Single(m => m.IsCarried).Id;
        var selection = PoolSaveSelection.Create(battle);

        Assert.Throws<ArgumentException>(() => selection.Toggle(carried));
        Assert.Throws<ArgumentException>(() => selection.Toggle(new ManaId(999)));
    }

    [Fact]
    public void 選んだものでそのまま自ターンを終えられる()
    {
        var battle = HeroTurn([ManaColor.Red, ManaColor.Blue, ManaColor.Yellow]);
        var ids = battle.Hero.AvailableMana.Select(m => m.Id).ToArray();
        var selection = PoolSaveSelection.Create(battle);
        selection.Toggle(ids[1]);
        selection.Toggle(ids[2]);

        battle.EndTurn(selection.Selected);

        Assert.Equal([ids[1], ids[2]], battle.Hero.Pool.Select(m => m.Id));
    }

    [Fact]
    public void 敵の手番では敵の当ターン抽選分とプール上限を使う()
    {
        var battle = new BattleStateBuilder
        {
            Enemy = new() { Available = [ManaColor.Red, ManaColor.Blue], MaxPoolSize = 1 },
            ActiveSide = Side.Enemy,
        }.Build();

        var selection = PoolSaveSelection.Create(battle);

        Assert.Equal(battle.Enemy.AvailableMana, selection.Candidates);
        Assert.Equal(1, selection.MaxCount);
        Assert.Empty(selection.Selected);
    }

    [Fact]
    public void 決着後は作れない()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Red, ManaColor.Blue] },
            Enemy = new() { Hp = 6 },
        }.Build();
        battle.Play(new(Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Throws<InvalidOperationException>(() => PoolSaveSelection.Create(battle));
    }
}
