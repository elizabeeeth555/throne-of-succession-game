namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 敵の行動の選び方。自分の自ターンに、使うもの（<see cref="Battle.Play"/>）とターンの終え方（<see cref="Battle.EndTurn"/>）を決める。
/// 公開されている状態だけを見て決め、戦闘の状態も乱数も変えない（変えるのは、呼び出し側が決定を戦闘に渡したときだけ）。
/// 具体的な敵の選び方は戦闘の共通土台には置かず、呼び出し側（敵の定義・テスト）が実装する。
/// </summary>
public interface IEnemyStrategy
{
    /// <summary>手番の陣営として、次に使うものを選ぶ。</summary>
    /// <returns>合法な要求。使わずに自ターンを終えるなら null。</returns>
    PlayRequest? ChooseNextPlay(Battle battle);

    /// <summary>自ターンを終えるときにマナプールへ保存するマナを選ぶ（保存資格・プール上限を守る。M4-ENEMY-001）。</summary>
    IReadOnlyList<ManaId> ChoosePoolSaves(Battle battle);
}
