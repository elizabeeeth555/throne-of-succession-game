class_name ExtractInscriptionEffect
extends InscriptionEffect
## 抽出：即時に追加で袋から1個引く（当ターン抽選分として使え、保存もできる）。


func resolve(context: InscriptionContext) -> void:
	context.draw_mana()
