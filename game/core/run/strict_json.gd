class_name StrictJson
extends RefCounted
## 保存データ用のJSONの読み書き。Godot組み込みのJSONは数をすべて倍精度の小数で返すため、符号なし64ビットの値（乱数の種・乱数の状態）が
## 2の53乗を超えると丸められて壊れる。ここでは整数のリテラルを整数のまま読み、符号なし64ビットの範囲はビット列で持つ。
## 読み込みは厳しくする：コメント・末尾のカンマ・シングルクォート・先頭ゼロの数・制御文字を含む文字列などは受け付けない。

## 深さの上限。これを超える入れ子は読まない。
const MAX_DEPTH: int = 64

## int64 に収まらない 0 以上の整数リテラル（符号なし64ビットの範囲）。bits に符号付き整数のビット列で持つ。
class UInt64Literal extends RefCounted:
	var bits: int

	func _init(p_bits: int = 0) -> void:
		bits = p_bits

	## 符号なしの10進の文字列。
	func to_text() -> String:
		return String.num_uint64(bits)


var _text: String
var _position: int = 0
var _error: String = ""


## JSONの文字列を読む。{"ok": bool, "value": Variant, "error": String} を返す。
## 値は Dictionary・Array・String・bool・null・int・float・UInt64Literal。
## 整数のリテラルは int（int64 に収まるとき）か UInt64Literal（0〜2の64乗-1で int64 に収まらないとき）、それ以外の数は float。
static func parse(text: String) -> Dictionary:
	var parser := StrictJson.new()
	parser._text = text
	parser._skip_whitespace()
	var value: Variant = parser._read_value(0)
	if parser._error == "":
		parser._skip_whitespace()
		if parser._position < parser._text.length():
			parser._fail("値の後ろに余分な文字があります")
	if parser._error != "":
		return {"ok": false, "value": null, "error": parser._error}
	return {"ok": true, "value": value, "error": ""}


## 値をJSONの文字列にする（インデントは空白2つ）。Dictionary は挿入順に書く。
## 値は Dictionary・Array・String・bool・null・int・float・UInt64Literal。UInt64Literal は符号なしの10進で書く。
static func stringify(value: Variant) -> String:
	var parts := PackedStringArray()
	_write(value, 0, parts)
	return "".join(parts)


static func _write(value: Variant, depth: int, parts: PackedStringArray) -> void:
	if value == null:
		parts.append("null")
	elif value is bool:
		parts.append("true" if value else "false")
	elif value is int:
		parts.append(str(value))
	elif value is float:
		parts.append(str(value))
	elif value is UInt64Literal:
		parts.append(value.to_text())
	elif value is String:
		parts.append(JSON.stringify(value))
	elif value is Array:
		if value.is_empty():
			parts.append("[]")
			return
		parts.append("[\n")
		for i in value.size():
			parts.append("  ".repeat(depth + 1))
			_write(value[i], depth + 1, parts)
			parts.append(",\n" if i < value.size() - 1 else "\n")
		parts.append("  ".repeat(depth) + "]")
	elif value is Dictionary:
		if value.is_empty():
			parts.append("{}")
			return
		parts.append("{\n")
		var keys: Array = value.keys()
		for i in keys.size():
			parts.append("  ".repeat(depth + 1) + JSON.stringify(keys[i]) + ": ")
			_write(value[keys[i]], depth + 1, parts)
			parts.append(",\n" if i < keys.size() - 1 else "\n")
		parts.append("  ".repeat(depth) + "}")
	else:
		push_error("JSONにできない値です：%s" % str(value))
		parts.append("null")


func _fail(message: String) -> void:
	if _error == "":
		_error = "JSONとして読めません（%d文字目）：%s" % [_position + 1, message]


func _skip_whitespace() -> void:
	while _position < _text.length():
		var c: String = _text[_position]
		if c == " " or c == "\t" or c == "\n" or c == "\r":
			_position += 1
		else:
			break


func _read_value(depth: int) -> Variant:
	if depth > MAX_DEPTH:
		_fail("入れ子が深すぎます")
		return null
	if _position >= _text.length():
		_fail("値がありません")
		return null
	var c: String = _text[_position]
	match c:
		"{":
			return _read_object(depth)
		"[":
			return _read_array(depth)
		"\"":
			return _read_string()
		"t":
			return _read_literal("true", true)
		"f":
			return _read_literal("false", false)
		"n":
			return _read_literal("null", null)
	if c == "-" or (c >= "0" and c <= "9"):
		return _read_number()
	_fail("想定外の文字です")
	return null


func _read_literal(word: String, result: Variant) -> Variant:
	if _text.substr(_position, word.length()) != word:
		_fail("想定外の文字です")
		return null
	_position += word.length()
	return result


func _read_object(depth: int) -> Variant:
	var result: Dictionary = {}
	_position += 1
	_skip_whitespace()
	if _position < _text.length() and _text[_position] == "}":
		_position += 1
		return result
	while _error == "":
		_skip_whitespace()
		if _position >= _text.length() or _text[_position] != "\"":
			_fail("項目名がありません")
			return null
		var key: String = _read_string()
		if _error != "":
			return null
		_skip_whitespace()
		if _position >= _text.length() or _text[_position] != ":":
			_fail("「:」がありません")
			return null
		_position += 1
		_skip_whitespace()
		result[key] = _read_value(depth + 1)
		if _error != "":
			return null
		_skip_whitespace()
		if _position >= _text.length():
			_fail("「}」がありません")
			return null
		if _text[_position] == ",":
			_position += 1
		elif _text[_position] == "}":
			_position += 1
			return result
		else:
			_fail("「,」か「}」が必要です")
			return null
	return null


func _read_array(depth: int) -> Variant:
	var result: Array = []
	_position += 1
	_skip_whitespace()
	if _position < _text.length() and _text[_position] == "]":
		_position += 1
		return result
	while _error == "":
		_skip_whitespace()
		result.append(_read_value(depth + 1))
		if _error != "":
			return null
		_skip_whitespace()
		if _position >= _text.length():
			_fail("「]」がありません")
			return null
		if _text[_position] == ",":
			_position += 1
		elif _text[_position] == "]":
			_position += 1
			return result
		else:
			_fail("「,」か「]」が必要です")
			return null
	return null


func _read_string() -> String:
	var result := PackedStringArray()
	_position += 1
	while _position < _text.length():
		var c: String = _text[_position]
		var code: int = c.unicode_at(0)
		if c == "\"":
			_position += 1
			return "".join(result)
		if code < 0x20:
			_fail("文字列に制御文字があります")
			return ""
		if c != "\\":
			result.append(c)
			_position += 1
			continue
		_position += 1
		if _position >= _text.length():
			break
		var escape: String = _text[_position]
		_position += 1
		match escape:
			"\"", "\\", "/":
				result.append(escape)
			"b":
				result.append("\b")
			"f":
				result.append("\f")
			"n":
				result.append("\n")
			"r":
				result.append("\r")
			"t":
				result.append("\t")
			"u":
				var unit: int = _read_hex4()
				if unit < 0:
					return ""
				# サロゲートペアは1文字にまとめる。対のない半端なサロゲートは受け付けない。
				if unit >= 0xD800 and unit <= 0xDBFF:
					if _text.substr(_position, 2) != "\\u":
						_fail("サロゲートペアが不完全です")
						return ""
					_position += 2
					var low: int = _read_hex4()
					if low < 0:
						return ""
					if low < 0xDC00 or low > 0xDFFF:
						_fail("サロゲートペアが不完全です")
						return ""
					unit = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00)
				elif unit >= 0xDC00 and unit <= 0xDFFF:
					_fail("サロゲートペアが不完全です")
					return ""
				result.append(String.chr(unit))
			_:
				_fail("文字列のエスケープが正しくありません")
				return ""
	_fail("文字列が閉じていません")
	return ""


func _read_hex4() -> int:
	var digits: String = _text.substr(_position, 4)
	if digits.length() != 4:
		_fail("\\u の後ろは16進数4桁です")
		return -1
	for i in 4:
		var code: int = digits.unicode_at(i)
		var is_hex: bool = (code >= 48 and code <= 57) or (code >= 65 and code <= 70) or (code >= 97 and code <= 102)
		if not is_hex:
			_fail("\\u の後ろは16進数4桁です")
			return -1
	_position += 4
	return digits.hex_to_int()


func _read_number() -> Variant:
	var start: int = _position
	var negative: bool = false
	if _text[_position] == "-":
		negative = true
		_position += 1
	var digits_start: int = _position
	if _position >= _text.length() or not _is_digit(_text[_position]):
		_fail("数が正しくありません")
		return null
	if _text[_position] == "0":
		_position += 1
	else:
		while _position < _text.length() and _is_digit(_text[_position]):
			_position += 1
	var digits: String = _text.substr(digits_start, _position - digits_start)

	var is_integer: bool = true
	if _position < _text.length() and _text[_position] == ".":
		is_integer = false
		_position += 1
		if _position >= _text.length() or not _is_digit(_text[_position]):
			_fail("数が正しくありません")
			return null
		while _position < _text.length() and _is_digit(_text[_position]):
			_position += 1
	if _position < _text.length() and (_text[_position] == "e" or _text[_position] == "E"):
		is_integer = false
		_position += 1
		if _position < _text.length() and (_text[_position] == "+" or _text[_position] == "-"):
			_position += 1
		if _position >= _text.length() or not _is_digit(_text[_position]):
			_fail("数が正しくありません")
			return null
		while _position < _text.length() and _is_digit(_text[_position]):
			_position += 1
	if not is_integer:
		return _text.substr(start, _position - start).to_float()
	return _integer(digits, negative, _text.substr(start, _position - start))


# 整数のリテラルを、int64 に収まれば int、符号なし64ビットに収まれば UInt64Literal、どちらでもなければ float にする。
static func _integer(digits: String, negative: bool, literal: String) -> Variant:
	const INT64_MAX_TEXT: String = "9223372036854775807"
	const INT64_MIN_TEXT: String = "9223372036854775808"
	const UINT64_MAX_TEXT: String = "18446744073709551615"
	if digits.length() < 19:
		return -digits.to_int() if negative else digits.to_int()
	if negative:
		if digits.length() == 19 and digits <= INT64_MIN_TEXT:
			return -9223372036854775807 - 1 if digits == INT64_MIN_TEXT else -digits.to_int()
		return literal.to_float()
	if digits.length() == 19 and digits <= INT64_MAX_TEXT:
		return digits.to_int()
	if digits.length() <= 20 and (digits.length() < 20 or digits <= UINT64_MAX_TEXT):
		# 符号付き整数の乗算・加算は64ビットで折り返すので、符号なしとして積み上げたビット列になる。
		var bits: int = 0
		for i in digits.length():
			bits = bits * 10 + digits.unicode_at(i) - 48
		return UInt64Literal.new(bits)
	return literal.to_float()


static func _is_digit(c: String) -> bool:
	return c >= "0" and c <= "9"
