extends GutTest
## 刻印の表示用の短い文（初期刻印）。


func test_the_starter_inscription_of_each_style_becomes_the_sentence_of_the_condition_color_and_effect() -> void:
	# 期待値はSPECの初期刻印の文から独立に書く。
	var cases: Array = [
		[CardStyle.POWER, "同調（赤）：即時通常ダメージ1"],
		[CardStyle.GUARD, "同調（青）：バリア1"],
		[CardStyle.TECHNIQUE, "同調（黄）：次カードの正のダメージ／バリア1加算"],
	]
	for case in cases:
		assert_eq(InscriptionText.describe(HeroLoadout.kit(case[0]).inscription), case[1])


func test_a_condition_without_a_color_adds_no_color() -> void:
	var inscription := Inscription.new(HeroLoadout.ATTUNEMENT, null, HeroLoadout.STARTER_BARRIER)

	assert_eq(InscriptionText.describe(inscription), "同調：バリア1")


func test_a_condition_or_effect_without_a_sentence_cannot_be_described() -> void:
	var unknown_condition := Inscription.new("unknown_condition", null, HeroLoadout.STARTER_BARRIER)
	var unknown_effect := Inscription.new(HeroLoadout.ATTUNEMENT, ManaColor.RED, "unknown_effect")

	assert_false(InscriptionText.can_describe(unknown_condition))
	assert_false(InscriptionText.can_describe(unknown_effect))
	assert_eq(InscriptionText.describe(unknown_condition), "")
	assert_eq(InscriptionText.describe(unknown_effect), "")
	assert_push_error_count(2)
