class_name IdFormat
extends RefCounted
## 種類ID・キーに共通の書式。英小文字で始まり、英小文字・数字の語を _ 1個でつないだ形（連続・末尾の _ や改行は不可）。

static var _snake_case: RegEx = compile("^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$")


static func is_snake_case(value: String) -> bool:
	return full_match(_snake_case, value)


static func compile(pattern: String) -> RegEx:
	var regex := RegEx.new()
	regex.compile(pattern)
	return regex


# 文字列全体が一致するか（RegExの ^ $ は改行の扱いが揺れるので、一致範囲が全体かも確かめる）。
static func full_match(regex: RegEx, value: String) -> bool:
	var found: RegExMatch = regex.search(value)
	return found != null and found.get_start() == 0 and found.get_end() == value.length()
