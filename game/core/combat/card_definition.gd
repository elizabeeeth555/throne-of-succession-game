class_name CardDefinition
extends RefCounted
## カード1種類の定義。戦闘で使う1枚（CardInstance）はこれを参照する。
## 具体的なカードは戦闘の共通土台には持たず、呼び出し側（カタログ・テスト）が定義して渡す。
## 通常強化ではコスト・種類・流派を変えない。強化で変わる数値は効果のパラメータとして効果が持つ。

## 表示名とは別の、セーブなどで使う不変の種類ID。
var id: String
## 表示・記録用の名前（強化の記号は含めない）。
var name: String
var kind: int
var style: int
## 印字コスト。支払いはこの順（左から右）に1枠1個の実マナを割り当てる。強化しても変わらない。読み取り専用。
var cost: Array[int]
## カードの効果。強化で変わる数値は効果が持ち、解決時に個体の「強化済みか」で選ぶ。
var effect: CardEffect


## 引数が不正なら push_error して null を返す。
static func create(p_id: String, p_name: String, p_kind: int, p_style: int, p_cost: Array[int], p_effect: CardEffect) -> CardDefinition:
	if p_id == "" or not CardId.is_valid(p_id):
		push_error("種類IDが指定されていないか、書式が正しくありません：%s" % p_id)
		return null
	if p_name.strip_edges() == "":
		push_error("名前が空です。")
		return null
	if not CardKind.is_defined(p_kind) or not CardStyle.is_defined(p_style):
		push_error("種類または流派が範囲外です。")
		return null
	if p_effect == null:
		push_error("効果が指定されていません。")
		return null
	var definition := CardDefinition.new()
	definition.id = p_id
	definition.name = p_name
	definition.kind = p_kind
	definition.style = p_style
	definition.cost = p_cost.duplicate()
	definition.cost.make_read_only()
	definition.effect = p_effect
	return definition
