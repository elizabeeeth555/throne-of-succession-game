class_name BasicSupportPending
extends NextCardBonusPending
## 基本補助の待機効果。bonus は付けたカードが強化済みかで決まった値。


func _init(p_bonus: int = 0) -> void:
	super(PendingEffectKeys.BASIC_SUPPORT, p_bonus)
