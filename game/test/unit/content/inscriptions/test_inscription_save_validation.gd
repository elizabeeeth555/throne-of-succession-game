extends GutTest
## 刻印の保存・復元：保存形式は変えず（刻印は既存の保存項目）、復元時に戦闘で働かない刻印を受け入れない。

func test_every_condition_and_effect_combination_is_accepted_for_restore() -> void:
	for condition in InscriptionCatalog.condition_ids():
		for effect in InscriptionCatalog.effect_ids():
			var color: Variant = ManaColor.RED if InscriptionCatalog.COLOR_CONDITIONS.has(condition) else null
			var inscription := Inscription.new(condition, color, effect)
			assert_true(SaveContent.current().is_known_inscription.call(inscription), "%s×%s" % [condition, effect])


func test_an_unknown_condition_or_effect_is_rejected_for_restore() -> void:
	assert_false(InscriptionCatalog.is_known(Inscription.new("nonexistent", null, InscriptionCatalog.PURSUIT)))
	assert_false(InscriptionCatalog.is_known(Inscription.new(InscriptionCatalog.GROUNDWORK, null, "nonexistent")))
