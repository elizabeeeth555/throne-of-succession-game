extends GutTest
## 状態を取り出し・戻せる乱数（乱数状態の復元の土台）。
## 期待値はC#版のテストと同じ値（xoshiro256**の公表値と、アルゴリズムを独立に実装して求めた値）。


# 生の64ビット出力を、8バイトの next_bytes（下位バイトから順）で読む。
func _next_raw(random: DeterministicRandom) -> int:
	return random.next_bytes(8).decode_u64(0)


# 保存した状態から同じ並びを再現するには、アルゴリズムが変わらないことが必要。公表されている xoshiro256** の出力で固定する。
func test_state_1234_returns_published_xoshiro256_values() -> void:
	var random := DeterministicRandom.from_state(RandomState.new(1, 2, 3, 4))

	assert_eq([_next_raw(random), _next_raw(random), _next_raw(random), _next_raw(random)], [11520, 0, 1509978240, 1215971899390074240])


# 種の広げ方（SplitMix64）も固定する。符号なし64ビットの値は符号付きのビット列で書く（コメントが元の16進・10進）。
func test_seed_expands_to_fixed_state() -> void:
	var random := DeterministicRandom.from_seed(42)

	var state: RandomState = random.get_state()
	# 0xBDD732262FEB6E95, 0x28EFE333B266F103, 0x47526757130F9F52, 0x581CE1FF0E4AE394
	assert_true(state.equals(RandomState.new(-4767286540954276203, 2949826092126892291, 5139283748462763858, 6349198060258255764)))
	# 1546998764402558742, 6990951692964543102, 12544586762248559009
	assert_eq([_next_raw(random), _next_raw(random), _next_raw(random)], [1546998764402558742, 6990951692964543102, -5902157311460992607])


# 戦闘で使う範囲つきの値（Lemire の写像など）も固定する。写像が変わると、保存した乱数状態から出る列が変わる。
func test_ranged_values_are_fixed_for_a_seed() -> void:
	var random := DeterministicRandom.from_seed(2026)

	assert_eq([random.next_below(3), random.next_below(3), random.next_below(3)], [1, 0, 2])
	assert_eq([random.next_between(-5, 5), random.next_between(-5, 5)], [3, 3])
	assert_eq([random.next_int64_below(1000000007), random.next_int64_below(1000000007)], [788783176, 833712840])
	assert_eq([random.next_double(), random.next_double()], [0.8288895023929451, 0.8610126326787921])
	assert_eq(random.next_single(), 3990821.0 / (1 << 24))
	assert_eq(random.next_int(), 2074388887)
	assert_eq(random.next_int64_between(-(1 << 40), 1 << 40), -396566059529)


func test_same_seed_gives_same_sequence_and_different_seed_differs() -> void:
	var a := DeterministicRandom.from_seed(7)
	var b := DeterministicRandom.from_seed(7)
	var c := DeterministicRandom.from_seed(8)

	var seq_a: Array[int] = []
	var seq_b: Array[int] = []
	var seq_c: Array[int] = []
	for i in 20:
		seq_a.append(a.next_below(1000))
		seq_b.append(b.next_below(1000))
		seq_c.append(c.next_below(1000))

	assert_eq(seq_a, seq_b)
	assert_ne(seq_a, seq_c)


func test_getting_state_does_not_advance() -> void:
	var random := DeterministicRandom.from_seed(3)
	var before: RandomState = random.get_state()

	random.get_state()

	assert_true(before.equals(random.get_state()))


func test_restoring_state_reproduces_sequence_from_that_point() -> void:
	var random := DeterministicRandom.from_seed(5)
	random.next_below(10)
	var saved: RandomState = random.get_state()
	var expected: Array[int] = []
	for i in 10:
		expected.append(random.next_below(100))

	random.restore(saved)

	var actual: Array[int] = []
	for i in 10:
		actual.append(random.next_below(100))
	assert_eq(actual, expected)


func test_random_made_from_state_matches_original_and_does_not_advance_it() -> void:
	var original := DeterministicRandom.from_seed(11)
	var saved: RandomState = original.get_state()

	var copy := DeterministicRandom.from_state(saved)
	var from_copy: Array[int] = []
	for i in 10:
		from_copy.append(copy.next_below(100))

	assert_true(saved.equals(original.get_state()))
	var from_original: Array[int] = []
	for i in 10:
		from_original.append(original.next_below(100))
	assert_eq(from_original, from_copy)


func _draw_all(r: DeterministicRandom) -> String:
	var bytes5: PackedByteArray = r.next_bytes(5)
	var bytes3: PackedByteArray = r.next_bytes(3)
	return ",".join([
		r.next_int(),
		r.next_below(50),
		r.next_between(-5, 5),
		r.next_int64(),
		r.next_int64_below(1 << 40),
		r.next_int64_between(-(1 << 40), 1 << 40),
		r.next_double(),
		r.next_single(),
		bytes5.hex_encode(),
		bytes3.hex_encode(),
	])


# どの呼び方でもこの型の状態だけを進めるので、戻せば同じ値になる。
func test_every_draw_kind_repeats_after_restore() -> void:
	var random := DeterministicRandom.from_seed(13)
	var saved: RandomState = random.get_state()
	var first: String = _draw_all(random)

	random.restore(saved)

	assert_eq(_draw_all(random), first)
	assert_false(saved.equals(random.get_state()))


func test_ranged_values_stay_in_range() -> void:
	var random := DeterministicRandom.from_seed(17)

	for i in 1000:
		assert_between(random.next_below(3), 0, 2)
		assert_between(random.next_between(-2, 2), -2, 1)
		assert_between(random.next_int(), 0, 0x7FFFFFFF - 1)
		assert_between(random.next_between(-0x80000000, 0x7FFFFFFF), -0x80000000, 0x7FFFFFFF - 1)
		assert_between(random.next_int64_below(5), 0, 4)
		var wide: int = random.next_int64_between(-0x7FFFFFFFFFFFFFFF - 1, 0x7FFFFFFFFFFFFFFF)
		assert_true(wide != 0x7FFFFFFFFFFFFFFF)
		var d: float = random.next_double()
		assert_true(d >= 0.0 and d < 1.0)
		var f: float = random.next_single()
		assert_true(f >= 0.0 and f < 1.0)


func test_range_of_one_or_less_does_not_advance_and_returns_lower_bound() -> void:
	var random := DeterministicRandom.from_seed(19)
	var before: RandomState = random.get_state()

	assert_eq(random.next_below(0), 0)
	assert_eq(random.next_below(1), 0)
	assert_eq(random.next_between(4, 4), 4)
	assert_eq(random.next_between(4, 5), 4)
	assert_eq(random.next_int64_below(1), 0)
	assert_eq(random.next_int64_between(9, 10), 9)
	assert_true(before.equals(random.get_state()))


func test_invalid_range_is_an_error_and_does_not_advance() -> void:
	var random := DeterministicRandom.from_seed(23)
	var before: RandomState = random.get_state()

	random.next_below(-1)
	random.next_between(5, 4)
	random.next_int64_below(-1)
	random.next_int64_between(5, 4)

	assert_push_error_count(4)
	assert_true(before.equals(random.get_state()))


func test_all_zero_state_cannot_be_restored() -> void:
	var random := DeterministicRandom.from_seed(29)
	var before: RandomState = random.get_state()

	assert_false(random.restore(RandomState.new()))
	assert_null(DeterministicRandom.from_state(RandomState.new()))

	assert_push_error_count(2)
	assert_true(before.equals(random.get_state()))


# 色ごとの残量から1個選ぶ抽選（ManaBag）が偏らないことの大まかな確認。3色を等しく引く。
func test_ranged_integers_are_roughly_uniform() -> void:
	var random := DeterministicRandom.from_seed(31)
	var counts: Array[int] = [0, 0, 0]

	for i in 30000:
		counts[random.next_below(3)] += 1

	for count in counts:
		assert_between(count, 9500, 10500)
