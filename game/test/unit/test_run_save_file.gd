extends GutTest
## ランの保存データのファイル（読み書き・上書き・削除）。本物の保存先（user://run.save）には触れず、テスト用のフォルダを使う。

const DIR: String = "user://test_run_save_file"

var _path: String = DIR + "/run.save"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_clean()


func after_all() -> void:
	_clean()
	DirAccess.remove_absolute(DIR)


func _clean() -> void:
	for name in [_path, _path + ".tmp"]:
		if FileAccess.file_exists(name):
			DirAccess.remove_absolute(name)


func test_read_says_the_file_does_not_exist_when_there_is_none() -> void:
	var result := RunSaveFile.read(_path)

	assert_false(result.exists)
	assert_eq(result.error, "")


func test_what_was_written_can_be_read_back_including_multibyte_text() -> void:
	var text := '{"hero":"ヴェルク","seed":18446744073709551615}'

	assert_eq(RunSaveFile.write(text, _path), "")
	var result := RunSaveFile.read(_path)

	assert_true(result.exists)
	assert_eq(result.error, "")
	assert_eq(result.text, text)


func test_writing_again_replaces_the_previous_data_and_leaves_no_temporary_file() -> void:
	RunSaveFile.write("first", _path)

	assert_eq(RunSaveFile.write("second", _path), "")

	assert_eq(RunSaveFile.read(_path).text, "second")
	assert_false(FileAccess.file_exists(_path + ".tmp"))


func test_delete_removes_the_data_and_a_leftover_temporary_file() -> void:
	RunSaveFile.write("data", _path)
	var leftover := FileAccess.open(_path + ".tmp", FileAccess.WRITE)
	leftover.store_string("half written")
	leftover.close()

	assert_eq(RunSaveFile.delete(_path), "")

	assert_false(FileAccess.file_exists(_path))
	assert_false(FileAccess.file_exists(_path + ".tmp"))


func test_delete_does_nothing_when_there_is_no_data() -> void:
	assert_eq(RunSaveFile.delete(_path), "")


func test_writing_to_a_missing_folder_reports_the_reason_instead_of_failing() -> void:
	var error := RunSaveFile.write("data", DIR + "/missing_folder/run.save")

	assert_ne(error, "")


func test_a_saved_run_survives_the_file_round_trip() -> void:
	var hero := Hero.create(CardStyle.GUARD, "エルナ", "hero_b")
	var run := RunState.start(hero, HeroLoadout.kit(CardStyle.GUARD), EnemyRoster.encounters, 12345)
	RunSaveFile.write(RunSave.write(run), _path)

	var loaded := RunSave.read(RunSaveFile.read(_path).text, SaveContent.current())

	assert_eq(loaded.status, RunSaveStatus.LOADED, loaded.problem)
	assert_eq(RunSave.write(loaded.run), RunSave.write(run))
