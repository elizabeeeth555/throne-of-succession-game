namespace ThroneOfSuccession.Core.AptitudePoc;

// 【適性検証用の仮ルール】Issue #4 で、Godot＋C#の最小構成で開発フローが回るかを確かめるためだけに置く。
// ゲーム仕様（SPEC）ではなく、数値・ルールに意味はない。M4の正式実装からは参照せず、
// 正式実装に置き換えるときは AptitudePoc フォルダ（core・core.Tests・game の3か所）ごと削除する。

/// <summary>仮ルールで引くマナの色。</summary>
public enum ManaColor
{
    Red,
    Blue,
    Green,
}

/// <summary>
/// 仮ルールの戦闘：マナを1つ引く／カード1枚で敵HPを固定値だけ減らす、の2操作だけを持つ。
/// </summary>
public sealed class AptitudeBattle
{
    public const int InitialEnemyHp = 10;
    public const int CardDamage = 3;

    private static readonly ManaColor[] AllColors = Enum.GetValues<ManaColor>();

    // 乱数は外から渡し、テストで引く色を固定できるようにする。
    private readonly Random _random;
    private readonly List<ManaColor> _drawnMana = [];

    public AptitudeBattle(Random random)
    {
        ArgumentNullException.ThrowIfNull(random);
        _random = random;
    }

    /// <summary>敵の残りHP。0未満にはならない。</summary>
    public int EnemyHp { get; private set; } = InitialEnemyHp;

    public bool IsEnemyDefeated => EnemyHp == 0;

    /// <summary>これまでに引いたマナ（引いた順）。</summary>
    public IReadOnlyList<ManaColor> DrawnMana => _drawnMana;

    /// <summary>マナを1つ引き、引いた色を返す。</summary>
    public ManaColor DrawMana()
    {
        var color = AllColors[_random.Next(AllColors.Length)];
        _drawnMana.Add(color);
        return color;
    }

    /// <summary>カードを1枚使い、敵HPを <see cref="CardDamage"/> 減らす。</summary>
    /// <exception cref="InvalidOperationException">敵を既に倒している場合。</exception>
    public void PlayCard()
    {
        if (IsEnemyDefeated)
        {
            throw new InvalidOperationException("敵は既に倒されているため、カードを使えません。");
        }

        EnemyHp = Math.Max(0, EnemyHp - CardDamage);
    }
}
