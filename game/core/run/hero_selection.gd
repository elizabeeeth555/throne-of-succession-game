class_name HeroSelection
extends RefCounted
## 英雄選択：力・護・技の各1人の候補と、今の選択。
## 候補の名前・容姿は作った時点で一度だけ抽選して固定し、選択を変えても引き直さない。
## 同じ候補をもう一度選ぶと解除、別の候補を選ぶと選択が移る。未選択では確定できない。

## 候補の流派（表示順）。
const STYLES: Array[int] = [CardStyle.POWER, CardStyle.GUARD, CardStyle.TECHNIQUE]

## 候補（STYLES の順に各流派1人）。読み取り専用。
var candidates: Array[Hero]
## 選んでいる候補。未選択なら null。
var selected: Hero = null


## 確定（冒険の開始）できるか。
func can_confirm() -> bool:
	return selected != null


## 候補を作る。名前・容姿はそれぞれ looks から重複なしに抽選する。
## seed_value は抽選の種（符号なし64ビットのビット列）。同じ種なら同じ候補になる。looks が null なら push_error して null。
static func generate(looks: HeroLooks, seed_value: int) -> HeroSelection:
	if looks == null:
		push_error("英雄の名前・容姿のもとが指定されていません。")
		return null
	var random := DeterministicRandom.from_seed(seed_value)
	var chosen_names: Array[String] = _draw(looks.names, STYLES.size(), random)
	var chosen_appearances: Array[String] = _draw(looks.appearances, STYLES.size(), random)
	var selection := HeroSelection.new()
	for i in STYLES.size():
		selection.candidates.append(Hero.create(STYLES[i], chosen_names[i], chosen_appearances[i]))
	selection.candidates.make_read_only()
	return selection


## 流派の候補を選ぶ。選んでいる候補と同じなら解除し、別の候補なら選択を移す。
## 流派が力・護・技でなければ、push_error して false（選択は変えない）。
func toggle(style: int) -> bool:
	for candidate in candidates:
		if candidate.style == style:
			selected = null if selected == candidate else candidate
			return true
	push_error("英雄の流派は力・護・技のいずれかです：%d" % style)
	return false


## 選んでいる候補で確定する。未選択なら push_error して null。
func confirm() -> Hero:
	if selected == null:
		push_error("英雄を選んでいません。")
	return selected


# 重複なしに count 個を選ぶ（先頭から部分的にシャッフルする）。
static func _draw(values: Array[String], count: int, random: DeterministicRandom) -> Array[String]:
	var pool: Array[String] = values.duplicate()
	for i in count:
		var j: int = random.next_between(i, pool.size())
		var swapped: String = pool[i]
		pool[i] = pool[j]
		pool[j] = swapped
	return pool.slice(0, count)
