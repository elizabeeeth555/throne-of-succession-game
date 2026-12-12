extends GutTest
## 保存データ用のJSONの読み書き。符号なし64ビットの値を丸めずに読み書きできる。


func _value(text: String) -> Variant:
	var parsed: Dictionary = StrictJson.parse(text)
	assert_true(parsed["ok"], "%s：%s" % [text, parsed["error"]])
	return parsed["value"]


func test_integers_are_read_as_integers_and_other_numbers_as_floats() -> void:
	assert_eq(_value("0"), 0)
	assert_eq(_value("-0"), 0)
	assert_eq(_value("123"), 123)
	assert_eq(_value("-45"), -45)
	assert_eq(_value("1.5"), 1.5)
	assert_eq(_value("1e2"), 100.0)
	assert_true(_value("1e2") is float)
	assert_true(_value("1.0") is float)


func test_the_int64_range_is_read_exactly() -> void:
	assert_eq(_value("9223372036854775807"), 9223372036854775807)
	assert_eq(_value("-9223372036854775808"), -9223372036854775807 - 1)
	assert_eq(_value("835000000"), 835000000)


func test_values_beyond_int64_up_to_uint64_max_are_kept_as_the_exact_bits() -> void:
	var literal: Variant = _value("9223372036854775808")
	assert_true(literal is StrictJson.UInt64Literal)
	assert_eq(literal.bits, -9223372036854775807 - 1)
	assert_eq(literal.to_text(), "9223372036854775808")

	var largest: Variant = _value("18446744073709551615")
	assert_true(largest is StrictJson.UInt64Literal)
	assert_eq(largest.bits, -1)
	assert_eq(largest.to_text(), "18446744073709551615")

	var sample: Variant = _value("13146287193620027182")
	assert_eq(sample.to_text(), "13146287193620027182")


func test_beyond_uint64_is_not_an_integer() -> void:
	assert_true(_value("18446744073709551616") is float)
	assert_true(_value("-9223372036854775809") is float)


func test_strings_arrays_objects_and_literals_are_read() -> void:
	var value: Dictionary = _value('{"a": [1, true, false, null, "x"], "b": {"c": "d"}, "e": []}')

	assert_eq(value["a"], [1, true, false, null, "x"])
	assert_eq(value["b"], {"c": "d"})
	assert_eq(value["e"], [])


func test_string_escapes_and_unicode_are_read() -> void:
	assert_eq(_value('"a\\n\\t\\"\\\\\\/b"'), "a\n\t\"\\/b")
	assert_eq(_value('"\\u30C6\\u30B9\\u30c8"'), "テスト")
	assert_eq(_value('"\\uD83D\\uDE00"'), "😀")
	assert_eq(_value('"テスト"'), "テスト")


func test_invalid_json_is_rejected(text: String = use_parameters([
		"", " ", "{", "[1,]", '{"a":1,}', "{'a':1}", "01", "1.", ".5", "+1", "-", "tru", "nul", '"abc', '"\\x"', '"\\u12"', '"\\u-123"',
		'"\\uD83D"', '"\\uDE00"', "[1] 2", "// c\n1", "/* c */ 1", '"a\nb"', "{1:2}", '{"a" 1}', "[1 2]",
	])) -> void:
	assert_false(StrictJson.parse(text)["ok"])
	assert_ne(StrictJson.parse(text)["error"], "")


func test_too_deep_nesting_is_rejected() -> void:
	assert_true(StrictJson.parse("[".repeat(StrictJson.MAX_DEPTH) + "]".repeat(StrictJson.MAX_DEPTH))["ok"])
	assert_false(StrictJson.parse("[".repeat(StrictJson.MAX_DEPTH + 2) + "]".repeat(StrictJson.MAX_DEPTH + 2))["ok"])


func test_writing_uses_two_space_indentation_and_unsigned_decimals_for_64_bit_values() -> void:
	var tree: Dictionary = {"a": 1, "b": [], "c": [1, "x"], "d": {"e": null, "f": true}, "g": StrictJson.UInt64Literal.new(-1)}

	var text: String = StrictJson.stringify(tree)

	assert_eq(text, '{\n  "a": 1,\n  "b": [],\n  "c": [\n    1,\n    "x"\n  ],\n  "d": {\n    "e": null,\n    "f": true\n  },\n  "g": 18446744073709551615\n}')


func test_what_was_written_can_be_read_back() -> void:
	var tree: Dictionary = {"name": "テスト\n\"引用\"", "seed": StrictJson.UInt64Literal.new(-2), "n": -5, "list": [1, 2, {"k": "v"}]}

	var back: Dictionary = _value(StrictJson.stringify(tree))

	assert_eq(back["name"], tree["name"])
	assert_eq(back["seed"].to_text(), "18446744073709551614")
	assert_eq(back["n"], -5)
	assert_eq(back["list"], [1, 2, {"k": "v"}])
