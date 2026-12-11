class_name TestCase
extends RefCounted

var failures: Array[String] = []
var assertions: int = 0

func assert_true(cond: bool, msg: String = "") -> void:
	assertions += 1
	if not cond:
		failures.append("expected true. " + msg)

func assert_eq(actual, expected, msg: String = "") -> void:
	assertions += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("expected <%s> got <%s>. %s" % [str(expected), str(actual), msg])

var finished: bool = false

func run_test(test_name: String) -> void:
	call(test_name)
	finished = true
