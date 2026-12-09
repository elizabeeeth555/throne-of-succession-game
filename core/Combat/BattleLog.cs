namespace ThroneOfSuccession.Core.Combat;

/// <summary>
/// 戦闘ログの1件（M4-UI-001「戦闘ログ閲覧入口」）。操作の前後の状態を比べて <see cref="BattleSession"/> が作る、構造化した記録。
/// 記録するのは、ターン開始・使用と支払いと本体の直接ダメージの結果・特性の誘発・HPとバリアの増減・待機効果の付与と消滅・保存したマナ・決着に絞る。表示の文への整形は表示側が行う。
/// </summary>
public abstract record BattleLogEntry;

/// <summary>陣営の自ターンが始まった。</summary>
/// <param name="Side">自ターンが始まった陣営。</param>
/// <param name="Turn">英雄の自ターンの番号（敵の自ターンは、直前の英雄の自ターンと同じ番号）。</param>
/// <param name="Carried">プールから持ち越して使えるようになったマナ。</param>
/// <param name="Drawn">自ターン開始で引いたマナ（待機効果による追加抽選分を含む）。</param>
public sealed record TurnStartedEntry(Side Side, int Turn, IReadOnlyList<Mana> Carried, IReadOnlyList<Mana> Drawn) : BattleLogEntry;

/// <summary>陣営がカード・固有行動を使った。</summary>
/// <param name="Side">使った陣営。</param>
/// <param name="Used">使ったもの。</param>
/// <param name="Paid">支払った実マナ（印字コストの左から右の順）。</param>
/// <param name="BodyDamage">
/// 本体の解決で適用した直接ダメージの結果（適用した順。<see cref="PlayRecord.BodyDamage"/> と同じ）。直接ダメージを与えない使用なら空。
/// </param>
public sealed record PlayedEntry(Side Side, Playable Used, IReadOnlyList<Mana> Paid, IReadOnlyList<DamageResult> BodyDamage) : BattleLogEntry;

/// <summary>陣営の特性が、直前の使用の後に誘発した（<see cref="PlayRecord.Triggered"/>）。</summary>
/// <param name="Side">特性を持つ陣営。</param>
/// <param name="Trait">誘発した特性。</param>
public sealed record TraitTriggeredEntry(Side Side, ICombatantTrait Trait) : BattleLogEntry;

/// <summary>陣営のHPかバリアが変わった（ダメージ・バリアの獲得・旧バリアの失効）。</summary>
public sealed record VitalsChangedEntry(Side Side, int HpBefore, int HpAfter, int BarrierBefore, int BarrierAfter) : BattleLogEntry;

/// <summary>陣営に待機効果が付いた。</summary>
public sealed record PendingEffectAddedEntry(Side Owner, PendingEffect Effect) : BattleLogEntry;

/// <summary>陣営の待機効果が消えた（消費・失効）。</summary>
public sealed record PendingEffectRemovedEntry(Side Owner, PendingEffect Effect) : BattleLogEntry;

/// <summary>陣営が自ターンを終え、マナをプールに保存した（何も保存しなかった場合も記録する）。</summary>
/// <param name="Side">自ターンを終えた陣営。</param>
/// <param name="Saved">保存したマナ。</param>
public sealed record ManaSavedEntry(Side Side, IReadOnlyList<Mana> Saved) : BattleLogEntry;

/// <summary>決着した。</summary>
/// <param name="Winner">勝者。</param>
public sealed record BattleEndedEntry(Side Winner) : BattleLogEntry;
