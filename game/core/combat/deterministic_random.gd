class_name DeterministicRandom
extends RandomSource
## 状態を取り出し・戻せる乱数（xoshiro256**）。
## 同じ種（または同じ状態）からは、どの環境・どの版でも同じ並びを返す（C#版と同じ値を返す。保存データの乱数状態を引き継ぐため）。
## GDScriptの整数は符号付き64ビットで桁あふれは巻き戻るので、符号なし64ビットの演算はビット列として扱う。
## 範囲つきの整数は偏りが出ないよう、棄却つきの乗算（Lemire の方法）で範囲に収める。

const _INT_MAX: int = 0x7FFFFFFF
const _LONG_MAX: int = 0x7FFFFFFFFFFFFFFF
const _LONG_MIN: int = -0x7FFFFFFFFFFFFFFF - 1
const _MASK32: int = 0xFFFFFFFF

var _s0: int = 0
var _s1: int = 0
var _s2: int = 0
var _s3: int = 0


## 種から作る。種は SplitMix64 で4つの状態に広げる。種は符号なし64ビットのビット列。
static func from_seed(seed_value: int) -> DeterministicRandom:
	var random := DeterministicRandom.new()
	var x: int = seed_value
	x += -7046029254386353131
	random._s0 = _split_mix_finish(x)
	x += -7046029254386353131
	random._s1 = _split_mix_finish(x)
	x += -7046029254386353131
	random._s2 = _split_mix_finish(x)
	x += -7046029254386353131
	random._s3 = _split_mix_finish(x)
	return random


## 取り出した状態から作る。すべてが0の状態は作れない（null を返す）。
static func from_state(state: RandomState) -> DeterministicRandom:
	var random := DeterministicRandom.new()
	if not random.restore(state):
		return null
	return random


## 今の状態を取り出す。乱数は進めない。
func get_state() -> RandomState:
	return RandomState.new(_s0, _s1, _s2, _s3)


## 取り出した状態に戻す。すべてが0の状態には戻せず、状態を変えずに false を返す。
func restore(state: RandomState) -> bool:
	if state == null or not state.is_valid():
		push_error("すべてが0の状態には戻せません。")
		return false
	_s0 = state.s0
	_s1 = state.s1
	_s2 = state.s2
	_s3 = state.s3
	return true


## 0以上 2^31-1 未満。
func next_int() -> int:
	while true:
		var value: int = _ushr(_next_u64(), 33)
		if value != _INT_MAX:
			return value
	return 0


## 0以上 max_value 未満。max_value が0か1なら乱数を進めずに0を返す。負なら乱数を進めずに0を返してエラーにする。
func next_below(max_value: int) -> int:
	if max_value < 0:
		push_error("max_value は0以上です：%d" % max_value)
		return 0
	return _next_u32_below(max_value) if max_value > 1 else 0


## min_value 以上 max_value 未満。幅が0か1なら乱数を進めずに min_value を返す。min_value が大きければ乱数を進めずに min_value を返してエラーにする。
func next_between(min_value: int, max_value: int) -> int:
	if min_value > max_value:
		push_error("min_value が max_value より大きいです：%d > %d" % [min_value, max_value])
		return min_value
	var range_size: int = (max_value - min_value) & _MASK32
	if range_size <= 1:
		return min_value
	var unsigned: int = (_next_u32_below(range_size) + min_value) & _MASK32
	return unsigned - 0x100000000 if unsigned >= 0x80000000 else unsigned


## 0以上 long.MaxValue 未満。
func next_int64() -> int:
	while true:
		var value: int = _ushr(_next_u64(), 1)
		if value != _LONG_MAX:
			return value
	return 0


## 0以上 max_value 未満。
func next_int64_below(max_value: int) -> int:
	if max_value < 0:
		push_error("max_value は0以上です：%d" % max_value)
		return 0
	return _next_u64_below(max_value) if max_value > 1 else 0


## min_value 以上 max_value 未満。
func next_int64_between(min_value: int, max_value: int) -> int:
	if min_value > max_value:
		push_error("min_value が max_value より大きいです：%d > %d" % [min_value, max_value])
		return min_value
	var range_size: int = max_value - min_value
	# 幅は符号なしの値として扱う。0か1（符号なしで）なら乱数を進めない。
	if range_size == 0 or range_size == 1:
		return min_value
	return _next_u64_below(range_size) + min_value


## 0.0以上1.0未満（53ビットの精度）。
func next_double() -> float:
	return float(_ushr(_next_u64(), 11)) * (1.0 / 9007199254740992.0)


## 0.0以上1.0未満（24ビットの精度）。
func next_single() -> float:
	return float(_ushr(_next_u64(), 40)) * (1.0 / 16777216.0)


## count バイトを返す（64ビットの出力を下位バイトから順に使う）。
func next_bytes(count: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	while bytes.size() < count:
		var value: int = _next_u64()
		var take: int = mini(count - bytes.size(), 8)
		for i in take:
			bytes.append(_ushr(value, 8 * i) & 0xFF)
	return bytes


# xoshiro256** の1ステップ。
func _next_u64() -> int:
	var result: int = _rotl(_s1 * 5, 7) * 9
	var t: int = _s1 << 17
	_s2 ^= _s0
	_s3 ^= _s1
	_s1 ^= _s2
	_s0 ^= _s3
	_s2 ^= t
	_s3 = _rotl(_s3, 45)
	return result


# 0以上 range_size 未満（range_size は2以上、符号なし32ビット）。乗算の上位を使い、偏りの出る下位の範囲だけ引き直す。
func _next_u32_below(range_size: int) -> int:
	var product: int = _ushr(_next_u64(), 32) * range_size
	var low: int = product & _MASK32
	if low < range_size:
		var threshold: int = (0x100000000 - range_size) % range_size
		while low < threshold:
			product = _ushr(_next_u64(), 32) * range_size
			low = product & _MASK32
	return _ushr(product, 32)


# 0以上 range_size 未満（range_size は符号なし64ビットで2以上）。
func _next_u64_below(range_size: int) -> int:
	var product: Array = _mul_u64(_next_u64(), range_size)
	var high: int = product[0]
	var low: int = product[1]
	if _ult(low, range_size):
		var threshold: int = _umod(-range_size, range_size)
		while _ult(low, threshold):
			product = _mul_u64(_next_u64(), range_size)
			high = product[0]
			low = product[1]
	return high


static func _split_mix_finish(x: int) -> int:
	var z: int = x
	z = (z ^ _ushr(z, 30)) * -4658895280553007687
	z = (z ^ _ushr(z, 27)) * -7723592293110705685
	return z ^ _ushr(z, 31)


# 論理右シフト（GDScriptの >> は算術シフト）。
static func _ushr(value: int, count: int) -> int:
	if count <= 0:
		return value
	return (value >> count) & ((1 << (64 - count)) - 1)


static func _rotl(value: int, count: int) -> int:
	return (value << count) | _ushr(value, 64 - count)


# 符号なし64ビットの a < b。
static func _ult(a: int, b: int) -> bool:
	return (a ^ _LONG_MIN) < (b ^ _LONG_MIN)


# 符号なし64ビットの a % b（b は0でない）。
static func _umod(a: int, b: int) -> int:
	if b < 0:
		# b が 2^63 以上なら、商は0か1。
		return a - b if not _ult(a, b) else a
	if a >= 0:
		return a % b
	# a が 2^63 以上：半分にして割り、2倍して戻す。
	var q: int = ((_ushr(a, 1)) / b) << 1
	var r: int = a - q * b
	if not _ult(r, b):
		r -= b
	return r


# 符号なし64ビットどうしの積を [上位64ビット, 下位64ビット] で返す。
static func _mul_u64(a: int, b: int) -> Array:
	var a_lo: int = a & _MASK32
	var a_hi: int = _ushr(a, 32)
	var b_lo: int = b & _MASK32
	var b_hi: int = _ushr(b, 32)
	var lo_lo: int = a_lo * b_lo
	var hi_lo: int = a_hi * b_lo
	var lo_hi: int = a_lo * b_hi
	var hi_hi: int = a_hi * b_hi
	var cross: int = _ushr(lo_lo, 32) + (hi_lo & _MASK32) + (lo_hi & _MASK32)
	var high: int = hi_hi + _ushr(hi_lo, 32) + _ushr(lo_hi, 32) + _ushr(cross, 32)
	var low: int = (cross << 32) | (lo_lo & _MASK32)
	return [high, low]
