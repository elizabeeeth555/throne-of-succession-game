using ThroneOfSuccession.Core.AptitudePoc;

namespace ThroneOfSuccession.Core.Tests.AptitudePoc;

// 適性検証用の仮ルール（Issue #4）のテスト。仮ルールと一緒に削除する。
public class AptitudeBattleTests
{
    [Fact]
    public void 開始時の敵HPは初期値()
    {
        var battle = new AptitudeBattle(new Random(0));

        Assert.Equal(AptitudeBattle.InitialEnemyHp, battle.EnemyHp);
        Assert.False(battle.IsEnemyDefeated);
        Assert.Empty(battle.DrawnMana);
    }

    [Fact]
    public void 乱数がnullなら例外()
    {
        Assert.Throws<ArgumentNullException>(() => new AptitudeBattle(null!));
    }

    [Theory]
    [InlineData(0, ManaColor.Red)]
    [InlineData(1, ManaColor.Blue)]
    [InlineData(2, ManaColor.Green)]
    public void マナを引くと乱数に応じた色が返り記録される(int index, ManaColor expected)
    {
        var random = new FixedRandom(index);
        var battle = new AptitudeBattle(random);

        var drawn = battle.DrawMana();

        Assert.Equal(expected, drawn);
        Assert.Equal([expected], battle.DrawnMana);
        // 全色から選ぶ（上限が色数）ことを確認する。
        Assert.Equal(Enum.GetValues<ManaColor>().Length, random.LastMaxValue);
    }

    [Fact]
    public void 引いたマナは引いた順に記録される()
    {
        var battle = new AptitudeBattle(new FixedRandom(2, 0, 1));

        battle.DrawMana();
        battle.DrawMana();
        battle.DrawMana();

        Assert.Equal([ManaColor.Green, ManaColor.Red, ManaColor.Blue], battle.DrawnMana);
    }

    [Fact]
    public void カードを使うと敵HPがダメージ分減る()
    {
        var battle = new AptitudeBattle(new Random(0));

        battle.PlayCard();

        Assert.Equal(AptitudeBattle.InitialEnemyHp - AptitudeBattle.CardDamage, battle.EnemyHp);
    }

    [Fact]
    public void 敵HPは0未満にならず0で撃破になる()
    {
        var battle = new AptitudeBattle(new Random(0));

        // 初期HP10・ダメージ3なので、4枚目で残り1から0になる（境界）。
        for (var i = 0; i < 3; i++)
        {
            battle.PlayCard();
        }
        Assert.Equal(1, battle.EnemyHp);
        Assert.False(battle.IsEnemyDefeated);

        battle.PlayCard();

        Assert.Equal(0, battle.EnemyHp);
        Assert.True(battle.IsEnemyDefeated);
    }

    [Fact]
    public void 撃破後にカードを使うと例外でHPは変わらない()
    {
        var battle = new AptitudeBattle(new Random(0));
        while (!battle.IsEnemyDefeated)
        {
            battle.PlayCard();
        }

        Assert.Throws<InvalidOperationException>(battle.PlayCard);
        Assert.Equal(0, battle.EnemyHp);
    }

    /// <summary>決めた順に値を返す乱数。</summary>
    private sealed class FixedRandom(params int[] values) : Random
    {
        private int _next;

        public int LastMaxValue { get; private set; }

        public override int Next(int maxValue)
        {
            LastMaxValue = maxValue;
            return values[_next++];
        }
    }
}
