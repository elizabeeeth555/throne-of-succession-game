class_name RunSaveLoad
extends RefCounted
## 保存データを読んだ結果。

## 結果の種類（RunSaveStatus）。
var status: int
## 読めたときの再開するラン。読めなければ null。
var run: RunState
## 読めなかった理由（調査用。画面にはそのまま出さない）。読めたときは空文字。
var problem: String


func _init(p_status: int = RunSaveStatus.CORRUPT, p_run: RunState = null, p_problem: String = "") -> void:
	status = p_status
	run = p_run
	problem = p_problem
