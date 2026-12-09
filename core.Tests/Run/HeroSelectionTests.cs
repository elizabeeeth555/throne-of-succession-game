using ThroneOfSuccession.Content.Heroes;
using ThroneOfSuccession.Content.Run;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Run;
using static ThroneOfSuccession.Core.Tests.Run.RunTestSupport;

namespace ThroneOfSuccession.Core.Tests.Run;

// 英雄選択（M4-RUN-001「力・護・技各1候補の英雄（名前・容姿をランダム決定）を生成して固定」「選択変更で再抽選しない」
// 「同一候補を再クリックで解除、別候補で選択変更」「未選択時は冒険開始不可」）。
public class HeroSelectionTests
{
    private const int Seeds = 200;

    private static readonly HeroLooks Looks = new(["甲", "乙", "丙", "丁", "戊"], ["look_1", "look_2", "look_3", "look_4"]);

    [Fact]
    public void 候補は力護技の各1人で名前と容姿は抽選のもとから重複なしに決まる()
    {
        for (ulong seed = 1; seed <= Seeds; seed++)
        {
            var candidates = HeroSelection.Generate(Looks, seed).Candidates;

            Assert.Equal([CardStyle.Power, CardStyle.Guard, CardStyle.Technique], candidates.Select(c => c.Style));
            Assert.All(candidates, c => Assert.Contains(c.Name, Looks.Names));
            Assert.All(candidates, c => Assert.Contains(c.Appearance, Looks.Appearances));
            Assert.Equal(3, candidates.Select(c => c.Name).Distinct().Count());
            Assert.Equal(3, candidates.Select(c => c.Appearance).Distinct().Count());
        }
    }

    [Fact]
    public void 同じ種なら同じ候補になる()
    {
        Assert.Equal(HeroSelection.Generate(Looks, 42).Candidates, HeroSelection.Generate(Looks, 42).Candidates);
    }

    [Fact]
    public void 名前と容姿は種によって変わりどの値も選ばれうる()
    {
        var candidates = Enumerable.Range(1, Seeds).SelectMany(seed => HeroSelection.Generate(Looks, (ulong)seed).Candidates).ToArray();

        Assert.Equal(Looks.Names.Order(), candidates.Select(c => c.Name).Distinct().Order());
        Assert.Equal(Looks.Appearances.Order(), candidates.Select(c => c.Appearance).Distinct().Order());
        foreach (var style in HeroSelection.Styles)
        {
            Assert.True(candidates.Where(c => c.Style == style).Select(c => c.Name).Distinct().Count() > 1);
        }
    }

    [Fact]
    public void 最初は未選択で確定できない()
    {
        var selection = HeroSelection.Generate(Looks, 1);

        Assert.Null(selection.Selected);
        Assert.False(selection.CanConfirm);
        Assert.Throws<InvalidOperationException>(() => selection.Confirm());
    }

    [Fact]
    public void 候補を選ぶと確定でき確定するとその候補を返す()
    {
        var selection = HeroSelection.Generate(Looks, 1);

        selection.Toggle(CardStyle.Guard);

        Assert.Same(selection.Candidates[1], selection.Selected);
        Assert.True(selection.CanConfirm);
        Assert.Same(selection.Candidates[1], selection.Confirm());
    }

    [Fact]
    public void 同じ候補をもう一度選ぶと解除され確定できなくなる()
    {
        var selection = HeroSelection.Generate(Looks, 1);
        selection.Toggle(CardStyle.Power);

        selection.Toggle(CardStyle.Power);

        Assert.Null(selection.Selected);
        Assert.False(selection.CanConfirm);
        Assert.Throws<InvalidOperationException>(() => selection.Confirm());
    }

    [Fact]
    public void 別の候補を選ぶと選択が移る()
    {
        var selection = HeroSelection.Generate(Looks, 1);
        selection.Toggle(CardStyle.Power);

        selection.Toggle(CardStyle.Technique);

        Assert.Same(selection.Candidates[2], selection.Selected);
    }

    [Fact]
    public void 選択を変えても候補の名前と容姿は引き直さない()
    {
        var selection = HeroSelection.Generate(Looks, 9);
        Hero[] before = [.. selection.Candidates];

        foreach (var style in new[] { CardStyle.Power, CardStyle.Guard, CardStyle.Guard, CardStyle.Technique, CardStyle.Power, CardStyle.Power })
        {
            selection.Toggle(style);
            Assert.Equal(before, selection.Candidates);
        }
    }

    [Fact]
    public void 共通や定義外の流派は選べず選択は変わらない()
    {
        var selection = HeroSelection.Generate(Looks, 1);
        selection.Toggle(CardStyle.Guard);

        Assert.Throws<ArgumentOutOfRangeException>(() => selection.Toggle(CardStyle.Common));
        Assert.Throws<ArgumentOutOfRangeException>(() => selection.Toggle((CardStyle)99));
        Assert.Same(selection.Candidates[1], selection.Selected);
    }

    [Fact]
    public void 抽選のもとは候補の人数以上の異なる値が要る()
    {
        Assert.Throws<ArgumentException>(() => new HeroLooks(["甲", "乙"], ["a", "b", "c"]));
        Assert.Throws<ArgumentException>(() => new HeroLooks(["甲", "乙", "丙"], ["a", "b"]));
        Assert.Throws<ArgumentException>(() => new HeroLooks(["甲", "乙", "乙"], ["a", "b", "c"]));
        Assert.Throws<ArgumentException>(() => new HeroLooks(["甲", "乙", "丙"], ["a", "b", " "]));
        _ = new HeroLooks(["甲", "乙", "丙"], ["a", "b", "c"]);
    }

    [Fact]
    public void 抽選のもとは作った後に元の一覧を変えても変わらない()
    {
        var names = new List<string> { "甲", "乙", "丙" };
        var looks = new HeroLooks(names, ["a", "b", "c"]);

        names[0] = "変";

        Assert.Equal(["甲", "乙", "丙"], looks.Names);
    }

    [Theory]
    [InlineData(CardStyle.Power)]
    [InlineData(CardStyle.Guard)]
    [InlineData(CardStyle.Technique)]
    public void 確定した英雄の名前と容姿はランに固定され保存から戻しても変わらない(CardStyle style)
    {
        var selection = HeroSelection.Generate(HeroLoadout.Looks, 5);
        selection.Toggle(style);
        var hero = selection.Confirm();

        var run = RunState.Start(hero, Kit(style), Encounters, seed: 11);
        var result = RunSave.Read(RunSave.Write(run), SaveContent.Current);

        Assert.Equal(RunSaveStatus.Loaded, result.Status);
        Assert.Equal(hero, run.Hero);
        Assert.Equal(hero, result.Run!.Hero);
        Assert.Equal(hero.Name, result.Run.Hero.Name);
        Assert.Equal(hero.Appearance, result.Run.Hero.Appearance);
    }
}
