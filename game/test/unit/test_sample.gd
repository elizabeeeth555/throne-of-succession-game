extends GutTest
## GUTがローカル（headless）とCIで回ることを確認するサンプル。
## core／contentのGDScript移植が始まったら、実テストに置き換えて削除する。


func test_gut_runs() -> void:
	assert_eq(1 + 1, 2, "GUTのテストが実行される")
