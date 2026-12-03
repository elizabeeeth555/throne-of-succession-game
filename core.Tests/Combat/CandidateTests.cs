using ThroneOfSuccession.Core.Combat;
using static ThroneOfSuccession.Core.Tests.Combat.CombatTestSupport;

namespace ThroneOfSuccession.Core.Tests.Combat;

// 候補の提示と確定（M4-BAT-001「確定してから消費」、M4-BAT-004「ランダム候補はモーダル開閉だけで引き直せない」）
public class CandidateTests
{
    private sealed record ColorCandidate(ManaColor Color) : CardCandidate;

    private sealed record PickChoice(int Index) : CardChoice;

    /// <summary>
    /// テスト用の候補を出す効果：乱数で色の候補を <paramref name="count"/> 個作り、選んだ候補の番号＋1のバリアを得る。
    /// 解決したときに受け取った候補を記録する。
    /// </summary>
    private sealed class PickColorEffect(int count) : ICandidateEffect
    {
        public List<IReadOnlyList<CardCandidate>> Resolved { get; } = [];

        public int CreateCalls { get; private set; }

        public IReadOnlyList<CardCandidate> CreateCandidates(CardPlay play, Random random)
        {
            CreateCalls++;
            return [.. Enumerable.Range(0, count).Select(_ => new ColorCandidate((ManaColor)random.Next(3)))];
        }

        public string? FindError(CardPlay play) => play.Choice switch
        {
            PickChoice pick when pick.Index >= 0 && pick.Index < play.Candidates.Count => null,
            PickChoice => "候補にない番号です。",
            _ => "候補の番号を選んでください。",
        };

        public void Resolve(CardPlay play, EffectContext context)
        {
            Resolved.Add(play.Candidates);
            context.GainBarrier(((PickChoice)play.Choice!).Index + 1);
        }
    }

    /// <summary>作るたびに違う候補を返す（同じ乱数の状態から同じ候補を返さない）、誤った実装の効果。乱数は進める。</summary>
    private sealed class UnstableCandidateEffect : ICandidateEffect
    {
        private int _calls;

        public IReadOnlyList<CardCandidate> CreateCandidates(CardPlay play, Random random)
        {
            random.Next(3);
            return [new ColorCandidate((ManaColor)(_calls++ % 3))];
        }

        public string? FindError(CardPlay play) => null;

        public void Resolve(CardPlay play, EffectContext context)
        {
        }
    }

    /// <summary>乱数を進めてから例外で抜ける効果。<paramref name="throwFromCall"/> 回目以降の呼び出しで抜ける（1なら提示から、2なら確定で）。</summary>
    private sealed class ThrowingCandidateEffect(int throwFromCall) : ICandidateEffect
    {
        private int _calls;

        public IReadOnlyList<CardCandidate> CreateCandidates(CardPlay play, Random random)
        {
            random.Next(3);
            if (++_calls >= throwFromCall)
            {
                throw new InvalidOperationException("候補を作る途中の失敗");
            }

            return [new ColorCandidate(ManaColor.Red)];
        }

        public string? FindError(CardPlay play) => null;

        public void Resolve(CardPlay play, EffectContext context)
        {
        }
    }

    private static (Battle Battle, CardInstance Card, DeterministicRandom Random) Create(ICardEffect effect, ulong seed = 1)
    {
        var random = new DeterministicRandom(seed);
        var (battle, card) = CreateWithEffect(effect, random: random);
        return (battle, card, random);
    }

    private static PlayRequest Request(Battle battle, CardInstance card, CardChoice? choice = null) =>
        new(card.Id, Ids(battle, ManaColor.Red), choice);

    // 戦闘の乱数と同じ状態の別の乱数で作った、期待する候補。
    private static IReadOnlyList<CardCandidate> Expected(DeterministicRandom random, int count)
    {
        var copy = new DeterministicRandom(random.GetState());
        return [.. Enumerable.Range(0, count).Select(_ => new ColorCandidate((ManaColor)copy.Next(3)))];
    }

    [Fact]
    public void 候補の提示は状態も乱数も変えず何度呼んでも同じ候補になる()
    {
        var (battle, card, random) = Create(new PickColorEffect(3));
        var before = Snapshot(battle);
        var randomBefore = random.GetState();

        var first = battle.PreviewCandidates(Request(battle, card));
        var second = battle.PreviewCandidates(Request(battle, card));

        Assert.Equal(Expected(random, 3), first);
        Assert.Equal(first, second);
        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(randomBefore, random.GetState());
    }

    [Fact]
    public void 合法性の判定は候補を作っても状態も乱数も変えない()
    {
        var (battle, card, random) = Create(new PickColorEffect(3));
        var before = Snapshot(battle);
        var randomBefore = random.GetState();

        Assert.True(battle.CanPlayCard(Request(battle, card, new PickChoice(2))));
        Assert.False(battle.CanPlayCard(Request(battle, card, new PickChoice(3))));
        Assert.False(battle.CanPlayCard(Request(battle, card)));

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(randomBefore, random.GetState());
    }

    [Fact]
    public void 確定すると提示と同じ候補で解決し乱数は候補1回分だけ進む()
    {
        var effect = new PickColorEffect(3);
        var (battle, card, random) = Create(effect);
        var preview = battle.PreviewCandidates(Request(battle, card));
        var advanced = new DeterministicRandom(random.GetState());
        Enumerable.Range(0, 3).ToList().ForEach(_ => advanced.Next(3));

        battle.PlayCard(Request(battle, card, new PickChoice(1)));

        Assert.Equal(preview, Assert.Single(effect.Resolved));
        Assert.Equal(2, battle.Hero.Barrier);
        Assert.Equal(advanced.GetState(), random.GetState());
    }

    [Fact]
    public void 候補にない選択では使えず何も消費しない()
    {
        var (battle, card, random) = Create(new PickColorEffect(2));
        var before = Snapshot(battle);
        var randomBefore = random.GetState();

        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(Request(battle, card, new PickChoice(2))));

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(randomBefore, random.GetState());
    }

    // M4-BAT-004「ランダム候補はモーダル開閉だけで引き直せない」は、同じ状態で候補を固定するという意味。
    // 提示の後に別の操作で乱数を消費したら、候補が変わるのはその範囲内。
    [Fact]
    public void 乱数の状態が変われば候補も変わりうる()
    {
        var (battle, card, random) = Create(new PickColorEffect(5));
        battle.PreviewCandidates(Request(battle, card));

        random.Next(100);

        Assert.Equal(Expected(random, 5), battle.PreviewCandidates(Request(battle, card)));
    }

    [Fact]
    public void 提示の要求に選択を付けると例外になる()
    {
        var (battle, card, _) = Create(new PickColorEffect(2));

        Assert.Throws<ArgumentException>(() => battle.PreviewCandidates(Request(battle, card, new PickChoice(0))));
    }

    [Fact]
    public void 共通の判定で使えない要求では候補を提示しない()
    {
        var (battle, card, random) = Create(new PickColorEffect(2));
        var randomBefore = random.GetState();

        Assert.Throws<InvalidOperationException>(() => battle.PreviewCandidates(new(card.Id, [])));
        battle.PlayCard(Request(battle, card, new PickChoice(0)));
        var afterPlay = random.GetState();
        Assert.Throws<InvalidOperationException>(() => battle.PreviewCandidates(new(card.Id, [])));

        Assert.NotEqual(randomBefore, afterPlay);
        Assert.Equal(afterPlay, random.GetState());
    }

    [Fact]
    public void 候補を出さないカードでは提示できない()
    {
        var battle = new BattleStateBuilder
        {
            Hero = new() { Available = [ManaColor.Red] },
            Random = new DeterministicRandom(1),
        }.Build();

        Assert.Throws<InvalidOperationException>(() => battle.PreviewCandidates(new(TestCards.Red1Damage6.Id, Ids(battle, ManaColor.Red))));
    }

    // 状態を取り出せない乱数では、乱数を進めずに候補を作れない。
    [Fact]
    public void 状態を取り出せない乱数では候補を出すカードを判定も提示もできない()
    {
        var random = new ScriptedRandom();
        var (battle, card) = CreateWithEffect(new PickColorEffect(2), random: random);

        Assert.Throws<InvalidOperationException>(() => battle.PreviewCandidates(Request(battle, card)));
        Assert.Throws<InvalidOperationException>(() => battle.CanPlayCard(Request(battle, card, new PickChoice(0))));
        Assert.Equal(0, random.Calls);
    }

    // すべて合法と確定してから消費する（M4-BAT-001）。候補の作り直しは支払いの前に行い、失敗したら乱数も戻す。
    [Fact]
    public void 確定のときに作り直した候補が提示と違えば何も消費せず乱数も進まない()
    {
        var (battle, card, random) = Create(new UnstableCandidateEffect());
        var stages = new List<ResolutionStage>();
        battle.StageStarting += stages.Add;
        var before = Snapshot(battle);
        var randomBefore = random.GetState();

        Assert.Throws<InvalidOperationException>(() => battle.PlayCard(Request(battle, card)));

        Assert.Empty(stages);
        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(randomBefore, random.GetState());
    }

    [Fact]
    public void 確定のときに候補の作り直しが例外で抜けたら何も消費せず乱数も進まない()
    {
        var (battle, card, random) = Create(new ThrowingCandidateEffect(throwFromCall: 2));
        var before = Snapshot(battle);
        var randomBefore = random.GetState();

        var thrown = Assert.Throws<InvalidOperationException>(() => battle.PlayCard(Request(battle, card)));

        Assert.Equal("候補を作る途中の失敗", thrown.Message);
        Assert.Equal(before, Snapshot(battle));
        Assert.Empty(battle.Hero.TurnRecord.Plays);
        Assert.Equal(randomBefore, random.GetState());
    }

    [Fact]
    public void 提示の途中で候補を作る処理が例外で抜けても戦闘の乱数は進まない()
    {
        var (battle, card, random) = Create(new ThrowingCandidateEffect(throwFromCall: 1));
        var before = Snapshot(battle);
        var randomBefore = random.GetState();

        Assert.Throws<InvalidOperationException>(() => battle.PreviewCandidates(Request(battle, card)));

        Assert.Equal(before, Snapshot(battle));
        Assert.Equal(randomBefore, random.GetState());
    }
}
