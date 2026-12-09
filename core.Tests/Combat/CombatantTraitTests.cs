using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 陣営の特性の誘発（M4-BAT-004「カード使用後の誘発」の段。王の号令〈M4-ENEMY-003〉の呼び出し口）
public class CombatantTraitTests
{
    /// <summary>使用後の誘発で呼ばれたときの段と履歴を記録し、決めた量のバリアを得る（0なら何もしない）特性。</summary>
    private sealed class RecordingTrait(int barrier) : ICombatantTrait
    {
        public List<(int Plays, int Barrier)> Calls { get; } = [];

        public List<ResolutionStage>? Stages { get; set; }

        public List<ResolutionStage> StagesAtCall { get; } = [];

        public TraitContext? LastContext { get; private set; }

        public void OnAfterPlay(Usage usage, TraitContext context)
        {
            Calls.Add((usage.User.TurnRecord.Plays.Count, usage.User.Barrier));
            if (Stages is not null)
            {
                StagesAtCall.AddRange(Stages);
            }

            LastContext = context;
            if (barrier > 0)
            {
                context.GainBarrier(barrier);
            }
        }
    }

    private static Battle HeroWithTraits(params ICombatantTrait[] traits) =>
        new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Red, ManaColor.Blue], Traits = traits },
        }.Build();

    [Fact]
    public void 使った陣営の特性を本体の解決後のカード使用後の誘発の段で呼び使った記録は履歴の最後にある()
    {
        var trait = new RecordingTrait(0);
        var battle = HeroWithTraits(trait);
        var stages = new List<ResolutionStage>();
        battle.StageStarting += stages.Add;
        trait.Stages = stages;

        battle.Play(new(TestCards.Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));

        // 呼ばれた時点で、本体（バリア6）は解決済みで、使用後の誘発の段に入っている。
        Assert.Equal([(1, 6)], trait.Calls);
        Assert.Equal(ResolutionStage.AfterPlayTriggers, trait.StagesAtCall[^1]);
        Assert.Equal(ResolutionStage.Inscriptions, stages[^1]);
    }

    [Fact]
    public void 状態を変えた特性はその使用の記録に残り変えなかった特性は残らない()
    {
        var quiet = new RecordingTrait(0);
        var active = new RecordingTrait(2);
        var battle = HeroWithTraits(quiet, active);

        battle.Play(new(TestCards.Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));

        var record = Assert.Single(battle.Hero.TurnRecord.Plays);
        Assert.Same(active, Assert.Single(record.Triggered));
        Assert.Equal(6 + 2, battle.Hero.Barrier);
        Assert.Equal(6 + 2, battle.Hero.TurnRecord.BarrierGained);
    }

    [Fact]
    public void 本体で決着したら特性は呼ばない()
    {
        var trait = new RecordingTrait(2);
        var battle = new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Red], Traits = [trait] },
            Enemy = new() { Hp = 6 },
        }.Build();

        battle.Play(new(TestCards.Red1Damage6.Id, Ids(battle, ManaColor.Red)));

        Assert.Equal(Side.Hero, battle.Winner);
        Assert.Empty(trait.Calls);
    }

    [Fact]
    public void 相手の使用では特性を呼ばない()
    {
        var trait = new RecordingTrait(2);
        var battle = new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Blue] },
            Enemy = new() { Traits = [trait] },
        }.Build();

        battle.Play(new(TestCards.Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));

        Assert.Empty(trait.Calls);
    }

    [Fact]
    public void 誘発の呼び出しが終わった後の操作は拒否する()
    {
        var trait = new RecordingTrait(0);
        var battle = HeroWithTraits(trait);

        battle.Play(new(TestCards.Blue1Barrier6.Id, Ids(battle, ManaColor.Blue)));

        Assert.Throws<InvalidOperationException>(() => trait.LastContext!.GainBarrier(1));
        Assert.Equal(6, battle.Hero.Barrier);
    }

    [Fact]
    public void 特性にnullがあれば戦闘を始められない()
    {
        var setup = Setup() with { Traits = [null!] };

        Assert.Throws<ArgumentException>(() => new Battle(setup, Setup(), new ScriptedRandom()));
    }
}
