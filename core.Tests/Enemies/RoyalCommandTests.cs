using ThroneOfSuccession.Content.Cards;
using ThroneOfSuccession.Content.Enemies;
using ThroneOfSuccession.Core.Combat;
using ThroneOfSuccession.Core.Tests.Combat;

namespace ThroneOfSuccession.Core.Tests.Enemies;

// 王の号令（M4-ENEMY-003：同一王ターン内で防御カード使用後、最初の攻撃カードを使用するとバリア2獲得。1自ターン1回。
// 補助を挟んでも発動。攻撃→防御だけでは発動しない）
public class RoyalCommandTests
{
    private static readonly EnemyDefinition King = EnemyCatalog.FirstKing;

    private static Playable Card(string id) =>
        King.Setup.Playables.Single(p => ((CardInstance)p).Definition.Id == new CardId(id));

    private static Playable Slash => Card("slash");

    private static Playable HeavyBlow => Card("heavy_blow");

    private static Playable Ward => Card("ward");

    private static Playable BasicDefense => Card("basic_defense");

    private static Playable Amplify => Card("amplify");

    private static RoyalCommandTrait Command => (RoyalCommandTrait)King.Setup.Traits!.Single();

    /// <summary>王の自ターンの途中（王の手札・特性、使えるマナは当ターン抽選分の <paramref name="available"/>。抽選数はその個数に合わせる）。</summary>
    private static Battle KingTurn(params ManaColor[] available) =>
        new BattleStateBuilder
        {
            ActiveSide = Side.Enemy,
            Hero = new() { Hp = 100 },
            Enemy = new()
            {
                Hp = King.Setup.Hp,
                Hand = King.Setup.Playables,
                Traits = King.Setup.Traits!,
                Available = available,
                DrawCount = Math.Max(King.Setup.DrawCount, available.Length),
                MaxPoolSize = King.Setup.MaxPoolSize,
                BagComposition = King.Setup.BagComposition,
            },
        }.Build();

    private static void Play(Battle battle, Playable card, params ManaColor[] colors) =>
        battle.Play(new(card.Key, CombatTestSupport.Ids(battle, colors)));

    [Fact]
    public void 防御カードの後に攻撃カードを使うとバリア2を得る()
    {
        var battle = KingTurn(ManaColor.Blue, ManaColor.Red);

        Play(battle, Ward, ManaColor.Blue);
        Assert.Equal(RoyalCommandState.Ready, Command.StateOf(battle.Enemy));
        Play(battle, Slash, ManaColor.Red);

        Assert.Equal(4 + 2, battle.Enemy.Barrier);
        Assert.Same(Command, Assert.Single(battle.Enemy.TurnRecord.Plays[^1].Triggered));
        Assert.Equal(RoyalCommandState.Triggered, Command.StateOf(battle.Enemy));
    }

    [Fact]
    public void 攻撃カードの後に防御カードを使うだけでは発動しない()
    {
        var battle = KingTurn(ManaColor.Red, ManaColor.Blue);

        Assert.Equal(RoyalCommandState.Waiting, Command.StateOf(battle.Enemy));
        Play(battle, Slash, ManaColor.Red);
        Play(battle, BasicDefense, ManaColor.Blue);

        Assert.Equal(3, battle.Enemy.Barrier);
        Assert.All(battle.Enemy.TurnRecord.Plays, p => Assert.Empty(p.Triggered));
        Assert.Equal(RoyalCommandState.Ready, Command.StateOf(battle.Enemy));
    }

    [Fact]
    public void 防御と攻撃の間に補助を挟んでも発動する()
    {
        var battle = KingTurn(ManaColor.Blue, ManaColor.Yellow, ManaColor.Yellow, ManaColor.Red);

        Play(battle, BasicDefense, ManaColor.Blue);
        Play(battle, Amplify, ManaColor.Yellow, ManaColor.Yellow);
        Play(battle, Slash, ManaColor.Red);

        // 号令は補助を挟んでも発動する。増幅はバリアを対象にしないので、斬撃のダメージだけが5×1.5＝7.5→7になる。
        Assert.Equal(3 + 2, battle.Enemy.Barrier);
        Assert.Equal(100 - 7, battle.Hero.Hp);
    }

    [Fact]
    public void 一自ターンに一回だけで二枚目の防御の後の攻撃では発動しない()
    {
        var battle = KingTurn(ManaColor.Blue, ManaColor.Red, ManaColor.Blue, ManaColor.Red, ManaColor.Red);

        Play(battle, Ward, ManaColor.Blue);
        Play(battle, Slash, ManaColor.Red);
        Play(battle, BasicDefense, ManaColor.Blue);
        Play(battle, HeavyBlow, ManaColor.Red, ManaColor.Red);

        Assert.Equal(4 + 2 + 3, battle.Enemy.Barrier);
        Assert.Single(battle.Enemy.TurnRecord.Plays, p => p.Triggered.Count > 0);
    }

    [Fact]
    public void 攻撃と防御の後の攻撃では発動する()
    {
        var battle = KingTurn(ManaColor.Red, ManaColor.Blue, ManaColor.Red, ManaColor.Red);

        Play(battle, Slash, ManaColor.Red);
        Play(battle, Ward, ManaColor.Blue);
        Play(battle, HeavyBlow, ManaColor.Red, ManaColor.Red);

        Assert.Equal(4 + 2, battle.Enemy.Barrier);
        Assert.NotEmpty(battle.Enemy.TurnRecord.Plays[^1].Triggered);
    }

    [Fact]
    public void 次の自ターンには改めて発動できる()
    {
        var battle = KingTurn(ManaColor.Blue, ManaColor.Red);
        Play(battle, Ward, ManaColor.Blue);
        Play(battle, Slash, ManaColor.Red);

        // 英雄の自ターンを挟み、王の次の自ターンは履歴が消えて号令待ちに戻る。
        battle.EndTurn([]);
        battle.EndTurn([]);

        Assert.Equal(Side.Enemy, battle.ActiveSide);
        Assert.Equal(RoyalCommandState.Waiting, Command.StateOf(battle.Enemy));
    }

    [Fact]
    public void 攻撃カードで決着したら号令は解決しない()
    {
        var battle = new BattleStateBuilder
        {
            ActiveSide = Side.Enemy,
            Hero = new() { Hp = 5 },
            Enemy = new() { Hand = King.Setup.Playables, Traits = King.Setup.Traits!, Available = [ManaColor.Blue, ManaColor.Red] },
        }.Build();

        Play(battle, Ward, ManaColor.Blue);
        Play(battle, Slash, ManaColor.Red);

        Assert.Equal(Side.Enemy, battle.Winner);
        Assert.Equal(4, battle.Enemy.Barrier);
    }

    [Fact]
    public void 得るバリアは1以上でなければならない()
    {
        Assert.Throws<ArgumentOutOfRangeException>(() => new RoyalCommandTrait(0));
    }
}
