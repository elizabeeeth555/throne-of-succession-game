class_name InscriptionOffer
extends RefCounted
## 刻印工房（M4-INS-002）の提示中の候補。保存しない（イベント中の途中保存はしない。M4-RUN-004）。
## 条件の段階（CONDITION）で条件候補3個（低・中・高から各1）を出し、条件を確定すると効果の段階（EFFECT）で効果候補2個を出す。
## 条件を確定した後は条件の段階へ戻れない。刻印は効果の確定でまとめてランへ反映する。

enum Stage { CONDITION, EFFECT }

var stage: int = Stage.CONDITION
## 条件候補（低・中・高の順。現条件は含まない）。読み取り専用。
var conditions: Array[String] = []
## 確定した条件（効果の段階）。条件の段階では空文字。
var condition: String = ""
## 確定した条件の色（同調。なければ null）。
var condition_color: Variant = null
## 効果候補（効果の段階）。読み取り専用。
var effects: Array[String] = []


func _init(p_conditions: Array[String] = []) -> void:
	conditions = p_conditions.duplicate()
	conditions.make_read_only()
