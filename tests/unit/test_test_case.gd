extends TestCase
## Self-test of the tiny test framework: assertions must record failures correctly.


func test_assert_eq_records_mismatch_and_type_difference() -> void:
	var t := TestCase.new()
	t.assert_eq(1, 2)
	t.assert_eq(1, 1.0)  # same value, different type (int vs float) => failure
	t.assert_eq("a", "a")
	assert_eq(t.assertions, 3)
	assert_eq(t.failures.size(), 2)


func test_assert_true_records_failure_with_message() -> void:
	var t := TestCase.new()
	t.assert_true(false, "boom")
	t.assert_true(true)
	assert_eq(t.failures.size(), 1)
	assert_true(t.failures[0].contains("boom"))
