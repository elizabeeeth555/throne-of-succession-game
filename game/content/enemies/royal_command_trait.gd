class_name RoyalCommandTrait
extends CombatantTrait
## 初代王の特性「王の号令」：同じ自ターン内で防御カードを使った後、最初の攻撃カードを使うとバリア barrier を得る。
## 1自ターン1回。間に補助を挟んでも発動し、攻撃→防御だけでは発動しない。
## 判定は持ち主のターン内の履歴だけから行い、特性は状態を持たない。
##
## 「最初の攻撃カード」は、その自ターンで最初に使った防御カードより後の、最初の攻撃カードとする。
## 攻撃→防御→攻撃なら2枚目の攻撃で発動し、防御→攻撃→防御→攻撃なら1枚目の攻撃で発動して2枚目では発動しない。
## 得るバリアはカード本体の値ではないので、基本補助の加算は乗らない（増幅はもともとバリアを対象にしない）。

## 発動で得るバリア。
var barrier: int


## バリアが1未満なら push_error して null を返す。
static func create(p_barrier: int) -> RoyalCommandTrait:
	if p_barrier < 1:
		push_error("得るバリアは1以上です：%d" % p_barrier)
		return null
	var trait_instance := RoyalCommandTrait.new()
	trait_instance.barrier = p_barrier
	return trait_instance


func on_after_play(usage: Usage, context: TraitContext) -> void:
	var plays: Array[PlayRecord] = usage.user.turn_record.plays
	if _is_first_attack_after_defense(plays, plays.size() - 1):
		context.gain_barrier(barrier)


## 陣営の今の自ターンでの号令の状態（RoyalCommandState）。
func state_of(owner: Combatant) -> int:
	var plays: Array[PlayRecord] = owner.turn_record.plays
	for play in plays:
		if play.triggered.has(self):
			return RoyalCommandState.TRIGGERED
	for play in plays:
		if play.kind() == CardKind.DEFENSE:
			return RoyalCommandState.READY
	return RoyalCommandState.WAITING


## 履歴の index 番目の使用が、最初の防御カードより後の最初の攻撃カードか。
static func _is_first_attack_after_defense(plays: Array[PlayRecord], index: int) -> bool:
	if index < 0 or plays[index].kind() != CardKind.ATTACK:
		return false
	var first_defense: int = -1
	for i in index:
		if plays[i].kind() == CardKind.DEFENSE:
			first_defense = i
			break
	if first_defense < 0:
		return false
	for i in range(first_defense + 1, index):
		if plays[i].kind() == CardKind.ATTACK:
			return false
	return true
